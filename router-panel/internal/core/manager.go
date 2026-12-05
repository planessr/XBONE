package core

import (
	"os"
	"os/exec"
	"sync"

	"github.com/planessr/xbone-router-panel/internal/config"
)

// Manager 负责 mihomo 内核进程的拉起、保活与停止。
type Manager struct {
	cfg     config.Config
	mu      sync.Mutex
	cmd     *exec.Cmd
	started bool
}

// NewManager 创建内核进程管理器。
func NewManager(cfg config.Config) *Manager {
	return &Manager{cfg: cfg}
}

// Start 拉起内核进程；已在运行则直接返回。
func (m *Manager) Start() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.alreadyRunning() {
		return nil
	}
	cmd := exec.Command(m.cfg.CoreBinary, "-d", m.cfg.CoreConfigDir, "-f", m.cfg.CoreConfigFile)
	// 内核标准输出/错误交给服务进程收集（systemd journal / procd 日志）
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	if err := cmd.Start(); err != nil {
		return err
	}
	m.cmd = cmd
	m.started = true
	go m.watch()
	return nil
}

// Stop 停止内核进程。
func (m *Manager) Stop() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.cmd != nil && m.cmd.Process != nil {
		return m.cmd.Process.Kill()
	}
	return nil
}

// Running 内核进程是否在运行。
func (m *Manager) Running() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.alreadyRunning()
}

func (m *Manager) alreadyRunning() bool {
	return m.started && m.cmd != nil && m.cmd.Process != nil &&
		(m.cmd.ProcessState == nil || !m.cmd.ProcessState.Exited())
}

// watch 等待进程退出，退出后标记为未运行，由保活循环决定是否重启。
func (m *Manager) watch() {
	_ = m.cmd.Wait()
	m.mu.Lock()
	m.started = false
	m.mu.Unlock()
}
