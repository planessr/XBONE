package core

import (
	"testing"

	"github.com/planessr/xbone-router-panel/internal/config"
)

func TestRender_SubscriptionTakesPrecedence(t *testing.T) {
	sub := `mixed-port: 10808
proxies:
  - name: 节点A
    type: ss
rules:
  - DOMAIN-SUFFIX,example.com,DIRECT
`
	cfg := config.Default()
	cfg.EnableTun = true
	out, err := Render(sub, cfg)
	if err != nil {
		t.Fatalf("Render 失败: %v", err)
	}
	str := string(out)

	// 订阅已有的混合端口不被模板覆盖
	if !contains(str, "mixed-port: 10808") {
		t.Errorf("订阅的 mixed-port 被模板覆盖:\n%s", str)
	}
	// 模板补缺：控制器、DNS、模式
	for _, want := range []string{"external-controller: 127.0.0.1:9090", "mode: rule", "enhanced-mode: fake-ip", "proxy-server-nameserver"} {
		if !contains(str, want) {
			t.Errorf("缺少模板项 %q:\n%s", want, str)
		}
	}
	// 订阅节点与规则保留
	if !contains(str, "节点A") || !contains(str, "DOMAIN-SUFFIX") {
		t.Errorf("订阅内容丢失:\n%s", str)
	}
	// TUN 栈默认 system（性能优先）
	if !contains(str, "stack: system") {
		t.Errorf("TUN 栈未使用 system:\n%s", str)
	}
}

func contains(s, sub string) bool {
	return len(s) >= len(sub) && (indexOf(s, sub) >= 0)
}

func indexOf(s, sub string) int {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return i
		}
	}
	return -1
}
