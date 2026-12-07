package core

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/planessr/xbone-router-panel/internal/config"
)

// 回归：Store 与主流程共享配置指针，保存设置后重渲染必须读到最新的
// enable_tun / tun_stack，而不是旧副本。
func TestStore_ApplySettingsReflectsInRender(t *testing.T) {
	dir := t.TempDir()
	cfg := config.Default()
	cfg.CoreConfigDir = dir
	cfg.CoreConfigFile = filepath.Join(dir, "config.yaml")

	s := NewStore(&cfg)
	cfg.EnableTun = true
	cfg.TunStack = "mixed"

	if err := s.SaveContent("proxies: []\n"); err != nil {
		t.Fatal(err)
	}
	b, err := os.ReadFile(cfg.CoreConfigFile)
	if err != nil {
		t.Fatal(err)
	}
	str := string(b)
	if !strings.Contains(str, "tun:") {
		t.Errorf("重渲染配置缺少 tun 段:\n%s", str)
	}
	if !strings.Contains(str, "stack: mixed") {
		t.Errorf("重渲染配置缺少 TUN 栈:\n%s", str)
	}
}
