package core

import (
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/planessr/xbone-router-panel/internal/config"
)

// 日志文件大小上限与轮转后保留的尾部字节数，避免无限膨胀占满路由存储。
const (
	maxLogSize  = 2 * 1024 * 1024
	keepLogSize = 64 * 1024
)

// Manager 负责 mihomo 内核进程的拉起、保活与停止。
type Manager struct {
	cfg     config.Config
	mu      sync.Mutex
	cmd     *exec.Cmd
	extPID  int // 系统中已存在的外部 mihomo 进程 PID（残留或被别处拉起），直接接管不重复启动
	started bool
	logFile *os.File
	lastErr string
	lastRestart time.Time // 最近一次主动重启时间，用于重启冷却，避免频繁拉起
	manualStop  bool     // 用户主动关闭内核后，禁止 watch 协程自动拉起
	wanted      bool     // 用户期望内核运行；false 时保活循环不自动拉起（默认关闭）
}

// NewManager 创建内核进程管理器。
func NewManager(cfg config.Config) *Manager {
	return &Manager{cfg: cfg}
}

// LogPath 内核日志文件路径。
func (m *Manager) LogPath() string { return filepath.Join(m.cfg.CoreConfigDir, "core.log") }

// rotateLog 日志超过上限时只保留尾部一段，防止文件无限增长。
func (m *Manager) rotateLog() {
	info, err := os.Stat(m.LogPath())
	if err != nil || info.Size() <= maxLogSize {
		return
	}
	data, err := os.ReadFile(m.LogPath())
	if err != nil {
		return
	}
	tail := data[len(data)-keepLogSize:]
	_ = os.WriteFile(m.LogPath(), tail, 0o600)
}

// Start 拉起内核进程；已在运行则直接返回。
func (m *Manager) Start() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.manualStop = false
	m.wanted = true
	if m.alreadyRunning() {
		return nil
	}

	// 二进制是否存在（不依赖执行权限位判定，给后面的报错留准确信息）
	if _, err := os.Stat(m.cfg.CoreBinary); err != nil {
		m.lastErr = "内核二进制不存在: " + m.cfg.CoreBinary
		return os.ErrNotExist
	}
	// 配置必须存在且非空才拉起；空/残缺配置会让内核吃初始默认配置，
	// 不打开 external-controller 控制口，后续还不会自动重载。
	if !m.ConfigReady() {
		m.lastErr = "内核配置尚未就绪（等待订阅落盘生成完整配置）"
		return os.ErrNotExist
	}

	// 系统中已有外部 mihomo 进程（上次残留或被别处拉起）时直接接管，
	// 不再重复拉起新内核，避免两个进程抢 7890/9090 端口。
	if pid := findCorePID(); pid != 0 {
		m.extPID = pid
		m.started = true
		m.lastErr = ""
		return nil
	}

	cmd := exec.Command(m.cfg.CoreBinary, "-d", m.cfg.CoreConfigDir, "-f", m.cfg.CoreConfigFile)

	// 轮转超限日志，再打开追加句柄。
	m.rotateLog()

	// 内核标准输出/错误同时写服务日志与落盘日志文件，便于在面板上诊断启动失败。
	logFile, err := os.OpenFile(m.LogPath(), os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0o600)
	if err == nil {
		cmd.Stdout = io.MultiWriter(os.Stdout, logFile)
		cmd.Stderr = io.MultiWriter(os.Stderr, logFile)
	} else {
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		logFile = nil
	}

	if err := cmd.Start(); err != nil {
		m.lastErr = "内核启动失败: " + err.Error()
		if logFile != nil {
			_ = logFile.Close()
		}
		return err
	}
	if m.logFile != nil {
		_ = m.logFile.Close()
	}
	m.logFile = logFile
	m.cmd = cmd
	m.started = true
	m.lastErr = ""
	go m.watch()
	return nil
}

