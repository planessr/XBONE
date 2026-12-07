package xboard

import (
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
)

// SubscriptionResult 拉取并解密后的订阅结果。
type SubscriptionResult struct {
	Content          string `json:"content"`
	UserInfo         string `json:"user_info"`
	Encrypted        bool   `json:"encrypted"`
	KeyUsed          string `json:"key_used,omitempty"`
	OriginalURL      string `json:"original_url"`
	Warning          string `json:"warning,omitempty"`
}

// FetchSubscription 拉取订阅链接内容并按客户端同款流程解密；解不开则按明文兜底。
func FetchSubscription(baseURL, ua, subURL, decryptKey string, fallbackKeys []string) (*SubscriptionResult, error) {
	if subURL == "" {
		return nil, fmt.Errorf("订阅链接为空")
	}
	client := &http.Client{Timeout: 30 * time.Second}
	req, err := http.NewRequest(http.MethodGet, subURL, nil)
	if err != nil {
		return nil, fmt.Errorf("订阅链接无效: %w", err)
	}
	req.Header.Set("Accept", "*/*")
	if ua != "" {
		req.Header.Set("User-Agent", ua)
	}
	resp, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("订阅请求失败: %w", err)
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(resp.Body)
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		// 附带响应体片段，便于区分 403（账号封禁/过期/流量用尽/设备超限）、404（套餐不存在）等。
		snippet := strings.TrimSpace(string(body))
		if len(snippet) > 200 {
			snippet = snippet[:200]
		}
		if snippet != "" {
			return nil, fmt.Errorf("订阅 HTTP %d: %s", resp.StatusCode, snippet)
		}
		return nil, fmt.Errorf("订阅 HTTP %d", resp.StatusCode)
	}
	userInfo := resp.Header.Get("subscription-userinfo")

	raw := strings.TrimSpace(string(body))
	// 兼容 JSON 信封 {"data": "密文"}
	if strings.HasPrefix(raw, "{") {
		var env struct {
			Data string `json:"data"`
		}
		if err := json.Unmarshal([]byte(raw), &env); err == nil && env.Data != "" {
			raw = env.Data
		}
	}

	keys := append([]string{decryptKey}, fallbackKeys...)
	for _, k := range keys {
		if k == "" {
			continue
		}
		if content, err := decryptXBoard(raw, k); err == nil && looksLikeClashConfig(content) {
			return &SubscriptionResult{Content: content, UserInfo: userInfo, Encrypted: true, KeyUsed: k, OriginalURL: subURL}, nil
		}
	}
	// 解密未通过：按明文订阅内容原样返回
	return &SubscriptionResult{Content: raw, UserInfo: userInfo, Encrypted: false, OriginalURL: subURL}, nil
}

// decryptXBoard 复刻客户端 XOR + 双层 Base64 解密。
func decryptXBoard(enc, key string) (string, error) {
	decoded, err := base64.StdEncoding.DecodeString(strings.TrimSpace(enc))
	if err != nil {
		return "", err
	}
	xored := xorBytes(decoded, []byte(key))
	layer1, err := base64.StdEncoding.DecodeString(string(xored))
	if err != nil {
		return "", err
	}
	original := string(layer1)
	// 尝试再剥一层 Base64
	if extra, err := base64.StdEncoding.DecodeString(original); err == nil && looksLikeClashConfig(string(extra)) {
		return string(extra), nil
	}
	return original, nil
}

func xorBytes(data, key []byte) []byte {
	out := make([]byte, len(data))
	if len(key) == 0 {
		copy(out, data)
		return out
	}
	for i := range data {
		out[i] = data[i] ^ key[i%len(key)]
	}
	return out
}

// looksLikeClashConfig 粗判断是否为有效 Clash/mihomo 配置。
func looksLikeClashConfig(content string) bool {
	lines := strings.Split(content, "\n")
	for _, line := range lines {
		t := strings.TrimSpace(line)
		if strings.HasPrefix(t, "proxies:") || strings.HasPrefix(t, "rules:") ||
			strings.HasPrefix(t, "- name:") || strings.HasPrefix(t, "port:") ||
			strings.Contains(content, "mixed-port:") {
			return true
		}
	}
	return false
}
