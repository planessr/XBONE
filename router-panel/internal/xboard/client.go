package xboard

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// FlexFloat64 兼容后端把同一数字字段返回成纯数字或字符串（如 "1.0"）两种形态。
type FlexFloat64 float64

// UnmarshalJSON 同时接受数字、数字字符串；空串或 null 记为 0。
func (f *FlexFloat64) UnmarshalJSON(data []byte) error {
	trimmed := strings.TrimSpace(string(data))
	if trimmed == "" || trimmed == "null" {
		*f = 0
		return nil
	}
	if data[0] != '"' {
		var n float64
		if err := json.Unmarshal(data, &n); err != nil {
			return err
		}
		*f = FlexFloat64(n)
		return nil
	}
	var str string
	if err := json.Unmarshal(data, &str); err != nil {
		return err
	}
	str = strings.TrimSpace(str)
	if str == "" {
		*f = 0
		return nil
	}
	n, err := strconv.ParseFloat(str, 64)
	if err != nil {
		return err
	}
	*f = FlexFloat64(n)
	return nil
}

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
	Balance  float64 `json:"balance"`
	ExpiredAt int64 `json:"expired_at"`
}

// apiEnvelope 通用响应外壳。
type apiEnvelope struct {
	Data json.RawMessage `json:"data"`
}

