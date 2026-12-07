package core

import (
	"strings"

	"github.com/planessr/xbone-router-panel/internal/config"
	"gopkg.in/yaml.v3"
)

// Render 把订阅配置与基础模板合并，输出最终 mihomo 配置 YAML。
// 规则：订阅配置优先；模板只补缺，不覆盖订阅已有的同名字段。
func Render(subscriptionYaml string, cfg config.Config) ([]byte, error) {
	base := map[string]any{}
	if strings.TrimSpace(subscriptionYaml) != "" {
		if err := yaml.Unmarshal([]byte(subscriptionYaml), &base); err != nil {
			return nil, err
		}
	}
	// 模板兜底字段强制生效：这些是内核常驻/接管必需项，订阅里缺省时补上，
	// 订阅已有的同名字段仍以订阅为准（merge 不覆盖）。
	merge(base, buildTemplate(cfg))
	ensureRequired(base, cfg)
	return yaml.Marshal(base)
}

// ensureRequired 兜底写入内核接管所必需、且订阅常缺失的基础项。
func ensureRequired(base map[string]any, cfg config.Config) {
	if _, ok := base["external-controller"]; !ok {
		base["external-controller"] = cfg.MihomoController
	}
	if _, ok := base["external-secret"]; !ok {
		base["external-secret"] = cfg.MihomoSecret
	}
	if _, ok := base["mode"]; !ok {
		base["mode"] = cfg.Mode
	}
	if _, ok := base["allow-lan"]; !ok {
		base["allow-lan"] = cfg.AllowLan
	}
}

// merge 把 src（模板）中缺失的键补进 dst（订阅配置）；两侧都是 map 时递归合并，dst 优先。
func merge(dst, src map[string]any) {
	for k, sv := range src {
		dv, ok := dst[k]
		if !ok {
			dst[k] = sv
			continue
		}
		if dm, ok := dv.(map[string]any); ok {
			if sm, ok := sv.(map[string]any); ok {
				merge(dm, sm)
			}
		}
	}
}

func buildTemplate(cfg config.Config) map[string]any {
	tpl := map[string]any{
		"mixed-port":          cfg.MixedPort,
		"allow-lan":           cfg.AllowLan,
		"mode":                cfg.Mode,
		"log-level":           cfg.LogLevel,
		"external-controller": cfg.MihomoController,
		"external-secret":     cfg.MihomoSecret,
		// TCP 并发拨号所有可用地址，取最快握手完成连接，降低首包建立延迟。
		"tcp-concurrent":      true,
		"dns": map[string]any{
			"enable":          cfg.DnsEnabled,
			"enhanced-mode":   "fake-ip",
			"fake-ip-range":   cfg.FakeIPRange,
			"default-nameserver": []string{"223.5.5.5", "119.29.29.29"},
			"nameserver":      cfg.DnsNameservers,
			// 节点 server 域名专用解析：走可靠明文 DNS，避免订阅 DoH 在路由器出口
			// 不通时域名型节点解析不到地址（IP 型节点不经过 DNS 故不受影响）。
			"proxy-server-nameserver": cfg.DnsNameservers,
		},
	}
	if cfg.EnableTun {
		tpl["tun"] = map[string]any{
			"enable":                true,
			"stack":                 cfg.TunStack,
			"device":                "tun0",
			"mtu":                   1500,
			"gso":                   true,
			"gso-max-size":          65536,
			"dns-hijack":            []string{"any:53"},
			"auto-route":            true,
			"auto-detect-interface": true,
		}
	}
	return tpl
}
