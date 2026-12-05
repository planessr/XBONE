# XBONE 路由器面板（Web 后台骨架）

面向软路由的独立网页控制面板，技术栈 Go + 原生 HTML/JS，不依赖 LuCI 框架，OpenWrt / iStoreOS / 普通 Linux 软路由均可运行。

> 本目录是与主客户端（Flutter App）并行的独立组件：主客户端负责手机/桌面图形界面，本组件负责路由器后台网页界面。两者通过同一套 XBoard 后端接口和同一 mihomo 内核对接。

## 功能现状（骨架阶段）

- 账号登录（邮箱 + 密码），token 存浏览器本地。
- 账号信息展示：邮箱、套餐、到期时间、已用/总流量。
- 订阅拉取：复刻客户端同款 XOR + 双层 Base64 解密，解不开按明文兜底；展示订阅链接与配置预览。
- 内核对接：读取 mihomo 版本、分组与节点、节点延迟测试、分组内切换节点（代理本地 `127.0.0.1:9090` 控制口）。

## 目录结构

```
router-panel/
├── main.go                     # HTTP 服务、路由、静态资源
├── config.example.json          # 配置样例
├── internal/
│   ├── config/                 # 配置加载（缺省走默认值）
│   ├── xboard/                 # 后端 API 客户端 + 订阅拉取/解密
│   ├── mihomo/                 # 内核 9090 控制口对接
│   └── web/
└── web/                        # 前端单页（index.html / app.js / style.css）
```

## 本地编译运行

```bash
cd router-panel
go build -o xbone-panel .
./xbone-panel -config config.example.json
# 浏览器访问 http://路由器IP:8088
```

## 配置项（config.json）

| 字段 | 说明 | 默认值 |
|------|------|--------|
| `listen` | 监听地址端口 | `:8088` |
| `panel_url` | 后端面板/API 直连地址 | `https://gly.xbone.fyi` |
| `decrypt_key` | 订阅解密密钥，需与服务端插件一致 | 内置 |
| `fallback_keys` | 兜底解密密钥列表 | 内置 |
| `subscription_ua` | 订阅请求 UA，服务端按 UA 返回格式 | `FlClash` |
| `mihomo_controller` | 内核控制口地址 | `127.0.0.1:9090` |
| `mihomo_secret` | 内核控制口密钥（无则留空） | 空 |

## 多架构交叉编译

```bash
# x86_64
GOOS=linux GOARCH=amd64 go build -o xbone-panel-linux-amd64 .
# ARM64（树莓派4/5、大多数 ARM 软路由）
GOOS=linux GOARCH=arm64 go build -o xbone-panel-linux-arm64 .
# ARMv7
GOOS=linux GOARCH=arm GOARM=7 go build -o xbone-panel-linux-armv7 .
```

## 待办（真机阶段）

- [ ] 内核守护：开机拉起 mihomo、注入订阅配置、TUN/网关模式、崩溃重启（init 脚本 / procd）。
- [ ] 订阅定时更新：定时拉取订阅并写回内核配置，热重载。
- [ ] 更多页面：流量明细、工单、公告、帮助中心。
- [ ] OpenWrt ipk 打包与多架构产物发布。
- [ ] 访问鉴权：后台本身加登录口令，避免局域网裸奔。

## 已知边界

- 骨架只对接“已经在跑的内核 9090 控制口”，尚未包含内核拉起与守护逻辑。
- 后端连通性、订阅解密需在能访问 `panel_url` 的网络环境下验证；纯离线环境无法登录/拉订阅。
- 现有 Flutter 界面代码不复用到本组件，页面布局参照主客户端重做。