type responseEnvelope struct {
	Status  string          `json:"status"`
	Success *bool           `json:"success"`
	Message string          `json:"message"`
	Data    json.RawMessage `json:"data"`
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
	// 后端后续接口认的鉴权凭证优先是 auth_data（可能已带 Bearer 前缀），缺省回退 token。
	if login.AuthData != "" {
		return login.AuthData, nil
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

// ---- 业务数据：流量明细 / 公告 / 工单 / 知识库 ----

// TrafficLogEntry 单条流量使用记录。
type TrafficLogEntry struct {
	U        int64  `json:"u"`
	D        int64  `json:"d"`
	RecordAt int64  `json:"record_at"`
	ServerRate *FlexFloat64 `json:"server_rate"`
}

// Notice 公告条目。
type Notice struct {
	ID        int    `json:"id"`
	Title     string `json:"title"`
	Content   string `json:"content"`
	Show      bool   `json:"show"`
	CreatedAt int64  `json:"created_at"`
	UpdatedAt int64  `json:"updated_at"`
}

// Ticket 工单条目。
type Ticket struct {
	ID          int    `json:"id"`
	Level       int    `json:"level"`
	ReplyStatus int    `json:"reply_status"`
	Status      int    `json:"status"`
	Subject     string `json:"subject"`
	Message     string `json:"message"`
	CreatedAt   int64  `json:"created_at"`
	UpdatedAt   int64  `json:"updated_at"`
}

// TicketMessage 工单单条对话。
type TicketMessage struct {
	ID        int    `json:"id"`
	TicketID  int    `json:"ticket_id"`
	IsMe      bool   `json:"is_me"`
	Message   string `json:"message"`
	CreatedAt int64  `json:"created_at"`
}

// TicketDetail 工单详情（含对话记录）。
type TicketDetail struct {
	ID          int             `json:"id"`
	Level       int             `json:"level"`
	ReplyStatus int             `json:"reply_status"`
	Status      int             `json:"status"`
	Subject     string          `json:"subject"`
	Messages    []TicketMessage `json:"messages"`
	CreatedAt   int64           `json:"created_at"`
	UpdatedAt   int64           `json:"updated_at"`
}

// UnmarshalJSON 兼容后端对话列表字段：标准 XBoard 输出为 message，
// 部分变体为 messages；解析后统一归入 Messages 供前端使用。
func (d *TicketDetail) UnmarshalJSON(b []byte) error {
	type plain TicketDetail
	var raw struct {
		plain
		Message  []TicketMessage `json:"message"`
		Messages []TicketMessage `json:"messages"`
	}
	if err := json.Unmarshal(b, &raw); err != nil {
		return err
	}
	*d = TicketDetail(raw.plain)
	switch {
	case len(raw.Message) > 0:
		d.Messages = raw.Message
	case len(raw.Messages) > 0:
		d.Messages = raw.Messages
	default:
		d.Messages = []TicketMessage{}
	}
	return nil
}

// KnowledgeArticle 知识库文章。
type KnowledgeArticle struct {
	ID        int    `json:"id"`
	Category  string `json:"category"`
	Title     string `json:"title"`
	Body      string `json:"body"`
	UpdatedAt int64  `json:"updated_at"`
}

// OrderPlan 订单内套餐信息。
type OrderPlan struct {
	ID           int     `json:"id"`
	Name         string  `json:"name"`
	OnetimePrice float64 `json:"onetime_price"`
	Content      string  `json:"content"`
}

// Order 订单条目。
type Order struct {
	PlanID      int        `json:"plan_id"`
	TradeNo     string     `json:"trade_no"`
	TotalAmount float64    `json:"total_amount"`
	Period      string     `json:"period"`
	Status      int        `json:"status"`
	CreatedAt   int64      `json:"created_at"`
	Plan        *OrderPlan `json:"plan"`
}

// InviteCode 邀请码。
type InviteCode struct {
	UserID    int    `json:"user_id"`
	Code      string `json:"code"`
	PV        int    `json:"pv"`
	Status    bool   `json:"status"`
	CreatedAt int64  `json:"created_at"`
	UpdatedAt int64  `json:"updated_at"`
}

// InviteInfo 邀请信息，stat: [总邀请, 总佣金, 待处理, 返利比例, 可用佣金]。
type InviteInfo struct {
	Codes []InviteCode `json:"codes"`
	Stat  []float64    `json:"stat"`
}

// CommissionDetail 佣金明细。
type CommissionDetail struct {
	ID          int    `json:"id"`
	OrderAmount int    `json:"order_amount"`
	TradeNo     string `json:"trade_no"`
	GetAmount   int    `json:"get_amount"`
	CreatedAt   int64  `json:"created_at"`
}

// MarketPlan 可购买套餐（价格单位为分，前端展示时 /100）。
type MarketPlan struct {
	ID             int       `json:"id"`
	GroupID        int       `json:"group_id"`
	TransferEnable float64   `json:"transfer_enable"`
	Name           string    `json:"name"`
	Tags           []string  `json:"tags"`
	SpeedLimit     int       `json:"speed_limit"`
	Show           bool      `json:"show"`
	Content        string    `json:"content"`
	OnetimePrice   float64   `json:"onetime_price"`
	MonthPrice     float64   `json:"month_price"`
	QuarterPrice   float64   `json:"quarter_price"`
	HalfYearPrice  float64   `json:"half_year_price"`
	YearPrice      float64   `json:"year_price"`
	TwoYearPrice   float64   `json:"two_year_price"`
	ThreeYearPrice float64   `json:"three_year_price"`
	DeviceLimit    int       `json:"device_limit"`
	Sell           bool      `json:"sell"`
	Renew          bool      `json:"renew"`
}

// CouponData 校验通过的优惠券。type: 1=金额折扣(分), 2=百分比折扣。
type CouponData struct {
	ID            int      `json:"id"`
	Name          string   `json:"name"`
	Code          string   `json:"code"`
	Type          int      `json:"type"`
	Value         int      `json:"value"`
	LimitUse      int      `json:"limit_use"`
	LimitPlanIDs  []string `json:"limit_plan_ids"`
	StartedAt     int64    `json:"started_at"`
	EndedAt       int64    `json:"ended_at"`
}

// PaymentMethod 支付方式。
type PaymentMethod struct {
	ID          any              `json:"id"`
	Name        string           `json:"name"`
	Icon        string           `json:"icon"`
	IsAvailable bool             `json:"is_available"`
	Config      map[string]any   `json:"config"`
}

// CheckoutResult 结账结果：type=-1 余额/免费成功，0 跳转支付，1 二维码支付。
type CheckoutResult struct {
	Type int `json:"type"`
	Data any `json:"data"`
}

// TrafficLog 拉取本月流量使用记录。
func (c *Client) TrafficLog(token string) ([]TrafficLogEntry, error) {
	data, err := c.getRaw("/api/v1/user/stat/getTrafficLog", token)
	if err != nil {
		return nil, err
	}
	var list []TrafficLogEntry
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		return nil, err
	}
	return list, nil
}

// Notices 拉取公告列表（兼容 data 直接为数组或包裹在 {data:[...]} 内）。
func (c *Client) Notices(token string) ([]Notice, error) {
	data, err := c.getRaw("/api/v1/user/notice/fetch", token)
	if err != nil {
		return nil, err
	}
	var list []Notice
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		var wrapper struct {
			Data []Notice `json:"data"`
		}
		if err2 := json.Unmarshal(data, &wrapper); err2 != nil {
			return nil, err
		}
		list = wrapper.Data
	}
	return list, nil
}

