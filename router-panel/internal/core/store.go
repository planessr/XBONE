package core

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"sync"

	"github.com/planessr/xbone-router-panel/internal/config"
	"github.com/planessr/xbone-router-panel/internal/xboard"
)

// Store 管理订阅配置落盘与最近一次登录态，供定时刷新与内核重载使用。
type Store struct {
	cfg         *config.Config
	mu          sync.Mutex
	lastToken   string
	lastRaw     string // 最近一次原始订阅内容（未合并模板），用于重渲染内核配置
}

// NewStore 创建配置存储。持有配置指针，与主流程共享同一份配置，
// 避免保存设置后重渲染仍读到旧副本。
func NewStore(cfg *config.Config) *Store {
	return &Store{cfg: cfg}
}

// SetToken 记录最近一次 XBoard 登录 token。
func (s *Store) SetToken(token string) {
	s.mu.Lock()
	s.lastToken = token
	s.mu.Unlock()
}

// Token 返回最近一次登录 token。
func (s *Store) Token() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.lastToken
}

// ConfigFile 返回内核配置文件路径。
func (s *Store) ConfigFile() string { return s.cfg.CoreConfigFile }

// rawFile 返回原始订阅内容的持久化文件路径。
func (s *Store) rawFile() string {
	return filepath.Join(filepath.Dir(s.cfg.CoreConfigFile), "raw-subscription.yaml")
}

// LoadPersisted 启动时从磁盘回填原始订阅内容；raw 文件缺失时兜底读现有内核配置。
// 这样面板进程重启后，保存 TUN / DNS 等设置仍能用持久化内容重渲染出完整配置。
func (s *Store) LoadPersisted() {
	if b, err := os.ReadFile(s.rawFile()); err == nil && strings.TrimSpace(string(b)) != "" {
		s.mu.Lock()
		s.lastRaw = string(b)
		s.mu.Unlock()
		return
	}
	if b, err := os.ReadFile(s.cfg.CoreConfigFile); err == nil && strings.TrimSpace(string(b)) != "" {
		s.mu.Lock()
		s.lastRaw = string(b)
		s.mu.Unlock()
	}
}

// SaveContent 把订阅配置与基础模板合并后写入内核配置文件，同时把原始订阅落盘持久化。
func (s *Store) SaveContent(subscriptionYaml string) error {
	rendered, err := Render(subscriptionYaml, *s.cfg)
	if err != nil {
		return err
	}
	dir := filepath.Dir(s.cfg.CoreConfigFile)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(s.cfg.CoreConfigFile, rendered, 0o600); err != nil {
		return err
	}
	// 原始订阅单独落盘，供进程重启后重渲染使用。
	if strings.TrimSpace(subscriptionYaml) != "" {
		_ = os.WriteFile(s.rawFile(), []byte(subscriptionYaml), 0o600)
	}
	s.mu.Lock()
	s.lastRaw = subscriptionYaml
	s.mu.Unlock()
	return nil
}

// LastRaw 返回最近一次持久化的原始订阅内容。
func (s *Store) LastRaw() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.lastRaw
}

// ConfigContent 读取当前落盘的最终内核配置文件内容（供前端展示）。
func (s *Store) ConfigContent() string {
	b, err := os.ReadFile(s.cfg.CoreConfigFile)
	if err != nil {
		return ""
	}
	return string(b)
}

// Refresh 用最近登录态重新拉取订阅、解密并落盘。
func (s *Store) Refresh(client *xboard.Client) (*xboard.SubscriptionResult, error) {
	token := s.Token()
	if token == "" {
		return nil, errors.New("未登录")
	}
	_, sub, err := client.Me(token)
	if err != nil {
		return nil, err
	}
	if sub == nil || sub.SubscribeURL == "" {
		return nil, errors.New("暂无订阅链接")
	}
	res, err := xboard.FetchSubscription(s.cfg.PanelURL, s.cfg.SubscriptionUA, sub.SubscribeURL, s.cfg.DecryptKey, s.cfg.FallbackKeys)
	if err != nil {
		return nil, err
	}
	if err := s.SaveContent(res.Content); err != nil {
		return res, err
	}
	return res, nil
}
