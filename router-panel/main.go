package main

import (
	"embed"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/planessr/xbone-router-panel/internal/auth"
	"github.com/planessr/xbone-router-panel/internal/config"
	"github.com/planessr/xbone-router-panel/internal/core"
	"github.com/planessr/xbone-router-panel/internal/mihomo"
	"github.com/planessr/xbone-router-panel/internal/sysctl"
	"github.com/planessr/xbone-router-panel/internal/xboard"
)

//go:embed web
var webFS embed.FS

// Version 面板构建版本（CI 通过 -ldflags "-X main.Version=<hash>" 注入）。
var Version = "dev"

const (
	releaseOwner = "planessr"
	releaseRepo  = "XBONE"
)

func main() {
	cfgPath := flag.String("config", "config.json", "配置文件路径（JSON）")
	flag.Parse()

	cfgVal, err := config.Load(*cfgPath)
	if err != nil {
		log.Fatalf("读取配置失败: %v", err)
	}
	cfg := &cfgVal

	client := xboard.NewClient(cfg.PanelURL, cfg.SubscriptionUA)
	coreCtl := mihomo.NewController(cfg.MihomoController, cfg.MihomoSecret)
	store := core.NewStore(cfg)
	store.LoadPersisted()
	// 启动即按当前设置重渲染一次内核配置，确保 TUN / DNS / 端口等模板字段落盘，
	// 不依赖网页保存或定时刷新触发。
	if store.LastRaw() != "" {
		if err := store.SaveContent(store.LastRaw()); err != nil {
			log.Printf("启动重渲染内核配置失败: %v", err)
		}
	}
	coreMgr := core.NewManager(*cfg)
	// 启动时按持久化设置应用 BBR 拥塞控制；失败仅记日志，不阻断面板。
	if err := sysctl.ApplyBBR(cfg.EnableBBR); err != nil {
		log.Printf("BBR 初始化: %v", err)
	}
	sessions := auth.NewManager(time.Duration(cfg.SessionTTLMin) * time.Minute)

	mux := http.NewServeMux()

	// ---- 面板自身访问鉴权 ----
	mux.HandleFunc("/api/panel/status", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{"auth_enabled": cfg.AuthEnabled()})
	})

	mux.HandleFunc("/api/panel/login", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Password string `json:"password"`
		}
		if !readJSON(r, &req) {
			writeErr(w, http.StatusBadRequest, "请求参数无效")
			return
		}
		stored := cfg.PanelPasswordHash
		if stored == "" {
			stored = cfg.PanelPassword
		}
		if !cfg.AuthEnabled() || auth.VerifyPassword(req.Password, stored) {
			writeJSON(w, http.StatusOK, map[string]string{"panel_token": sessions.Issue()})
			return
		}
		writeErr(w, http.StatusUnauthorized, "口令错误")
	})

	mux.HandleFunc("/api/panel/password", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Old string `json:"old_password"`
			New string `json:"new_password"`
		}
		if !readJSON(r, &req) {
			writeErr(w, http.StatusBadRequest, "请求参数无效")
			return
		}
		if len(req.New) < 6 {
			writeErr(w, http.StatusBadRequest, "新口令至少 6 位")
			return
		}
		stored := cfg.PanelPasswordHash
		if stored == "" {
			stored = cfg.PanelPassword
		}
		if cfg.AuthEnabled() && !auth.VerifyPassword(req.Old, stored) {
			writeErr(w, http.StatusUnauthorized, "原口令错误")
			return
		}
		hash, err := auth.HashPassword(req.New)
		if err != nil {
			writeErr(w, http.StatusInternalServerError, "口令生成失败")
			return
		}
		cfg.PanelPasswordHash = hash
		cfg.PanelPassword = "" // 迁移到哈希后不再保留明文
		if err := cfg.Save(*cfgPath); err != nil {
			log.Printf("写回配置失败: %v", err)
			writeErr(w, http.StatusInternalServerError, "配置保存失败")
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/panel/logout", func(w http.ResponseWriter, r *http.Request) {
		sessions.Revoke(r.Header.Get("X-Panel-Token"))
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	// ---- XBoard 账号接口 ----
	mux.HandleFunc("/api/login", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Email    string `json:"email"`
			Password string `json:"password"`
		}
		if !readJSON(r, &req) {
			writeErr(w, http.StatusBadRequest, "请求参数无效")
			return
		}
		if strings.TrimSpace(req.Email) == "" || req.Password == "" {
			writeErr(w, http.StatusBadRequest, "邮箱和密码不能为空")
			return
		}
		token, err := client.Login(req.Email, req.Password)
		if err != nil {
			writeErr(w, http.StatusUnauthorized, err.Error())
			return
		}
		store.SetToken(token)
		writeJSON(w, http.StatusOK, map[string]string{"token": token, "email": req.Email})
	})

	mux.HandleFunc("/api/me", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		user, sub, err := client.Me(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"user": user, "subscription": sub})
	})

	mux.HandleFunc("/api/support", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		id := strings.TrimSpace(cfg.CrispWebsiteID)
		if id == "" {
			writeJSON(w, http.StatusOK, map[string]bool{"available": false})
			return
		}
		email := ""
		if user, _, err := client.Me(token); err == nil && user != nil {
			email = strings.TrimSpace(user.Email)
		}
		supportURL := "https://go.crisp.chat/chat/embed/?website_id=" + url.QueryEscape(id)
		if email != "" {
			supportURL += "&email=" + url.QueryEscape(email)
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"available":  true,
			"website_id": id,
			"url":        supportURL,
		})
	})

	mux.HandleFunc("/api/subscription", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		_, sub, err := client.Me(token)
		if err != nil {
			log.Printf("订阅: 拉取账号信息失败: %v", err)
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		if sub == nil || sub.SubscribeURL == "" {
			log.Printf("订阅: 账号未返回订阅链接（套餐可能未生效或已过期）")
			writeErr(w, http.StatusNotFound, "暂无订阅链接：当前账号可能未购买套餐或套餐已失效")
			return
		}
		res, err := xboard.FetchSubscription(cfg.PanelURL, cfg.SubscriptionUA, sub.SubscribeURL, cfg.DecryptKey, cfg.FallbackKeys)
		if err != nil {
			log.Printf("订阅: 拉取订阅内容失败: %v", err)
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		// 落盘错误必须透出：解析/写盘失败时保留旧配置，并把真实原因返回前端，避免“看起来成功、实际仍跑旧配置”。
		if err := store.SaveContent(res.Content); err != nil {
			log.Printf("订阅: 配置落盘失败（旧配置保留）: %v", err)
			writeErr(w, http.StatusBadGateway, "订阅配置解析或保存失败: "+err.Error())
			return
		}
		// 订阅配置落盘后：控制器在线则热重载内核；进程在跑但控制器未就绪则重启重载。
		warning := ""
		if coreCtl.Alive() {
			if err := coreCtl.Reload(store.ConfigFile()); err != nil {
				log.Printf("订阅重载内核失败: %v", err)
				warning = "配置已更新，但内核热重载未成功，请手动重启代理"
			}
		} else if coreMgr.Running() && coreMgr.CanRestart() {
			log.Printf("订阅落盘后控制器未就绪，重启内核以加载最新配置")
			if err := coreMgr.Restart(); err != nil {
				log.Printf("内核重启失败: %v", err)
				warning = "配置已更新，但内核重启未成功，请手动重启代理"
			}
		}
		if warning != "" {
			res.Warning = warning
		}
		writeJSON(w, http.StatusOK, res)
	})

	// ---- 内核控制口（代理本地 9090）----
	mux.HandleFunc("/api/core/status", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{
			"process_running":  coreMgr.Running(),
			"controller_alive": coreCtl.Alive(),
			"config_exists":    coreMgr.ConfigExists(),
			"binary_exists":    coreMgr.BinaryExists(),
			"last_error":       coreMgr.LastError(),
			"log_file":         coreMgr.LogPath(),
		})
	})

	mux.HandleFunc("/api/core/version", func(w http.ResponseWriter, r *http.Request) {
		v, err := coreCtl.Version()
		if err != nil {
			writeErr(w, http.StatusServiceUnavailable, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, v)
	})

	mux.HandleFunc("/api/core/proxies", func(w http.ResponseWriter, r *http.Request) {
		proxies, nodes, err := coreCtl.Proxies()
		if err != nil {
			writeErr(w, http.StatusServiceUnavailable, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"proxies": proxies, "nodes": nodes})
	})

	mux.HandleFunc("/api/core/proxies/delay", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Name string `json:"name"`
		}
		if !readJSON(r, &req) || req.Name == "" {
			writeErr(w, http.StatusBadRequest, "缺少节点名")
			return
		}
		delay, err := coreCtl.Delay(req.Name)
		if err != nil {
			writeErr(w, http.StatusGatewayTimeout, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"delay": delay})
	})

	mux.HandleFunc("/api/core/proxies/switch", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Group string `json:"group"`
			Name  string `json:"name"`
		}
		if !readJSON(r, &req) || req.Group == "" || req.Name == "" {
			writeErr(w, http.StatusBadRequest, "缺少分组或节点名")
			return
		}
		if err := coreCtl.Switch(req.Group, req.Name); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/core/reload", func(w http.ResponseWriter, r *http.Request) {
		if !coreCtl.Alive() {
			writeErr(w, http.StatusServiceUnavailable, "内核未连接")
			return
		}
		if err := coreCtl.Reload(store.ConfigFile()); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/core/start", func(w http.ResponseWriter, r *http.Request) {
		if err := coreMgr.Start(); err != nil {
			writeErr(w, http.StatusServiceUnavailable, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/core/stop", func(w http.ResponseWriter, r *http.Request) {
		if err := coreMgr.Stop(); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/core/restart", func(w http.ResponseWriter, r *http.Request) {
		if !coreMgr.CanRestart() {
			writeErr(w, http.StatusTooManyRequests, "重启过于频繁，请稍后再试")
			return
		}
		if err := coreMgr.Restart(); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/core/config", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"content": store.ConfigContent(), "file": store.ConfigFile()})
	})

	// ---- 业务数据（流量明细 / 公告 / 工单 / 知识库）----
	mux.HandleFunc("/api/traffic", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.TrafficLog(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/notices", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.Notices(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/knowledge", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		grouped, err := client.Knowledge(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"grouped": grouped})
	})

	// ---- 工单：新建 / 详情 / 回复 ----
	mux.HandleFunc("/api/tickets", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		if r.Method == http.MethodPost {
			var req struct {
				Subject string `json:"subject"`
				Message string `json:"message"`
				Level   int    `json:"level"`
			}
			if !readJSON(r, &req) || strings.TrimSpace(req.Subject) == "" || strings.TrimSpace(req.Message) == "" {
				writeErr(w, http.StatusBadRequest, "标题和内容不能为空")
				return
			}
			if err := client.CreateTicket(token, req.Subject, req.Message, req.Level); err != nil {
				writeErr(w, http.StatusBadGateway, err.Error())
				return
			}
			writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
			return
		}
		list, err := client.Tickets(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/tickets/detail", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		id, err := strconv.Atoi(r.URL.Query().Get("id"))
		if err != nil || id <= 0 {
			writeErr(w, http.StatusBadRequest, "缺少有效的工单 id")
			return
		}
		detail, err := client.TicketDetail(token, id)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"detail": detail})
	})

	mux.HandleFunc("/api/tickets/reply", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			ID      int    `json:"id"`
			Message string `json:"message"`
		}
		if !readJSON(r, &req) || req.ID <= 0 || strings.TrimSpace(req.Message) == "" {
			writeErr(w, http.StatusBadRequest, "缺少工单 id 或回复内容")
			return
		}
		if err := client.ReplyTicket(token, req.ID, req.Message); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/tickets/close", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			ID int `json:"id"`
		}
		if !readJSON(r, &req) || req.ID <= 0 {
			writeErr(w, http.StatusBadRequest, "缺少工单 id")
			return
		}
		if err := client.CloseTicket(token, req.ID); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	// ---- 订单 ----
	mux.HandleFunc("/api/orders", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.Orders(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/orders/cancel", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			TradeNo string `json:"trade_no"`
		}
		if !readJSON(r, &req) || strings.TrimSpace(req.TradeNo) == "" {
			writeErr(w, http.StatusBadRequest, "缺少订单号")
			return
		}
		if err := client.CancelOrder(token, req.TradeNo); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/orders/methods", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.PaymentMethods(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/plans", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.Plans(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/orders/save", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			PlanID     int    `json:"plan_id"`
			Period     string `json:"period"`
			CouponCode string `json:"coupon_code"`
		}
		if !readJSON(r, &req) || req.PlanID <= 0 || strings.TrimSpace(req.Period) == "" {
			writeErr(w, http.StatusBadRequest, "缺少套餐或周期")
			return
		}
		tradeNo, err := client.CreateOrder(token, req.PlanID, req.Period, req.CouponCode)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"trade_no": tradeNo})
	})

	mux.HandleFunc("/api/coupon/check", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			Code   string `json:"code"`
			PlanID int    `json:"plan_id"`
		}
		if !readJSON(r, &req) || strings.TrimSpace(req.Code) == "" || req.PlanID <= 0 {
			writeErr(w, http.StatusBadRequest, "缺少券码或套餐")
			return
		}
		coupon, err := client.CheckCoupon(token, req.Code, req.PlanID)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"coupon": coupon})
	})

	mux.HandleFunc("/api/orders/checkout", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			TradeNo string `json:"trade_no"`
			Method  string `json:"method"`
		}
		if !readJSON(r, &req) || strings.TrimSpace(req.TradeNo) == "" || strings.TrimSpace(req.Method) == "" {
			writeErr(w, http.StatusBadRequest, "缺少订单号或支付方式")
			return
		}
		res, err := client.Checkout(token, req.TradeNo, req.Method)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"result": res})
	})

	// ---- 邀请返利 ----
	mux.HandleFunc("/api/invite", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		if r.Method == http.MethodPost {
			if err := client.GenerateInviteCode(token); err != nil {
				writeErr(w, http.StatusBadGateway, err.Error())
				return
			}
		}
		info, err := client.InviteInfo(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"info": info})
	})

	mux.HandleFunc("/api/invite/details", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.CommissionDetails(token, 1, 50)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"list": list})
	})

	mux.HandleFunc("/api/invite/withdraw", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			Amount  float64 `json:"amount"`
			Method  string  `json:"method"`
			Account string  `json:"account"`
		}
		if !readJSON(r, &req) || req.Amount <= 0 || strings.TrimSpace(req.Method) == "" || strings.TrimSpace(req.Account) == "" {
			writeErr(w, http.StatusBadRequest, "请填写提现金额、方式与收款账号")
			return
		}
		if err := client.WithdrawCommission(token, req.Amount, req.Method, strings.TrimSpace(req.Account)); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	mux.HandleFunc("/api/invite/transfer", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		var req struct {
			Amount float64 `json:"amount"`
		}
		if !readJSON(r, &req) || req.Amount <= 0 {
			writeErr(w, http.StatusBadRequest, "请填写划转金额")
			return
		}
		if err := client.TransferCommission(token, req.Amount); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	// ---- 健康自检 ----
	mux.HandleFunc("/api/health", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, healthChecks(cfg, client, coreMgr, coreCtl))
	})

	// ---- 面板配置读取 / 更新 ----
	mux.HandleFunc("/api/config", func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			writeJSON(w, http.StatusOK, cfg.SettingsView())
			return
		}
		var in map[string]any
		if !readJSON(r, &in) {
			writeErr(w, http.StatusBadRequest, "参数无效")
			return
		}
		prevBBR := cfg.EnableBBR
		cfg.ApplySettings(in)
		if err := cfg.Save(*cfgPath); err != nil {
			log.Printf("配置写回失败: %v", err)
			writeErr(w, http.StatusInternalServerError, "配置保存失败")
			return
		}
		// BBR 开关变化时实时应用到内核拥塞控制；失败仅记日志，不影响其它设置保存。
		if cfg.EnableBBR != prevBBR {
			if err := sysctl.ApplyBBR(cfg.EnableBBR); err != nil {
				log.Printf("BBR 切换失败: %v", err)
			}
		}
		// 重新渲染内核配置并热重载，使 TUN / DNS / 模式等改动即时生效。
		if store.LastRaw() != "" {
			if err := store.SaveContent(store.LastRaw()); err != nil {
				log.Printf("重渲染内核配置失败: %v", err)
			} else if coreCtl.Alive() {
				if err := coreCtl.Reload(store.ConfigFile()); err != nil {
					log.Printf("内核重载失败: %v", err)
				}
			} else if coreMgr.Running() && coreMgr.CanRestart() {
				log.Printf("设置保存后控制器未就绪，重启内核以加载最新配置")
				if err := coreMgr.Restart(); err != nil {
					log.Printf("内核重启失败: %v", err)
				}
			}
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "settings": cfg.SettingsView()})
	})

	// ---- 实时速率（上下行，供首页速率卡） ----
	var trafficMu sync.Mutex
	var lastDown, lastUp int64
	var lastAt time.Time
	mux.HandleFunc("/api/core/traffic", func(w http.ResponseWriter, r *http.Request) {
		res := map[string]any{"running": coreMgr.Running(), "down_bps": 0, "up_bps": 0,
			"down_total": 0, "up_total": 0}
		snap, err := coreCtl.Connections()
		if err != nil {
			writeJSON(w, http.StatusOK, res)
			return
		}
		now := time.Now()
		trafficMu.Lock()
		if !lastAt.IsZero() {
			if dt := now.Sub(lastAt).Seconds(); dt > 0.2 {
				if d := snap.DownloadTotal - lastDown; d > 0 {
					res["down_bps"] = int64(float64(d) / dt)
				}
				ifu := snap.UploadTotal - lastUp
				if ifu > 0 {
					res["up_bps"] = int64(float64(ifu) / dt)
				}
			}
		}
		lastDown, lastUp, lastAt = snap.DownloadTotal, snap.UploadTotal, now
		trafficMu.Unlock()
		res["down_total"] = snap.DownloadTotal
		res["up_total"] = snap.UploadTotal
		writeJSON(w, http.StatusOK, res)
	})

	// ---- 面板版本与在线更新 ----
	mux.HandleFunc("/api/panel/version", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{
			"version": Version,
			"arch":    runtime.GOARCH,
			"os":      runtime.GOOS,
			"go":      runtime.Version(),
		})
	})

	mux.HandleFunc("/api/updates/check", func(w http.ResponseWriter, r *http.Request) {
		arch := panelAssetArch()
		out := map[string]any{
			"current":         Version,
			"arch":            arch,
			"apply_supported": os.Geteuid() == 0,
		}

		// 1) 最直接的一条：镜像固定别名指向哪个文件，文件名里就是版本号
		if latest, err := panelAliasBuild(cfg.PanelURL, arch); err == nil {
			out["latest"] = latest
			out["has_update"] = latest != Version
			out["source"] = "mirror"
			out["download_name"] = panelDownloadName()
			writeJSON(w, http.StatusOK, out)
			return
		} else {
			log.Printf("镜像别名取版本失败，改为读清单: %v", err)
		}

		// 2) 再问发布页清单
		m, panelErr := fetchPanelManifest(cfg.PanelURL, Version)
		if panelErr == nil {
			assetName, assetURL := panelAssetFromManifest(m, arch)
			latest := parseBuildFromAsset(assetName)
			if latest == "" {
				latest = latestBuildOf(m)
			}
			out["latest"] = latest
			out["has_update"] = latest != "" && latest != Version
			out["source"] = "panel"
			out["download_name"] = panelDownloadName()
			if assetURL != "" {
				out["download_url"] = assetURL
			}
			if m.Latest.PublishedAt != "" {
				out["published_at"] = m.Latest.PublishedAt
			}
			if m.Latest.Notes != "" {
				out["notes"] = m.Latest.Notes
			}
			if m.Latest.Size > 0 {
				out["size"] = m.Latest.Size
			}
			if m.DownloadURL != "" {
				out["download_url"] = m.DownloadURL
			}
			writeJSON(w, http.StatusOK, out)
			return
		}
		log.Printf("发布服务检查更新失败: %v", panelErr)
		writeErr(w, http.StatusBadGateway, "发布服务不可用："+panelErr.Error())
	})

	mux.HandleFunc("/api/updates/progress", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, updSnapshot())
	})

	mux.HandleFunc("/api/updates/apply", func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			writeErr(w, http.StatusMethodNotAllowed, "方法不支持")
			return
		}
		if os.Geteuid() != 0 {
			writeErr(w, http.StatusForbidden, "当前进程不是 root，无法自动替换，请下载后手动安装")
			return
		}
		base := strings.TrimRight(strings.TrimSpace(cfg.PanelURL), "/")

		// 版本信息同样先问自家发布服务，只认面板包自己的文件名
		latest := ""
		assetURL := ""
		if m, err := fetchPanelManifest(cfg.PanelURL, Version); err == nil {
			assetName, url := panelAssetFromManifest(m, panelAssetArch())
			assetURL = url
			latest = parseBuildFromAsset(assetName)
			if latest == "" {
				latest = latestBuildOf(m)
			}
		}
		if latest != "" && latest == Version {
			writeJSON(w, http.StatusOK, map[string]any{"ok": true, "version": Version, "unchanged": true})
			return
		}
		exe, err := os.Executable()
		if err != nil {
			writeErr(w, http.StatusInternalServerError, "无法定位自身程序: "+err.Error())
			return
		}
		if resolved, e := filepathEval(exe); e == nil {
			exe = resolved
		}
		tmp := exe + ".new"
		var errs []string
		downloaded := false
		updSet("download", 0, 0, "正在下载新版本…")
		// 1) 清单里的面板包直链
		if assetURL != "" {
			if err := downloadFileProgress(assetURL, tmp, func(d, t int64) {
				updSet("download", d, t, "正在下载新版本…")
			}); err == nil {
				downloaded = true
			} else {
				errs = append(errs, "清单直链 "+err.Error())
			}
		}
		// 2) 自家镜像的固定别名（永远指向最新版）
		if !downloaded && base != "" {
			if err := downloadFileProgress(base+"/app/download/"+url.PathEscape(panelDownloadName()), tmp, func(d, t int64) {
				updSet("download", d, t, "正在下载新版本…")
			}); err == nil {
				downloaded = true
			} else {
				errs = append(errs, "镜像 "+err.Error())
			}
		}
		if !downloaded {
			os.Remove(tmp)
			updSet("error", 0, 0, "下载失败: "+strings.Join(errs, "；"))
			writeErr(w, http.StatusBadGateway, "下载更新失败: "+strings.Join(errs, "；"))
			return
		}
		updSet("install", 0, 0, "下载完成，正在替换并重启面板…")
		if err := os.Chmod(tmp, 0o755); err != nil {
			os.Remove(tmp)
			writeErr(w, http.StatusInternalServerError, "设置权限失败: "+err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "restarting": true, "version": latest})
		go func() {
			time.Sleep(600 * time.Millisecond)
			script := fmt.Sprintf("sleep 1; mv -f '%s' '%s' && chmod 0755 '%s'; "+
				"(systemctl restart xbone-panel 2>/dev/null || /etc/init.d/xbone-panel restart 2>/dev/null || rc-service xbone-panel restart 2>/dev/null || true)",
				tmp, exe, exe)
			cmd := exec.Command("/bin/sh", "-c", script)
			cmd.Stdout, cmd.Stderr = nil, nil
			if err := cmd.Start(); err != nil {
				log.Printf("更新重启失败: %v", err)
			}
		}()
	})

	// ---- 静态前端 ----
	staticFS, _ := fs.Sub(webFS, "web")
	mux.Handle("/", http.FileServer(http.FS(staticFS)))

	// 默认不自动拉起内核：面板启动后处于关闭状态，由用户在网页点「启动代理」拉起。
	if !coreMgr.ConfigReady() {
		log.Printf("内核配置尚未就绪，待订阅落盘后可手动启动")
	}
	// 定时刷新订阅并热重载内核
	go subscriptionRefreshLoop(*cfg, client, store, coreCtl, coreMgr)
	// 内核进程保活：仅在用户启动过后，异常退出才自动拉起。
	go coreKeepAliveLoop(coreMgr, coreCtl)

	handler := authMiddleware(cfg, sessions, mux)
	log.Printf("XBONE 路由器面板已启动: http://%s", cfg.Listen)
	if err := http.ListenAndServe(cfg.Listen, handler); err != nil {
		log.Fatalf("服务启动失败: %v", err)
	}
}