// Tickets 拉取工单列表。
func (c *Client) Tickets(token string) ([]Ticket, error) {
	data, err := c.getRaw("/api/v1/user/ticket/fetch", token)
	if err != nil {
		return nil, err
	}
	var list []Ticket
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		return nil, err
	}
	return list, nil
}

// Knowledge 拉取知识库文章，按分类分组返回。
func (c *Client) Knowledge(token string) (map[string][]KnowledgeArticle, error) {
	grouped := map[string][]KnowledgeArticle{}
	for _, path := range []string{
		"/api/v1/user/knowledge/fetch?language=zh-CN",
		"/api/v1/user/knowledge/fetch",
	} {
		data, err := c.getRaw(path, token)
		if err != nil {
			return nil, err
		}
		if len(data) == 0 || string(data) == "null" {
			continue
		}
		var asMap map[string][]KnowledgeArticle
		if err := json.Unmarshal(data, &asMap); err == nil {
			grouped = asMap
		} else {
			var asList []KnowledgeArticle
			if err := json.Unmarshal(data, &asList); err != nil {
				return nil, err
			}
			grouped["其他"] = asList
		}
		if len(grouped) > 0 {
			break
		}
	}
	return grouped, nil
}

func (c *Client) getRaw(path, token string) (json.RawMessage, error) {
	var env apiEnvelope
	if err := c.doJSON(http.MethodGet, path, token, nil, &env); err != nil {
		return nil, err
	}
	return env.Data, nil
}

// CreateTicket 提交新工单。level: 0=低 1=中 2=高。
func (c *Client) CreateTicket(token, subject, message string, level int) error {
	body := map[string]any{"subject": subject, "message": message, "level": level}
	return c.doJSON(http.MethodPost, "/api/v1/user/ticket/save", token, body, nil)
}

// ReplyTicket 回复指定工单。
func (c *Client) ReplyTicket(token string, id int, message string) error {
	body := map[string]any{"id": id, "message": message}
	return c.doJSON(http.MethodPost, "/api/v1/user/ticket/reply", token, body, nil)
}

// CloseTicket 关闭指定工单。
func (c *Client) CloseTicket(token string, id int) error {
	body := map[string]any{"id": id}
	return c.doJSON(http.MethodPost, "/api/v1/user/ticket/close", token, body, nil)
}

// TicketDetail 拉取工单详情与对话记录。
func (c *Client) TicketDetail(token string, id int) (*TicketDetail, error) {
	data, err := c.getRaw(fmt.Sprintf("/api/v1/user/ticket/fetch?id=%d", id), token)
	if err != nil {
		return nil, err
	}
	var d TicketDetail
	if len(data) == 0 || string(data) == "null" {
		return &d, nil
	}
	if err := json.Unmarshal(data, &d); err != nil {
		return nil, err
	}
	if d.Messages == nil {
		d.Messages = []TicketMessage{}
	}
	return &d, nil
}

// Ping 探测后端网络是否可达（401/200 均算连通，仅网络层错误视为失败）。
func (c *Client) Ping() error {
	req, err := http.NewRequest(http.MethodGet, c.baseURL+"/api/v1/user/info", nil)
	if err != nil {
		return err
	}
	req.Header.Set("Accept", "*/*")
	resp, err := c.http.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	return nil
}

