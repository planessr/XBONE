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