// authMiddleware 在启用面板口令时，保护除面板登录与静态资源外的所有 /api 路由。
func authMiddleware(cfg *config.Config, sessions *auth.Manager, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !cfg.AuthEnabled() {
			next.ServeHTTP(w, r)
			return
		}
		if !strings.HasPrefix(r.URL.Path, "/api/") || strings.HasPrefix(r.URL.Path, "/api/panel/") {
			next.ServeHTTP(w, r)
			return
		}
		if sessions.Valid(r.Header.Get("X-Panel-Token")) {
			next.ServeHTTP(w, r)
			return
		}
		writeErr(w, http.StatusUnauthorized, "面板未授权")
	})
}

// subscriptionRefreshLoop 周期性拉取最新订阅、落盘并通知内核重载。
func subscriptionRefreshLoop(cfg config.Config, client *xboard.Client, store *core.Store, coreCtl *mihomo.Controller, mgr *core.Manager) {
	interval := time.Duration(cfg.RefreshMinutes) * time.Minute
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for range ticker.C {
		if store.Token() == "" {
			continue
		}
		if _, err := store.Refresh(client); err != nil {
			log.Printf("定时刷新订阅失败: %v", err)
			continue
		}
		if coreCtl.Alive() {
			if err := coreCtl.Reload(store.ConfigFile()); err != nil {
				log.Printf("内核重载失败: %v", err)
			}
		} else if mgr.Running() && mgr.CanRestart() {
			log.Printf("定时刷新后控制器未就绪，重启内核以加载最新配置")
			if err := mgr.Restart(); err != nil {
				log.Printf("内核重启失败: %v", err)
			}
		}
	}
}

