package core

import (
	"errors"
	"os"
	"path/filepath"
	"sync"

	"github.com/planessr/xbone-router-panel/internal/config"
	"github.com/planessr/xbone-router-panel/internal/xboard"
)

// Store 管理订阅配置落盘与最近一次登录态，供定时刷新与内核重载使用。
type Store struct {
	cfg     config.Config
	mu      sync.Mutex
	lastToken string
	lastContent string
}

// NewStore 创建配置存储。
func NewStore(cfg config.Config) *Store {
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

// SaveContent 把订阅配置与基础模板合并后写入内核配置文件。
func (s *Store) SaveContent(subscriptionYaml string) error {
	rendered, err := Render(subscriptionYaml, s.cfg)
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
	s.mu.Lock()
	s.lastContent = string(rendered)
	s.mu.Unlock()
	return nil
}

// LastContent 返回最近一次落盘的配置内容。
func (s *Store) LastContent() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.lastContent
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
