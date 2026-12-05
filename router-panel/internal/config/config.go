package config

import (
	"encoding/json"
	"os"
)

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
	DnsEnabled  bool     `json:"dns_enabled"`
	DnsNameservers []string `json:"dns_nameservers"`
	FakeIPRange string   `json:"fake_ip_range"`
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
		SubscriptionUA:  "FlClash",
		MihomoController: "127.0.0.1:9090",
		MihomoSecret:    "",
		CoreBinary:      "/usr/local/bin/mihomo",
		CoreConfigDir:   "/etc/xbone-panel",
		CoreConfigFile:  "/etc/xbone-panel/config.yaml",
		CoreGeoDir:      "/etc/xbone-panel",
		RefreshMinutes:  60,
		MixedPort:       7890,
		AllowLan:        false,
		Mode:            "rule",
		LogLevel:        "info",
		EnableTun:       false,
		DnsEnabled:      true,
		DnsNameservers:  []string{"223.5.5.5", "119.29.29.29"},
		FakeIPRange:     "198.18.0.1/16",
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
	if len(cfg.FallbackKeys) == 0 {
		cfg.FallbackKeys = Default().FallbackKeys
	}
	if cfg.SessionTTLMin <= 0 {
		cfg.SessionTTLMin = 1440
	}
	if cfg.RefreshMinutes <= 0 {
		cfg.RefreshMinutes = 60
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
