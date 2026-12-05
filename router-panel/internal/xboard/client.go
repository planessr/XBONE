package xboard

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"
)

// Client 对接 XBoard 面板后端的 HTTP 客户端。
type Client struct {
	baseURL string
	ua      string
	http    *http.Client
}

// NewClient 创建后端客户端。
func NewClient(baseURL, ua string) *Client {
	return &Client{
		baseURL: baseURL,
		ua:      ua,
		http:    &http.Client{Timeout: 15 * time.Second},
	}
}

// Plan 套餐详情。
type Plan struct {
	Name          string  `json:"name"`
	ID            int     `json:"id"`
	Price         float64 `json:"price"`
	Description   string  `json:"description"`
	TransferEnable int64  `json:"transfer_enable"`
	SpeedLimit    int     `json:"speed_limit"`
}

// SubscriptionInfo 订阅信息（对应 /api/v1/user/getSubscribe 的 data）。
type SubscriptionInfo struct {
	SubscribeURL   string `json:"subscribe_url"`
	Plan           *Plan  `json:"plan"`
	Token          string `json:"token"`
	ExpiredAt      int64  `json:"expired_at"`
	U              int64  `json:"u"`
	D              int64  `json:"d"`
	TransferEnable int64  `json:"transfer_enable"`
	PlanID         int    `json:"plan_id"`
	Email          string `json:"email"`
	UUID           string `json:"uuid"`
	DeviceLimit    int    `json:"device_limit"`
	SpeedLimit     int    `json:"speed_limit"`
	NextResetAt    int64  `json:"next_reset_at"`
}

// UserInfo 用户信息（对应 /api/v1/user/info 的 data）。
type UserInfo struct {
	Email    string `json:"email"`
	Avatar   string `json:"avatar"`
	Balance  int    `json:"balance"`
	ExpiredAt int64 `json:"expired_at"`
}

type apiEnvelope struct {
	Data json.RawMessage `json:"data"`
}

// loginResponse 登录响应。
type loginResponse struct {
	Token     string `json:"token"`
	AuthData  string `json:"auth_data"`
}

// Login 登录并返回鉴权 token。
func (c *Client) Login(email, password string) (string, error) {
	body := map[string]string{"email": email, "password": password}
	var env apiEnvelope
	if err := c.doJSON(http.MethodPost, "/api/v1/passport/auth/login", "", body, &env); err != nil {
		return "", err
	}
	var login loginResponse
	if err := json.Unmarshal(env.Data, &login); err != nil {
		return "", fmt.Errorf("登录响应解析失败: %w", err)
	}
	if login.Token == "" {
		return "", fmt.Errorf("登录失败：账号或密码错误")
	}
	return login.Token, nil
}

// Me 拉取用户信息与订阅信息。
func (c *Client) Me(token string) (*UserInfo, *SubscriptionInfo, error) {
	var info UserInfo
	if err := c.getWrapped("/api/v1/user/info", token, &info); err != nil {
		return nil, nil, err
	}
	var sub SubscriptionInfo
	if err := c.getWrapped("/api/v1/user/getSubscribe", token, &sub); err != nil {
		return &info, nil, err
	}
	return &info, &sub, nil
}

func (c *Client) getWrapped(path, token string, out any) error {
	var env apiEnvelope
	if err := c.doJSON(http.MethodGet, path, token, nil, &env); err != nil {
		return err
	}
	if len(env.Data) == 0 || string(env.Data) == "null" {
		return nil
	}
	return json.Unmarshal(env.Data, out)
}

// doJSON 发起 JSON 请求并解析外层 {data:...} 信封。
func (c *Client) doJSON(method, path, token string, body any, out any) error {
	var reader io.Reader
	if body != nil {
		buf, _ := json.Marshal(body)
		reader = bytes.NewReader(buf)
	}
	req, err := http.NewRequest(method, c.baseURL+path, reader)
	if err != nil {
		return err
	}
	req.Header.Set("Accept", "*/*")
	if c.ua != "" {
		req.Header.Set("User-Agent", c.ua)
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return fmt.Errorf("网络请求失败: %w", err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("HTTP %d: %s", resp.StatusCode, string(raw))
	}
	if out == nil {
		return nil
	}
	return json.Unmarshal(raw, out)
}
