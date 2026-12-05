package main

import (
	"embed"
	"encoding/json"
	"flag"
	"io/fs"
	"log"
	"net/http"
	"strings"

	"github.com/planessr/xbone-router-panel/internal/config"
	"github.com/planessr/xbone-router-panel/internal/mihomo"
	"github.com/planessr/xbone-router-panel/internal/xboard"
)

//go:embed web
var webFS embed.FS

func main() {
	cfgPath := flag.String("config", "config.json", "配置文件路径（JSON）")
	flag.Parse()

	cfg, err := config.Load(*cfgPath)
	if err != nil {
		log.Fatalf("读取配置失败: %v", err)
	}

	client := xboard.NewClient(cfg.PanelURL, cfg.SubscriptionUA)
	core := mihomo.NewController(cfg.MihomoController, cfg.MihomoSecret)

	mux := http.NewServeMux()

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
		writeJSON(w, http.StatusOK, res)
	})

	// ---- 内核控制口（代理本地 9090）----
	mux.HandleFunc("/api/core/version", func(w http.ResponseWriter, r *http.Request) {
		v, err := core.Version()
		if err != nil {
			writeErr(w, http.StatusServiceUnavailable, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, v)
	})

	mux.HandleFunc("/api/core/proxies", func(w http.ResponseWriter, r *http.Request) {
		proxies, err := core.Proxies()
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
		delay, err := core.Delay(req.Name)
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
		if err := core.Switch(req.Group, req.Name); err != nil {
			writeErr(w, http.StatusBadGateway, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
	})

	// ---- 静态前端 ----
	staticFS, _ := fs.Sub(webFS, "web")
	mux.Handle("/", http.FileServer(http.FS(staticFS)))

	log.Printf("XBONE 路由器面板已启动: http://%s", cfg.Listen)
	if err := http.ListenAndServe(cfg.Listen, mux); err != nil {
		log.Fatalf("服务启动失败: %v", err)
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
