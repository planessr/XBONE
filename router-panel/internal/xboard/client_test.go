package xboard

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestTicketDetailUnmarshal_MessageField(t *testing.T) {
	// 标准 XBoard 后端详情：对话列表挂在 message 字段。
	raw := []byte(`{
		"id": 7,
		"level": 1,
		"reply_status": 1,
		"status": 0,
		"subject": "网络卡顿",
		"message": [
			{"id": 101, "ticket_id": 7, "is_me": true,  "message": "我这边很卡", "created_at": 1700000000, "updated_at": 1700000000},
			{"id": 102, "ticket_id": 7, "is_me": false, "message": "已为您排查", "created_at": 1700000100, "updated_at": 1700000100}
		],
		"created_at": 1700000000,
		"updated_at": 1700000100
	}`)

	var d TicketDetail
	if err := json.Unmarshal(raw, &d); err != nil {
		t.Fatalf("解析失败: %v", err)
	}
	if len(d.Messages) != 2 {
		t.Fatalf("期望 2 条对话，实际 %d", len(d.Messages))
	}
	if d.Messages[0].Message != "我这边很卡" || !d.Messages[0].IsMe {
		t.Errorf("首条消息解析错误: %+v", d.Messages[0])
	}
	if d.Messages[1].IsMe {
		t.Errorf("第二条应为客服消息")
	}
}

func TestTicketDetailUnmarshal_MessagesField(t *testing.T) {
	// 兼容 messages 字段的变体后端。
	raw := []byte(`{"id":3,"subject":"x","messages":[{"id":1,"ticket_id":3,"is_me":true,"message":"hi","created_at":1700000000}]}`)
	var d TicketDetail
	if err := json.Unmarshal(raw, &d); err != nil {
		t.Fatalf("解析失败: %v", err)
	}
	if len(d.Messages) != 1 || d.Messages[0].Message != "hi" {
		t.Errorf("messages 字段解析错误: %+v", d.Messages)
	}
}

func TestTrafficLog_FlexFloat64AcceptsStringAndNumber(t *testing.T) {
	// 后端可能把倍率返回成字符串或纯数字，两种都应解析成功。
	cases := []struct {
		raw  string
		want float64
	}{
		{`"1.5"`, 1.5},
		{`2`, 2},
		{`" "`, 0},
	}
	for _, c := range cases {
		var e TrafficLogEntry
		raw := []byte(`{"u":1,"d":2,"record_at":1,"server_rate":` + c.raw + `}`)
		if err := json.Unmarshal(raw, &e); err != nil {
			t.Fatalf("解析 %s 失败: %v", c.raw, err)
		}
		if e.ServerRate == nil || float64(*e.ServerRate) != c.want {
			t.Errorf("server_rate 期望 %v，实际 %v", c.want, e.ServerRate)
		}
	}
	// null 时指针字段保持 nil，不应报错。
	var e TrafficLogEntry
	if err := json.Unmarshal([]byte(`{"u":1,"d":2,"record_at":1,"server_rate":null}`), &e); err != nil {
		t.Fatalf("null 解析失败: %v", err)
	}
	if e.ServerRate != nil {
		t.Errorf("null 时期望 nil，实际 %v", e.ServerRate)
	}
}

func TestDoJSON_BusinessFailReturnsMessage(t *testing.T) {
	// HTTP 200 但 status=fail，应抛出后端 message 而不是静默成功。
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(`{"status":"fail","message":"请等待客服回复","data":null}`))
	}))
	defer srv.Close()

	c := NewClient(srv.URL, "FlClash")
	err := c.doJSON(http.MethodPost, "/api/v1/user/ticket/reply", "", map[string]any{"id": 1, "message": "hi"}, nil)
	if err == nil {
		t.Fatal("业务失败应返回错误")
	}
	if got := err.Error(); got != "请等待客服回复" {
		t.Errorf("错误信息应为后端提示，实际: %s", got)
	}
}

func TestLogin_PrefersAuthData(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"status":"success","message":"操作成功","data":{"token":"caf088","auth_data":"Bearer Uvk63"},"error":null}`))
	}))
	defer srv.Close()

	c := NewClient(srv.URL, "FlClash")
	cred, err := c.Login("a@qq.com", "pw")
	if err != nil {
		t.Fatalf("登录失败: %v", err)
	}
	if cred != "Bearer Uvk63" {
		t.Errorf("应优先返回 auth_data，实际: %q", cred)
	}
}

func TestLogin_FallbackTokenWhenNoAuthData(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"status":"success","data":{"token":"tok123"}}`))
	}))
	defer srv.Close()

	c := NewClient(srv.URL, "FlClash")
	cred, err := c.Login("a@qq.com", "pw")
	if err != nil {
		t.Fatalf("登录失败: %v", err)
	}
	if cred != "tok123" {
		t.Errorf("缺 auth_data 时应回退 token，实际: %q", cred)
	}
}

func TestDoJSON_AuthHeaderToleratesBearerPrefix(t *testing.T) {
	var gotAuth string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotAuth = r.Header.Get("Authorization")
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"status":"success","data":null}`))
	}))
	defer srv.Close()

	c := NewClient(srv.URL, "")

	// 凭证已带 Bearer 前缀，不应重复拼接
	_ = c.doJSON(http.MethodGet, "/x", "Bearer abc", nil, nil)
	if gotAuth != "Bearer abc" {
		t.Errorf("已带前缀时不应重复拼接 Bearer，实际: %q", gotAuth)
	}

	// 裸凭证应补上 Bearer 前缀
	_ = c.doJSON(http.MethodGet, "/x", "abc", nil, nil)
	if gotAuth != "Bearer abc" {
		t.Errorf("裸凭证应补 Bearer，实际: %q", gotAuth)
	}
}
