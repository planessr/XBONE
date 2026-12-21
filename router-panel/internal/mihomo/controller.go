package mihomo

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// Controller 对接本地 mihomo 内核 external-controller（默认 127.0.0.1:9090）。
type Controller struct {
	baseURL string
	secret  string
	http    *http.Client
}

// NewController 创建内核控制器客户端。
func NewController(addr, secret string) *Controller {
	return &Controller{
		baseURL: "http://" + addr,
		secret:  secret,
		http:    &http.Client{Timeout: 8 * time.Second},
	}
}

// Version 内核版本信息。
type Version struct {
	Version string `json:"version"`
	Meta    bool   `json:"meta"`
}

// Proxy 单个代理/分组。
type Proxy struct {
	Name    string   `json:"name"`
	Type    string   `json:"type"`
	Now     string   `json:"now"`
	All     []string `json:"all"`
	UDPMode bool     `json:"udp"`
}

// NodeInfo 普通节点的类型与最近延迟（毫秒）。
type NodeInfo struct {
	Type  string `json:"type"`
	Delay int    `json:"delay"`
}

// Version 查询内核版本。
func (c *Controller) Version() (*Version, error) {
	var v Version
	if err := c.do(http.MethodGet, "/version", nil, &v); err != nil {
		return nil, err
	}
	return &v, nil
}

// Proxies 拉取全部分组与节点，返回分组列表与节点详情映射。
func (c *Controller) Proxies() ([]Proxy, map[string]NodeInfo, error) {
	var resp struct {
		Proxies map[string]struct {
			Type    string   `json:"type"`
			Now     string   `json:"now"`
			All     []string `json:"all"`
			UDPMode bool     `json:"udp"`
			History []struct {
				Delay int `json:"delay"`
			} `json:"history"`
		} `json:"proxies"`
	}
	if err := c.do(http.MethodGet, "/proxies", nil, &resp); err != nil {
		return nil, nil, err
	}
	out := make([]Proxy, 0, len(resp.Proxies))
	nodes := make(map[string]NodeInfo, len(resp.Proxies))
	for name, p := range resp.Proxies {
		delay := 0
		if n := len(p.History); n > 0 {
			delay = p.History[n-1].Delay
		}
		// 类型统一转小写，便于前端按 selector / url-test / fallback 等判断策略。
		typ := strings.ToLower(p.Type)
		nodes[name] = NodeInfo{Type: typ, Delay: delay}
		out = append(out, Proxy{Name: name, Type: typ, Now: p.Now, All: p.All, UDPMode: p.UDPMode})
	}
	return out, nodes, nil
}

// Delay 测试节点延迟（毫秒）。
func (c *Controller) Delay(name string) (int, error) {
	q := url.Values{}
	q.Set("url", "http://www.gstatic.com/generate_204")
	q.Set("timeout", "5000")
	var resp struct {
		Delay int `json:"delay"`
	}
	path := "/proxies/" + url.PathEscape(name) + "/delay?" + q.Encode()
	if err := c.do(http.MethodGet, path, nil, &resp); err != nil {
		return 0, err
	}
	return resp.Delay, nil
}

// Switch 在指定分组下切换到目标节点。
func (c *Controller) Switch(group, name string) error {
	body := map[string]string{"name": name}
	path := "/proxies/" + url.PathEscape(group)
	return c.do(http.MethodPut, path, body, nil)
}

// Reload 让内核重新加载指定配置文件（force 重载）。
func (c *Controller) Reload(configPath string) error {
	body := map[string]string{"path": configPath}
	return c.do(http.MethodPut, "/configs?force=true", body, nil)
}

// Alive 探测内核控制口是否可达。
func (c *Controller) Alive() bool {
	_, err := c.Version()
	return err == nil
}

func (c *Controller) do(method, path string, body any, out any) error {
	var reader io.Reader
	if body != nil {
		buf, _ := json.Marshal(body)
		reader = bytes.NewReader(buf)
	}
	req, err := http.NewRequest(method, c.baseURL+path, reader)
	if err != nil {
		return err
	}
	if c.secret != "" {
		req.Header.Set("Authorization", "Bearer "+c.secret)
	}
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return fmt.Errorf("内核连接失败: %w", err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("内核 HTTP %d: %s", resp.StatusCode, string(raw))
	}
	if out == nil {
		return nil
	}
	return json.Unmarshal(raw, out)
}

// ConnectionsSnapshot 内核连接统计（用于计算实时速率）。
type ConnectionsSnapshot struct {
	DownloadTotal int64 `json:"downloadTotal"`
	UploadTotal   int64 `json:"uploadTotal"`
}

// Connections 读取内核累计上下行字节。
func (c *Controller) Connections() (*ConnectionsSnapshot, error) {
	var out ConnectionsSnapshot
	if err := c.do(http.MethodGet, "/connections", nil, &out); err != nil {
		return nil, err
	}
	return &out, nil
}
