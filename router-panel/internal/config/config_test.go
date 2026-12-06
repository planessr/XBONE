package config

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoadUAMigration(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "panel.json")

	// 旧版落盘的 FlClash UA 应被迁移为标准标识。
	os.WriteFile(path, []byte(`{"subscription_ua":"FlClash"}`), 0644)
	c, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if c.SubscriptionUA != DefaultSubscriptionUA {
		t.Errorf("旧 FlClash UA 未迁移: %s", c.SubscriptionUA)
	}

	// 空 UA 也回退到默认值。
	os.WriteFile(path, []byte(`{"subscription_ua":""}`), 0644)
	c, _ = Load(path)
	if c.SubscriptionUA != DefaultSubscriptionUA {
		t.Errorf("空 UA 未回退: %s", c.SubscriptionUA)
	}
}

func TestApplySettings(t *testing.T) {
	c := Default()
	c.ApplySettings(map[string]any{
		"mixed_port":      12345.0,
		"allow_lan":       true,
		"mode":            "global",
		"dns_nameservers": []any{"8.8.8.8", "1.1.1.1"},
		"refresh_minutes": 30.0,
		"unknown":         "x",
	})

	if c.MixedPort != 12345 {
		t.Errorf("mixed_port 未更新: %d", c.MixedPort)
	}
	if !c.AllowLan {
		t.Error("allow_lan 未置为 true")
	}
	if c.Mode != "global" {
		t.Errorf("mode 未更新: %s", c.Mode)
	}
	if len(c.DnsNameservers) != 2 {
		t.Errorf("dns_nameservers 数量不符: %v", c.DnsNameservers)
	}
	if c.RefreshMinutes != 30 {
		t.Errorf("refresh_minutes 未更新: %d", c.RefreshMinutes)
	}

	// 空值/零值应跳过，保留原值。
	c.ApplySettings(map[string]any{"mixed_port": 0.0, "mode": ""})
	if c.MixedPort != 12345 {
		t.Errorf("零值不应覆盖 mixed_port: %d", c.MixedPort)
	}
	if c.Mode != "global" {
		t.Errorf("空字符串不应覆盖 mode: %s", c.Mode)
	}
}

func TestApplySettingsDNSString(t *testing.T) {
	c := Default()
	c.ApplySettings(map[string]any{"dns_nameservers": "223.5.5.5, 119.29.29.29"})
	if len(c.DnsNameservers) != 2 || c.DnsNameservers[0] != "223.5.5.5" {
		t.Errorf("字符串 DNS 解析失败: %v", c.DnsNameservers)
	}
}
