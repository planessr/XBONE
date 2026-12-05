package main

import (
	"embed"
	"encoding/json"
	"flag"
	"io/fs"
	"log"
	"net/http"
	"strings"
	"time"

	"github.com/planessr/xbone-router-panel/internal/auth"
	"github.com/planessr/xbone-router-panel/internal/config"
	"github.com/planessr/xbone-router-panel/internal/core"
	"github.com/planessr/xbone-router-panel/internal/mihomo"
	"github.com/planessr/xbone-router-panel/internal/xboard"
)

//go:embed web
var webFS embed.FS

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
	store := core.NewStore(*cfg)
	coreMgr := core.NewManager(*cfg)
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

	mux.HandleFunc("/api/subscription", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		_, sub, err := client.Me(token)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		if sub == nil || sub.SubscribeURL == "" {
			writeErr(w, http.StatusNotFound, "暂无订阅链接")
			return
		}
		res, err := xboard.FetchSubscription(cfg.PanelURL, cfg.SubscriptionUA, sub.SubscribeURL, cfg.DecryptKey, cfg.FallbackKeys)
		if err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		_ = store.SaveContent(res.Content)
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
		proxies, err := coreCtl.Proxies()
		if err != nil {
			writeErr(w, http.StatusServiceUnavailable, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"proxies": proxies})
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

	mux.HandleFunc("/api/core/config", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"content": store.LastContent(), "file": store.ConfigFile()})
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

	mux.HandleFunc("/api/tickets", func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-Token")
		if token == "" {
			writeErr(w, http.StatusUnauthorized, "未登录")
			return
		}
		list, err := client.Tickets(token)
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

	// ---- 静态前端 ----
	staticFS, _ := fs.Sub(webFS, "web")
	mux.Handle("/", http.FileServer(http.FS(staticFS)))

	// 定时刷新订阅并热重载内核
	go subscriptionRefreshLoop(*cfg, client, store, coreCtl)
	// 内核进程保活：异常退出后自动拉起
	go coreKeepAliveLoop(coreMgr)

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
func subscriptionRefreshLoop(cfg config.Config, client *xboard.Client, store *core.Store, coreCtl *mihomo.Controller) {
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
		}
	}
}

// coreKeepAliveLoop 周期性检查内核进程，未运行则自动拉起。
func coreKeepAliveLoop(mgr *core.Manager) {
	ticker := time.NewTicker(10 * time.Second)
	defer ticker.Stop()
	for range ticker.C {
		if !mgr.Running() {
			if err := mgr.Start(); err != nil {
				log.Printf("内核保活启动失败: %v", err)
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
