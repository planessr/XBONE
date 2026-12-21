package core

import (
	"os"
	"strings"
	"time"

	"gopkg.in/yaml.v3"

	"github.com/planessr/xbone-router-panel/internal/mihomo"
)

// 本地订阅里的一行配置（只取面板要用的字段，其余忽略）。
type localConfig struct {
	Proxies []struct {
		Name string `yaml:"name"`
		Type string `yaml:"type"`
	} `yaml:"proxies"`
	ProxyGroups []struct {
		Name    string   `yaml:"name"`
		Type    string   `yaml:"type"`
		Proxies []string `yaml:"proxies"`
		Hidden  bool     `yaml:"hidden"`
	} `yaml:"proxy-groups"`
}

// LocalConfig 返回持久化的原始订阅内容与落盘时间。
// 原始订阅缺失时退回当前内核配置，保证重启后仍能离线列出节点。
func (s *Store) LocalConfig() (string, time.Time) {
	if b, err := os.ReadFile(s.rawFile()); err == nil && strings.TrimSpace(string(b)) != "" {
		var mod time.Time
		if st, err := os.Stat(s.rawFile()); err == nil {
			mod = st.ModTime()
		}
		return string(b), mod
	}
	if raw := s.LastRaw(); strings.TrimSpace(raw) != "" {
		return raw, time.Time{}
	}
	if b, err := os.ReadFile(s.cfg.CoreConfigFile); err == nil && strings.TrimSpace(string(b)) != "" {
		var mod time.Time
		if st, err := os.Stat(s.cfg.CoreConfigFile); err == nil {
			mod = st.ModTime()
		}
		return string(b), mod
	}
	return "", time.Time{}
}

// ParseLocalNodes 从持久化的订阅 YAML 里解析分组与节点，形状与内核控制器返回保持一致，
// 这样前端在内核未启动/未连接时也能用本地订阅渲染节点列表。
func ParseLocalNodes(raw string) ([]mihomo.Proxy, map[string]mihomo.NodeInfo) {
	var cfg localConfig
	if err := yaml.Unmarshal([]byte(raw), &cfg); err != nil {
		return nil, nil
	}
	nodes := make(map[string]mihomo.NodeInfo, len(cfg.Proxies))
	for _, p := range cfg.Proxies {
		name := strings.TrimSpace(p.Name)
		if name == "" {
			continue
		}
		nodes[name] = mihomo.NodeInfo{Type: strings.ToLower(p.Type)}
	}
	proxies := make([]mihomo.Proxy, 0, len(cfg.ProxyGroups))
	for _, g := range cfg.ProxyGroups {
		name := strings.TrimSpace(g.Name)
		if name == "" || g.Hidden {
			continue
		}
		all := make([]string, 0, len(g.Proxies))
		for _, m := range g.Proxies {
			if m = strings.TrimSpace(m); m != "" {
				all = append(all, m)
			}
		}
		proxies = append(proxies, mihomo.Proxy{Name: name, Type: strings.ToLower(g.Type), All: all})
	}
	return proxies, nodes
}
