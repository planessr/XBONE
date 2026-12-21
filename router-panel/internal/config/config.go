package config

import (
	"encoding/json"
	"os"
	"strings"
)

// 标准订阅 UA：与桌面/手机客户端保持一致的 Clash Meta 标识，避免订阅后端按小众 UA
// 兜底返回另一份客户端格式，导致节点字段/线路与其他客户端不一致。
const DefaultSubscriptionUA = "clash-verge"

// Config 路由器网页后台配置。配置文件为 JSON，缺省字段走默认值。
type Config struct {
	Listen          string   `json:"listen"`
	PanelPassword   string   `json:"panel_password"`
	PanelPasswordHash string `json:"panel_password_hash"`
	SessionTTLMin   int      `json:"session_ttl_minutes"`
	PanelURL        string   `json:"panel_url"`
	DecryptKey      string   `json:"decrypt_key"`
	FallbackKeys    []string `json:"fallback_keys"`
	SubscriptionUA  string   `json:"subscription_ua"`
	MihomoController string  `json:"mihomo_controller"`
	MihomoSecret    string   `json:"mihomo_secret"`

	// 内核（mihomo）守护相关
	CoreBinary     string `json:"core_binary"`
	CoreConfigDir  string `json:"core_config_dir"`
	CoreConfigFile string `json:"core_config_file"`
	CoreGeoDir     string `json:"core_geo_dir"`
	RefreshMinutes int    `json:"refresh_minutes"`

	// 内核基础网络配置（模板兜底，订阅配置里已有的同名字段不覆盖）
	MixedPort   int      `json:"mixed_port"`
	AllowLan    bool     `json:"allow_lan"`
	Mode        string   `json:"mode"`
	LogLevel    string   `json:"log_level"`
	EnableTun   bool     `json:"enable_tun"`
	TunStack    string   `json:"tun_stack"`
	TunMTU      int      `json:"tun_mtu"`
	LanRedirect bool     `json:"lan_redirect"`
	EnableBBR   bool     `json:"enable_bbr"`
	DnsEnabled  bool     `json:"dns_enabled"`
	DnsNameservers []string `json:"dns_nameservers"`
	FakeIPRange string   `json:"fake_ip_range"`

	// 在线客服（Crisp）Website ID，留空则不启用客服外链。
	CrispWebsiteID string `json:"crisp_website_id"`
}

// Default 返回内置默认配置（与客户端 assets/config 保持一致）。
func Default() Config {
	return Config{
		Listen:          ":8088",
		PanelPassword:   "",
		SessionTTLMin:   1440,
		PanelURL:        "https://gly.xbone.fyi",
		DecryptKey:      "oTVO8JCfmnzCBnLGdX4zXtpLRTJVaVFO",
		FallbackKeys:    []string{"xboard_default_key_2024", "xboard_encrypt_key_2024", "xboard_subscription_key", "xboard_default_encrypt_key"},
		SubscriptionUA:  DefaultSubscriptionUA,
		MihomoController: "127.0.0.1:9090",
		MihomoSecret:    "",
		CoreBinary:      "/usr/local/bin/mihomo",
		CoreConfigDir:   "/etc/xbone-panel",
		CoreConfigFile:  "/etc/xbone-panel/config.yaml",
		CoreGeoDir:      "/etc/xbone-panel",
		RefreshMinutes:  60,
		MixedPort:       7890,
		AllowLan:        true,
		Mode:            "rule",
		LogLevel:        "info",
		EnableTun:       false,
		TunStack:        "mixed",
		TunMTU:          9000,
		LanRedirect:     true,
		EnableBBR:       false,
		DnsEnabled:      true,
		DnsNameservers:  []string{"223.5.5.5", "119.29.29.29"},
		FakeIPRange:     "198.18.0.1/16",
		CrispWebsiteID:  "f8137d25-bda9-442d-956d-a78fe8461088",
	}
}

// Load 从 path 读取 JSON 配置并合并到默认值；文件不存在时返回默认值。
func Load(path string) (Config, error) {
	cfg := Default()
	data, err := os.ReadFile(path)
	if err != nil {
		if os.IsNotExist(err) {
			return cfg, nil
		}
		return cfg, err
	}
	if err := json.Unmarshal(data, &cfg); err != nil {
		return cfg, err
	}
	// 迁移旧版订阅 UA：空值或旧默认 FlClash 统一回退到标准 Clash Meta 标识。
	if cfg.SubscriptionUA == "" || cfg.SubscriptionUA == "FlClash" {
		cfg.SubscriptionUA = DefaultSubscriptionUA
	}
	if len(cfg.FallbackKeys) == 0 {
		cfg.FallbackKeys = Default().FallbackKeys
	}
	if cfg.SessionTTLMin <= 0 {
		cfg.SessionTTLMin = 1440
	}
	if cfg.RefreshMinutes <= 0 {
		cfg.RefreshMinutes = 60
	}
	if cfg.TunStack == "" {
		cfg.TunStack = "mixed"
	}
	// 老配置没有这个字段：0 表示按新的默认值走（9000 而不是历史上的 1500）
	if cfg.TunMTU <= 0 {
		cfg.TunMTU = 9000
	}
	return cfg, nil
}