// Orders 拉取订单列表（兼容 data 直接为数组或包裹在 {data:[...]} 内）。
func (c *Client) Orders(token string) ([]Order, error) {
	data, err := c.getRaw("/api/v1/user/order/fetch", token)
	if err != nil {
		return nil, err
	}
	var list []Order
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		var wrapper struct {
			Data []Order `json:"data"`
		}
		if err2 := json.Unmarshal(data, &wrapper); err2 != nil {
			return nil, err
		}
		list = wrapper.Data
	}
	return list, nil
}

// CancelOrder 取消指定订单。
func (c *Client) CancelOrder(token, tradeNo string) error {
	body := map[string]any{"trade_no": tradeNo}
	return c.doJSON(http.MethodPost, "/api/v1/user/order/cancel", token, body, nil)
}

// PaymentMethods 拉取可用支付方式。
func (c *Client) PaymentMethods(token string) ([]PaymentMethod, error) {
	data, err := c.getRaw("/api/v1/user/order/getPaymentMethod", token)
	if err != nil {
		return nil, err
	}
	var list []PaymentMethod
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		var wrapper struct {
			Data []PaymentMethod `json:"data"`
		}
		if err2 := json.Unmarshal(data, &wrapper); err2 != nil {
			return nil, err
		}
		list = wrapper.Data
	}
	return list, nil
}

// Checkout 提交结账，返回支付结果（type=-1 成功，0/1 为跳转或二维码链接）。
func (c *Client) Checkout(token, tradeNo, method string) (*CheckoutResult, error) {	body := map[string]any{"trade_no": tradeNo, "method": method}
	var env apiEnvelope
	if err := c.doJSON(http.MethodPost, "/api/v1/user/order/checkout", token, body, &env); err != nil {
		return nil, err
	}
	var outer struct {
		Type int             `json:"type"`
		Data json.RawMessage `json:"data"`
	}
	res := &CheckoutResult{}
	if len(env.Data) > 0 && string(env.Data) != "null" {
		if err := json.Unmarshal(env.Data, &outer); err == nil {
			// 兼容格式1：data 内部再包一层 {type, data}
			var inner map[string]any
			if json.Unmarshal(outer.Data, &inner) == nil {
				if t, ok := inner["type"]; ok {
					if f, ok := t.(float64); ok {
						outer.Type = int(f)
					}
					if d, ok := inner["data"]; ok {
						res.Data = d
					}
				}
			}
			if res.Data == nil {
				var v any
				if json.Unmarshal(outer.Data, &v) == nil {
					res.Data = v
				}
			}
			res.Type = outer.Type
		} else {
			var v any
			if json.Unmarshal(env.Data, &v) == nil {
				res.Data = v
			}
		}
	}
	return res, nil
}

// Plans 拉取可购买套餐列表。
func (c *Client) Plans(token string) ([]MarketPlan, error) {
	data, err := c.getRaw("/api/v1/user/plan/fetch", token)
	if err != nil {
		return nil, err
	}
	var list []MarketPlan
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		var wrapper struct {
			Data []MarketPlan `json:"data"`
		}
		if err2 := json.Unmarshal(data, &wrapper); err2 != nil {
			return nil, err
		}
		list = wrapper.Data
	}
	return list, nil
}

// CreateOrder 创建订单并返回订单号。couponCode 可为空。
func (c *Client) CreateOrder(token string, planID int, period, couponCode string) (string, error) {
	body := map[string]any{"plan_id": planID, "period": period}
	if strings.TrimSpace(couponCode) != "" {
		body["coupon_code"] = strings.TrimSpace(couponCode)
	}
	var env apiEnvelope
	if err := c.doJSON(http.MethodPost, "/api/v1/user/order/save", token, body, &env); err != nil {
		return "", err
	}
	var tradeNo string
	if len(env.Data) > 0 && string(env.Data) != "null" {
		if err := json.Unmarshal(env.Data, &tradeNo); err != nil {
			var obj struct {
				TradeNo string `json:"trade_no"`
			}
			if err2 := json.Unmarshal(env.Data, &obj); err2 == nil {
				tradeNo = obj.TradeNo
			}
		}
	}
	if tradeNo == "" {
		return "", fmt.Errorf("创建订单失败：未返回订单号")
	}
	return tradeNo, nil
}