// coreKeepAliveLoop 周期性检查内核：未运行则拉起；进程在跑但控制器未就绪
// （内核加载了旧/空配置、未打开 9090 控制口）则在冷却期过后重启重载。
func coreKeepAliveLoop(mgr *core.Manager, ctl *mihomo.Controller) {
	ticker := time.NewTicker(10 * time.Second)
	defer ticker.Stop()
	for range ticker.C {
		// 用户尚未启动或已主动关闭：不自动拉起，保持关闭状态。
		if !mgr.Wanted() {
			continue
		}
		if !mgr.Running() {
			if err := mgr.Start(); err != nil {
				log.Printf("内核保活启动失败: %v", err)
			}
			continue
		}
		// 进程存活但控制口探不通：内核吃了残缺/旧配置，重启以最新 config.yaml 重载。
		if !ctl.Alive() && mgr.CanRestart() {
			log.Printf("内核进程存活但控制器未就绪，重启内核以重载最新配置")
			if err := mgr.Restart(); err != nil {
				log.Printf("内核重启失败: %v", err)
			}
		}
	}
}

func readJSON(r *http.Request, out any) bool {
	defer r.Body.Close()
	dec := json.NewDecoder(r.Body)
	if err := dec.Decode(out); err != nil {
		return false
	}
	return true
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]string{"error": msg})
}

