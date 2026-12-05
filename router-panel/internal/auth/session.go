package auth

import (
	"crypto/rand"
	"encoding/hex"
	"sync"
	"time"
)

// Manager 内存会话管理器：签发并校验面板访问令牌。
type Manager struct {
	mu      sync.RWMutex
	ttl     time.Duration
	tokens  map[string]time.Time
}

// NewManager 创建会话管理器。
func NewManager(ttl time.Duration) *Manager {
	return &Manager{ttl: ttl, tokens: make(map[string]time.Time)}
}

// Issue 签发一个新的会话令牌。
func (m *Manager) Issue() string {
	buf := make([]byte, 32)
	_, _ = rand.Read(buf)
	token := hex.EncodeToString(buf)
	m.mu.Lock()
	m.tokens[token] = time.Now().Add(m.ttl)
	m.mu.Unlock()
	return token
}

// Valid 校验令牌是否存在且未过期；顺手清理过期项。
func (m *Manager) Valid(token string) bool {
	if token == "" {
		return false
	}
	m.mu.Lock()
	defer m.mu.Unlock()
	exp, ok := m.tokens[token]
	if !ok {
		return false
	}
	if time.Now().After(exp) {
		delete(m.tokens, token)
		return false
	}
	return true
}

// Revoke 注销指定令牌。
func (m *Manager) Revoke(token string) {
	m.mu.Lock()
	delete(m.tokens, token)
	m.mu.Unlock()
}