// AuthEnabled 是否启用面板访问口令（明文或哈希任一非空即启用）。
func (c Config) AuthEnabled() bool {
	return c.PanelPassword != "" || c.PanelPasswordHash != ""
}

// Save 把当前配置写回指定 JSON 文件（权限 0600）。
func (c Config) Save(path string) error {
	data, err := json.MarshalIndent(c, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(path, data, 0o600)
}

// SettingsView 导出给前端的可编辑配置（不含口令等敏感项）。
func (c Config) SettingsView() map[string]any {
	return map[string]any{
		"listen":             c.Listen,
		"mixed_port":         c.MixedPort,
		"allow_lan":          c.AllowLan,
		"mode":               c.Mode,
		"log_level":          c.LogLevel,
		"enable_tun":         c.EnableTun,
		"tun_mtu":            c.TunMTU,
		"tun_stack":          c.TunStack,
		"lan_redirect":       c.LanRedirect,
		"enable_bbr":         c.EnableBBR,
		"dns_enabled":        c.DnsEnabled,
		"dns_nameservers":    c.DnsNameservers,
		"fake_ip_range":      c.FakeIPRange,
		"refresh_minutes":    c.RefreshMinutes,
		"session_ttl_minutes": c.SessionTTLMin,
	}
}

// ApplySettings 按入参更新可编辑字段，类型不符或为空时跳过。
func (c *Config) ApplySettings(in map[string]any) {
	if v, ok := in["listen"].(string); ok && v != "" {
		c.Listen = v
	}
	if v, ok := toInt(in["mixed_port"]); ok && v > 0 {
		c.MixedPort = v
	}
	if v, ok := in["allow_lan"].(bool); ok {
		c.AllowLan = v
	}
	if v, ok := in["mode"].(string); ok && v != "" {
		c.Mode = v
	}
	if v, ok := in["log_level"].(string); ok && v != "" {
		c.LogLevel = v
	}
	if v, ok := in["enable_tun"].(bool); ok {
		c.EnableTun = v
	}
	if v, ok := toInt(in["tun_mtu"]); ok && v >= 1280 && v <= 65535 {
		c.TunMTU = v
	}
	if v, ok := in["tun_stack"].(string); ok {
		switch v {
		case "system", "gvisor", "mixed":
			c.TunStack = v
		}
	}
	if v, ok := in["lan_redirect"].(bool); ok {
		c.LanRedirect = v
	}
	if v, ok := in["enable_bbr"].(bool); ok {
		c.EnableBBR = v
	}
	if v, ok := in["dns_enabled"].(bool); ok {
		c.DnsEnabled = v
	}
	if ns, ok := toStringSlice(in["dns_nameservers"]); ok {
		c.DnsNameservers = ns
	}
	if v, ok := in["fake_ip_range"].(string); ok && v != "" {
		c.FakeIPRange = v
	}
	if v, ok := toInt(in["refresh_minutes"]); ok && v > 0 {
		c.RefreshMinutes = v
	}
	if v, ok := toInt(in["session_ttl_minutes"]); ok && v > 0 {
		c.SessionTTLMin = v
	}
}

func toInt(v any) (int, bool) {
	switch n := v.(type) {
	case float64:
		return int(n), true
	case int:
		return n, true
	}
	return 0, false
}

func toStringSlice(v any) ([]string, bool) {
	switch t := v.(type) {
	case []string:
		return t, true
	case []any:
		out := make([]string, 0, len(t))
		for _, e := range t {
			if s, ok := e.(string); ok && strings.TrimSpace(s) != "" {
				out = append(out, strings.TrimSpace(s))
			}
		}
		return out, true
	case string:
		parts := strings.Split(t, ",")
		out := make([]string, 0, len(parts))
		for _, s := range parts {
			if strings.TrimSpace(s) != "" {
				out = append(out, strings.TrimSpace(s))
			}
		}
		return out, true
	}
	return nil, false
}