type healthItem struct {
	Name   string `json:"name"`
	Status string `json:"status"` // ok / warn / error
	Msg    string `json:"msg"`
}

// healthChecks 聚合后端连通、DNS、内核进程、控制器、配置落盘五项检查并给出评分。
func healthChecks(cfg *config.Config, client *xboard.Client, coreMgr *core.Manager, coreCtl *mihomo.Controller) map[string]any {
	items := []healthItem{}
	score := 0
	const perItem = 20

	if err := client.Ping(); err != nil {
		items = append(items, healthItem{"后端连通", "error", err.Error()})
	} else {
		items = append(items, healthItem{"后端连通", "ok", "可达"})
		score += perItem
	}

	host := ""
	if u, err := url.Parse(cfg.PanelURL); err == nil {
		host = u.Hostname()
	}
	switch {
	case host == "":
		items = append(items, healthItem{"DNS 解析", "warn", "未配置后端地址"})
	default:
		if _, err := net.LookupHost(host); err != nil {
			items = append(items, healthItem{"DNS 解析", "error", err.Error()})
		} else {
			items = append(items, healthItem{"DNS 解析", "ok", host})
			score += perItem
		}
	}

	if coreMgr.Running() {
		items = append(items, healthItem{"内核进程", "ok", "运行中"})
		score += perItem
	} else {
		msg := coreMgr.LastError()
		if msg == "" {
			msg = "未运行"
		}
		items = append(items, healthItem{"内核进程", "warn", msg})
	}

	if coreCtl.Alive() {
		items = append(items, healthItem{"内核控制器", "ok", "已连接"})
		score += perItem
	} else {
		items = append(items, healthItem{"内核控制器", "warn", "未连接 9090 控制口"})
	}

	if coreMgr.ConfigExists() {
		items = append(items, healthItem{"订阅配置", "ok", "已落盘"})
		score += perItem
	} else {
		items = append(items, healthItem{"订阅配置", "warn", "尚未落盘，登录拉取订阅后生成"})
	}

	return map[string]any{"score": score, "checks": items}
}

