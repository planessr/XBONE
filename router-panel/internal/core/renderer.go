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
	merge(base, buildTemplate(cfg))
	return yaml.Marshal(base)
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
		"dns": map[string]any{
			"enable":        cfg.DnsEnabled,
			"enhanced-mode": "fake-ip",
			"fake-ip-range": cfg.FakeIPRange,
			"nameserver":    cfg.DnsNameservers,
		},
	}
	if cfg.EnableTun {
		tpl["tun"] = map[string]any{
			"enable":    true,
			"stack":     "mixed",
			"dns-hijack": "any:53",
		}
	}
	return tpl
}