// Stop 停止内核进程。
func (m *Manager) Stop() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.manualStop = true
	m.wanted = false
	if m.cmd != nil && m.cmd.Process != nil {
		if err := m.cmd.Process.Kill(); err != nil {
			return err
		}
	}
	if m.extPID != 0 {
		if p, err := os.FindProcess(m.extPID); err == nil {
			_ = p.Kill()
		}
		m.extPID = 0
	}
	if m.logFile != nil {
		_ = m.logFile.Close()
		m.logFile = nil
	}
	m.started = false
	return nil
}

// CanRestart 是否允许主动重启内核（30 秒冷却，避免反复拉起）。
func (m *Manager) CanRestart() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return time.Since(m.lastRestart) > 30*time.Second
}

// Restart 停止当前内核进程后按最新配置重新拉起。
// 用于进程在跑但控制器未就绪（加载了旧/空配置）的兜底场景。
func (m *Manager) Restart() error {
	_ = m.Stop()
	time.Sleep(1 * time.Second)
	m.mu.Lock()
	m.lastRestart = time.Now()
	m.mu.Unlock()
	return m.Start()
}

// Running 内核进程是否在运行。
func (m *Manager) Running() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.alreadyRunning() || pidAlive(m.extPID)
}

// Wanted 用户是否期望内核运行（启动后为 true，主动关闭后为 false）。
// 保活循环仅在 Wanted 为 true 时自动拉起；默认关闭时不主动启动。
func (m *Manager) Wanted() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.wanted
}

// LastError 返回最近一次内核启动/退出的错误信息。
func (m *Manager) LastError() string {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.lastErr
}

// ConfigExists 内核配置文件是否已落盘。
func (m *Manager) ConfigExists() bool {
	_, err := os.Stat(m.cfg.CoreConfigFile)
	return err == nil
}

// ConfigReady 内核配置是否已落盘且非空（空文件等同于未就绪）。
func (m *Manager) ConfigReady() bool {
	info, err := os.Stat(m.cfg.CoreConfigFile)
	return err == nil && info.Size() > 0
}

// BinaryExists 内核二进制是否存在。
func (m *Manager) BinaryExists() bool {
	_, err := os.Stat(m.cfg.CoreBinary)
	return err == nil
}

func (m *Manager) alreadyRunning() bool {
	return m.started && m.cmd != nil && m.cmd.Process != nil &&
		(m.cmd.ProcessState == nil || !m.cmd.ProcessState.Exited())
}

// findCorePID 扫描 /proc，返回系统中正在运行的 mihomo 进程 PID；没有则返回 0。
func findCorePID() int {
	entries, err := os.ReadDir("/proc")
	if err != nil {
		return 0
	}
	for _, e := range entries {
		pid, err := strconv.Atoi(e.Name())
		if err != nil {
			continue
		}
		b, err := os.ReadFile(fmt.Sprintf("/proc/%d/comm", pid))
		if err != nil {
			continue
		}
		if strings.TrimSpace(string(b)) == "mihomo" {
			return pid
		}
	}
	return 0
}

// pidAlive 判断指定 PID 的进程是否仍存在。
func pidAlive(pid int) bool {
	if pid <= 0 {
		return false
	}
	_, err := os.Stat(fmt.Sprintf("/proc/%d", pid))
	return err == nil
}

// watch 等待进程退出，退出后标记为未运行，并由后台协程按间隔自动重启。
func (m *Manager) watch() {
	err := m.cmd.Wait()
	m.mu.Lock()
	m.started = false
	manual := m.manualStop
	if err != nil {
		m.lastErr = "内核进程退出: " + err.Error()
	}
	if m.logFile != nil {
		_ = m.logFile.Close()
		m.logFile = nil
	}
	m.mu.Unlock()

	// 用户主动关闭（Stop）后不再自动拉起；异常退出才 5 秒自动重启。
	if manual {
		return
	}
	go func() {
		time.Sleep(5 * time.Second)
		_ = m.Start()
	}()
}