// ghAsset GitHub Release 资产。
type ghAsset struct {
	Name      string    `json:"name"`
	URL       string    `json:"browser_download_url"`
	Size      int64     `json:"size"`
	UpdatedAt time.Time `json:"updated_at"`
}

// ghRelease GitHub Release 概要。
type ghRelease struct {
	Tag         string    `json:"tag_name"`
	Body        string    `json:"body"`
	PublishedAt time.Time `json:"published_at"`
	Assets      []ghAsset `json:"assets"`
}

func fetchLatestRelease() (*ghRelease, error) {
	endpoint := fmt.Sprintf("https://api.github.com/repos/%s/%s/releases/tags/latest", releaseOwner, releaseRepo)
	req, err := http.NewRequest(http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Accept", "application/vnd.github+json")
	req.Header.Set("User-Agent", "xbone-router-panel")
	client := &http.Client{Timeout: 15 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("无法访问 GitHub：%w", err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("GitHub 返回 %d", resp.StatusCode)
	}
	var rel ghRelease
	if err := json.Unmarshal(raw, &rel); err != nil {
		return nil, fmt.Errorf("解析版本信息失败: %w", err)
	}
	return &rel, nil
}

// panelAssetArch 把 Go 架构映射为发布资产后缀。
func panelAssetArch() string {
	switch runtime.GOARCH {
	case "arm":
		return "armv7"
	default:
		return runtime.GOARCH
	}
}

// pickLatestAsset 在同架构资产中取最后上传的那一个。
// GitHub 的 assets 数组按名称排序（新包可能排在旧包前面），不能直接取首个匹配项。
func pickLatestAsset(rel *ghRelease, arch string) *ghAsset {
	var best *ghAsset
	for i := range rel.Assets {
		a := &rel.Assets[i]
		if !strings.HasSuffix(a.Name, "-linux-"+arch) {
			continue
		}
		if best == nil || a.UpdatedAt.After(best.UpdatedAt) {
			best = a
		}
	}
	return best
}

// parseBuildFromAsset 从 xbone-panel-<hash>-linux-<arch> 中取出 hash。
func parseBuildFromAsset(name string) string {
	trimmed := strings.TrimPrefix(name, "xbone-panel-")
	idx := strings.Index(trimmed, "-linux-")
	if idx <= 0 {
		return ""
	}
	return trimmed[:idx]
}


// ---- 更新检查：优先问我们自己的发布服务，GitHub 只当兜底 ----

// panelManifestEntry 发布服务清单里的一个版本。
// downloadMap 兼容服务端两种写法：有包时是对象，没有该平台的包时会返回空数组 []。
// 直接声明成 map[string]string 会报 cannot unmarshal array into Go struct。
type downloadMap map[string]string

func (d *downloadMap) UnmarshalJSON(raw []byte) error {
	*d = downloadMap{}
	if len(raw) == 0 || string(raw) == "null" {
		return nil
	}
	var asMap map[string]string
	if err := json.Unmarshal(raw, &asMap); err == nil {
		*d = asMap
		return nil
	}
	var asList []json.RawMessage
	if err := json.Unmarshal(raw, &asList); err == nil {
		return nil // 空数组：这个平台暂时没有包
	}
	return fmt.Errorf("downloads 字段格式异常")
}

type panelManifestEntry struct {
	Version     string      `json:"version"`
	Build       string      `json:"build"`
	PublishedAt string      `json:"published_at"`
	Notes       string      `json:"notes"`
	Size        int64       `json:"size"`
	Downloads   downloadMap `json:"downloads"`
}

type panelManifest struct {
	Latest      *panelManifestEntry `json:"latest"`
	DownloadURL string              `json:"download_url"`
}

type manifestEnvelope struct {
	Code int            `json:"code"`
	Data *panelManifest `json:"data"`
}



// panelAliasBuild 直接问镜像「固定别名现在指向哪个文件」，
// 从下载响应里的文件名取版本号。不依赖清单里有没有面板条目。
func panelAliasBuild(base, arch string) (string, error) {
	base = strings.TrimRight(strings.TrimSpace(base), "/")
	if base == "" {
		return "", fmt.Errorf("未配置发布服务地址")
	}
	target := base + "/app/download/" + url.PathEscape(panelDownloadName())
	var lastErr error
	for _, method := range []string{http.MethodHead, http.MethodGet} {
		req, err := http.NewRequest(method, target, nil)
		if err != nil {
			return "", err
		}
		req.Header.Set("User-Agent", "xbone-router-panel")
		if method == http.MethodGet {
			req.Header.Set("Range", "bytes=0-0")
		}
		client := &http.Client{Timeout: 20 * time.Second}
		resp, err := client.Do(req)
		if err != nil {
			lastErr = err
			continue
		}
		name := ""
		if cd := resp.Header.Get("Content-Disposition"); cd != "" {
			if i := strings.LastIndex(cd, "filename="); i >= 0 {
				name = strings.Trim(cd[i+len("filename="):], " \";'")
			}
		}
		if name == "" && resp.Request != nil && resp.Request.URL != nil {
			name = path.Base(resp.Request.URL.Path)
		}
		resp.Body.Close()
		if b := parseBuildFromAsset(name); b != "" {
			return b, nil
		}
		lastErr = fmt.Errorf("下载响应里没有版本号（HTTP %d）", resp.StatusCode)
	}
	if lastErr == nil {
		lastErr = fmt.Errorf("无法判定镜像版本")
	}
	return "", lastErr
}

// panelAssetFromManifest 从清单里取面板包自己的直链。
// 清单顶层的 build 是客户端那批包的版本号，面板不能拿它当自己的版本，
// 必须看面板包的下载文件名（xbone-panel-<hash>-linux-<arch>）。
func panelAssetFromManifest(m *panelManifest, arch string) (name, dlURL string) {
	if m == nil || m.Latest == nil {
		return "", ""
	}
	key := "panel-linux-" + arch
	if u, ok := m.Latest.Downloads[key]; ok && u != "" {
		return path.Base(u), u
	}
	for k, v := range m.Latest.Downloads {
		if strings.HasPrefix(strings.ToLower(k), key) && v != "" {
			return path.Base(v), v
		}
	}
	return "", ""
}

// fetchPanelManifest 向自家发布服务要 linux/<arch> 这一份清单。
func fetchPanelManifest(panelURL, current string) (*panelManifest, error) {
	base := strings.TrimRight(strings.TrimSpace(panelURL), "/")
	if base == "" {
		return nil, fmt.Errorf("未配置发布服务地址")
	}
	q := url.Values{}
	// 用 panel 这个伪平台来要面板包：服务端只回 panel-linux-<arch> 这几个文件，
	// 不会把桌面客户端的 linux 包混进来
	q.Set("os", "panel")
	q.Set("arch", "linux-"+panelAssetArch())
	if current != "" {
		q.Set("build", current)
	}
	req, err := http.NewRequest(http.MethodGet, base+"/app/manifest?"+q.Encode(), nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "xbone-router-panel")
	client := &http.Client{Timeout: 15 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("发布服务不可达：%w", err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("发布服务返回 %d", resp.StatusCode)
	}
	var env manifestEnvelope
	if err := json.Unmarshal(raw, &env); err != nil {
		return nil, fmt.Errorf("解析清单失败: %w", err)
	}
	if env.Data == nil || env.Data.Latest == nil {
		return nil, fmt.Errorf("发布服务没有 linux-%s 的包记录", panelAssetArch())
	}
	return env.Data, nil
}

// latestBuildOf 取清单里的版本号（优先 build，其次 version）。
func latestBuildOf(m *panelManifest) string {
	if m == nil || m.Latest == nil {
		return ""
	}
	if v := strings.TrimSpace(m.Latest.Build); v != "" {
		return v
	}
	return strings.TrimSpace(m.Latest.Version)
}

// panelDownloadName 面板包在镜像上的固定别名，永远指向最新一版。
func panelDownloadName() string {
	return "xbone-panel-linux-" + panelAssetArch()
}

// downloadWithMirror 优先从自家面板域名取包（国内直连 GitHub 常常失败），
// 镜像没有时再回退 GitHub 原始地址。
func downloadWithMirror(panelURL, name, ghURL, dst string) error {
	var errs []string
	if base := strings.TrimRight(panelURL, "/"); base != "" {
		mirror := base + "/app/download/" + url.PathEscape(name)
		if err := downloadFile(mirror, dst); err == nil {
			return nil
		} else {
			errs = append(errs, "镜像 "+err.Error())
		}
	}
	if err := downloadFile(ghURL, dst); err != nil {
		errs = append(errs, "GitHub "+err.Error())
		return fmt.Errorf("%s", strings.Join(errs, "；"))
	}
	return nil
}

// 面板自更新的进度：前端在「检查更新」页轮询这个状态，
// 这样下载几百 MB / 卡住不动的时候，用户看得见到底走到哪了。
var updProgress = struct {
	mu    sync.Mutex
	phase string
	done  int64
	total int64
	msg   string
	at    time.Time
}{}

func updSet(phase string, done, total int64, msg string) {
	updProgress.mu.Lock()
	updProgress.phase, updProgress.done, updProgress.total, updProgress.msg = phase, done, total, msg
	updProgress.at = time.Now()
	updProgress.mu.Unlock()
}

func updSnapshot() map[string]any {
	updProgress.mu.Lock()
	defer updProgress.mu.Unlock()
	out := map[string]any{
		"phase": updProgress.phase,
		"done":  updProgress.done,
		"total": updProgress.total,
		"msg":   updProgress.msg,
	}
	if updProgress.total > 0 {
		pct := int(updProgress.done * 100 / updProgress.total)
		if pct > 100 {
			pct = 100
		}
		out["percent"] = pct
	} else {
		out["percent"] = 0
	}
	if !updProgress.at.IsZero() {
		out["idle_seconds"] = int(time.Since(updProgress.at).Seconds())
	}
	return out
}

// downloadFileProgress 和 downloadFile 一样，只是每读到一块就回报进度。
func downloadFileProgress(rawURL, dst string, report func(done, total int64)) error {
	req, err := http.NewRequest(http.MethodGet, rawURL, nil)
	if err != nil {
		return err
	}
	req.Header.Set("User-Agent", "xbone-router-panel")
	client := &http.Client{Timeout: 10 * time.Minute}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("HTTP %d", resp.StatusCode)
	}
	out, err := os.Create(dst)
	if err != nil {
		return err
	}
	defer out.Close()
	total := resp.ContentLength
	buf := make([]byte, 64*1024)
	var done int64
	for {
		n, rerr := resp.Body.Read(buf)
		if n > 0 {
			if _, werr := out.Write(buf[:n]); werr != nil {
				return werr
			}
			done += int64(n)
			if report != nil {
				report(done, total)
			}
		}
		if rerr == io.EOF {
			break
		}
		if rerr != nil {
			return rerr
		}
	}
	return out.Sync()
}

func downloadFile(rawURL, dst string) error {
	req, err := http.NewRequest(http.MethodGet, rawURL, nil)
	if err != nil {
		return err
	}
	req.Header.Set("User-Agent", "xbone-router-panel")
	client := &http.Client{Timeout: 5 * time.Minute}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("HTTP %d", resp.StatusCode)
	}
	out, err := os.Create(dst)
	if err != nil {
		return err
	}
	defer out.Close()
	if _, err := io.Copy(out, resp.Body); err != nil {
		return err
	}
	return out.Sync()
}

func filepathEval(p string) (string, error) {
	return filepath.EvalSymlinks(p)
}