// CheckCoupon 校验优惠券是否适用于指定套餐。
func (c *Client) CheckCoupon(token, code string, planID int) (*CouponData, error) {
	body := map[string]any{"code": strings.TrimSpace(code), "plan_id": planID}
	var env apiEnvelope
	if err := c.doJSON(http.MethodPost, "/api/v1/user/coupon/check", token, body, &env); err != nil {
		return nil, err
	}
	var coupon CouponData
	if len(env.Data) > 0 && string(env.Data) != "null" {
		if err := json.Unmarshal(env.Data, &coupon); err != nil {
			return nil, err
		}
	}
	if coupon.Code == "" {
		coupon.Code = strings.TrimSpace(code)
	}
	return &coupon, nil
}

// WithdrawCommission 提现佣金。amount 单位为元，method/account 为提现方式与收款账号。
func (c *Client) WithdrawCommission(token string, amount float64, method, account string) error {
	body := map[string]any{"amount": amount, "method": method, "account": account}
	return c.doJSON(http.MethodPost, "/api/v1/user/invite/withdraw", token, body, nil)
}

// TransferCommission 将可用佣金划转至钱包余额。amount 单位为元。
func (c *Client) TransferCommission(token string, amount float64) error {
	body := map[string]any{"amount": amount}
	return c.doJSON(http.MethodPost, "/api/v1/user/invite/transfer", token, body, nil)
}

// InviteInfo 拉取邀请码与邀请统计。
func (c *Client) InviteInfo(token string) (*InviteInfo, error) {
	data, err := c.getRaw("/api/v1/user/invite/fetch", token)
	if err != nil {
		return nil, err
	}
	var info InviteInfo
	if len(data) == 0 || string(data) == "null" {
		return &info, nil
	}
	if err := json.Unmarshal(data, &info); err != nil {
		return nil, err
	}
	return &info, nil
}

// CommissionDetails 拉取佣金明细。
func (c *Client) CommissionDetails(token string, current, pageSize int) ([]CommissionDetail, error) {
	path := fmt.Sprintf("/api/v1/user/invite/details?current=%d&page_size=%d", current, pageSize)
	data, err := c.getRaw(path, token)
	if err != nil {
		return nil, err
	}
	var list []CommissionDetail
	if len(data) == 0 || string(data) == "null" {
		return list, nil
	}
	if err := json.Unmarshal(data, &list); err != nil {
		var wrapper struct {
			Data []CommissionDetail `json:"data"`
		}
		if err2 := json.Unmarshal(data, &wrapper); err2 != nil {
			return nil, err
		}
		list = wrapper.Data
	}
	return list, nil
}

// GenerateInviteCode 生成新邀请码。
func (c *Client) GenerateInviteCode(token string) error {
	return c.doJSON(http.MethodGet, "/api/v1/user/invite/save", token, nil, nil)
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
		auth := token
		if !strings.HasPrefix(auth, "Bearer ") {
			auth = "Bearer " + auth
		}
		req.Header.Set("Authorization", auth)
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
	var env responseEnvelope
	_ = json.Unmarshal(raw, &env)

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		msg := strings.TrimSpace(env.Message)
		if msg == "" {
			msg = fmt.Sprintf("HTTP %d", resp.StatusCode)
			if s := strings.TrimSpace(string(raw)); s != "" {
				if len(s) > 200 {
					s = s[:200]
				}
				msg += ": " + s
			}
		}
		return fmt.Errorf("%s", msg)
	}

	// HTTP 200 但业务状态为 fail / success=false 时，抛出后端返回的提示
	if env.Status == "fail" || (env.Success != nil && !*env.Success) {
		msg := strings.TrimSpace(env.Message)
		if msg == "" {
			msg = "请求失败"
		}
		return fmt.Errorf("%s", msg)
	}

	if out == nil {
		return nil
	}
	return json.Unmarshal(raw, out)
}
