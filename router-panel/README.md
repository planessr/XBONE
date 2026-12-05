# XBONE 路由器面板（Web 后台）

面向软路由的独立网页控制面板，技术栈 Go（标准库）+ 原生 HTML/JS，不依赖 LuCI 框架，OpenWrt / iStoreOS / 普通 Linux 软路由均可运行。

> 本目录与主客户端（Flutter App）并行：主客户端负责手机/桌面图形界面，本组件负责路由器后台网页界面。两者通过同一套 XBoard 后端接口和同一 mihomo 内核对接。

## 功能现状

- **面板访问口令**：可选启用本地口令登录，签发会话令牌，中间件保护除登录外的接口。
- **账号对接**：邮箱 + 密码登录，Bearer token；展示邮箱、套餐、到期时间、已用/总流量。
- **订阅拉取与解密**：复刻客户端同款 XOR + 双层 Base64 解密，解不开按明文兜底；保留 `subscription-userinfo` 套餐信息头。
- **配置落盘**：解密后的 mihomo 配置写入内核配置文件；定时按周期刷新订阅并通知内核热重载。
- **内核对接**：读取 mihomo 版本、分组与节点、节点延迟测试、分组切换、手动重载内核（代理本地 `127.0.0.1:9090` 控制口）。
- **内核守护与诊断**：后台拉起并保活内核进程，输出同时落盘到 `core.log`；状态接口返回进程态、控制器连通态、配置/二进制是否存在及最近报错。
- **业务页面**：流量明细（合计、逐条记录与近段时间上传/下载柱状图）、公告、工单（发帖、查看对话、回复、关闭）、知识库（帮助中心），均对接 XBoard 后端。
- **订单与购买**：订单列表（状态、金额、时间）、取消待支付订单、继续支付（拉取支付方式、结账跳转/复制支付链接）；套餐购买（套餐与周期选择、优惠券校验、创建订单后接入同一结账流程）。
- **邀请返利**：邀请码与邀请链接、邀请/佣金/待处理/可用佣金统计、佣金明细、生成邀请码；佣金提现（方式 + 收款账号）与佣金划转至余额；展示钱包余额。
- **在线客服**：按外链方式接入 Crisp 客服，帮助中心「在线客服」按钮在新窗口打开官方聊天页（Website ID 可在配置 `crisp_website_id` 覆盖，留空则隐藏按钮）。
- **健康自检**：聚合检测后端连通、DNS 解析、内核进程、控制器连接、订阅配置落盘，给出 0–100 健康分与逐项状态。
- **配置页面化**：监听端口、混合端口、运行模式、日志级别、TUN、内置 DNS、DNS 上游、fake-ip、刷新周期、会话有效期等可在网页表单修改并落盘；口令单独走改密接口。
- **口令安全**：面板口令支持加盐哈希存储（PBKDF2-HMAC-SHA256），页面内可直接修改口令；过渡期兼容旧明文配置。
- **守护脚本模板**：提供 systemd 与 OpenWrt procd 两套开机自启/崩溃重启脚本；可打包成 OpenWrt `.ipk`。

## 目录结构

```
router-panel/
├── main.go                     # HTTP 服务、路由、鉴权中间件、定时刷新
├── config.example.json          # 配置样例
├── internal/
│   ├── config/                 # 配置加载（缺省走默认值）
│   ├── auth/                   # 面板会话签发与校验
│   ├── core/                   # 订阅配置落盘与刷新
│   ├── xboard/                 # 后端 API 客户端 + 订阅拉取/解密
│   └── mihomo/                 # 内核 9090 控制口对接
├── scripts/                    # systemd / OpenWrt 守护脚本模板
└── web/                        # 前端单页（index.html / app.js / style.css）
```

## 一键安装（软路由 / Linux）

在路由器上以 root 执行，自动识别架构、下载对应二进制、写配置并注册开机服务：

```bash
curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh
```

可选环境变量：

```bash
PORT=8088 PANEL_PASSWORD=你的口令 \
  sh -c "$(curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh)"
```

安装后访问 `http://路由器IP:8088`。配置文件位于 `/etc/xbone-panel/panel.json`。

### 手机添加到主屏幕（免签名、免上架）

面板已内置 PWA 清单与主屏图标。在手机浏览器打开面板地址后：

- **iPhone（Safari）**：分享 → 添加到主屏幕，桌面生成独立图标，点开全屏运行，不显示 Safari 地址栏。
- **安卓（Chrome/Edge）**：菜单 → 添加到主屏幕 / 安装应用。

> 这是网页应用，不做本机 TUN/系统 VPN，用于远程连接并控制面板内的软路由内核；无需开发者账号、无需签名即可分发给其他用户访问。

### 卸载

停止并禁用服务、删除二进制；默认保留配置目录：

```bash
curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh -s -- uninstall
```

连配置目录（`/etc/xbone-panel`）一起彻底删除：

```bash
curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh -s -- uninstall --purge
```

> 卸载只移除面板自身，不删除独立的 mihomo 内核二进制。

## 本地编译运行

```bash
cd router-panel
go build -o xbone-panel .
./xbone-panel -config config.example.json
# 浏览器访问 http://路由器IP:8088
```

## 配置项（panel.json）

| 字段 | 说明 | 默认值 |
|------|------|--------|
| `listen` | 监听地址端口 | `:8088` |
| `panel_password` | 面板访问口令（明文，过渡期兼容；改密后自动转为哈希） | 空 |
| `panel_password_hash` | 面板口令哈希（PBKDF2，由改密接口写入，一般手填留空） | 空 |
| `session_ttl_minutes` | 面板会话有效期（分钟） | `1440` |
| `panel_url` | 后端面板/API 直连地址 | `https://gly.xbone.fyi` |
| `decrypt_key` | 订阅解密密钥，需与服务端插件一致 | 内置 |
| `fallback_keys` | 兜底解密密钥列表 | 内置 |
| `subscription_ua` | 订阅请求 UA，服务端按 UA 返回格式 | `FlClash` |
| `mihomo_controller` | 内核控制口地址 | `127.0.0.1:9090` |
| `mihomo_secret` | 内核控制口密钥（无则留空） | 空 |
| `core_binary` | mihomo 内核可执行文件路径 | `/usr/local/bin/mihomo` |
| `core_config_dir` | 内核数据目录（地理数据等） | `/etc/xbone-panel` |
| `core_config_file` | 订阅落盘生成的内核配置文件 | `/etc/xbone-panel/config.yaml` |
| `core_geo_dir` | 地理数据目录 | `/etc/xbone-panel` |
| `refresh_minutes` | 订阅定时刷新周期（分钟） | `60` |
| `mixed_port` | 内核混合代理端口 | `7890` |
| `allow_lan` | 是否允许局域网连接 | `false` |
| `mode` | 运行模式（rule/global/direct） | `rule` |
| `log_level` | 内核日志级别 | `info` |
| `enable_tun` | 是否开启 TUN 模式 | `false` |
| `dns_enabled` | 是否启用内置 DNS | `true` |
| `dns_nameservers` | DNS 上游服务器列表 | `223.5.5.5, 119.29.29.29` |
| `fake_ip_range` | fake-ip 网段 | `198.18.0.1/16` |

## 多架构交叉编译

```bash
# x86_64
GOOS=linux GOARCH=amd64 go build -o xbone-panel-linux-amd64 .
# ARM64（树莓派4/5、大多数 ARM 软路由）
GOOS=linux GOARCH=arm64 go build -o xbone-panel-linux-arm64 .
# ARMv7
GOOS=linux GOARCH=arm GOARM=7 go build -o xbone-panel-linux-armv7 .
```

## 打包 OpenWrt / iStoreOS ipk

编译出对应架构二进制后，用脚本打成 `.ipk`（内含 procd 开机服务注册）：

```bash
sh scripts/build-ipk.sh xbone-panel-linux-amd64 amd64 latest ./dist
# 产物: ./dist/xbone-panel_latest_amd64.ipk
```

路由器上安装：

```bash
opkg install xbone-panel_latest_amd64.ipk
# 装好后编辑 /etc/xbone-panel/panel.json，再启动服务
/etc/init.d/xbone-panel enable
/etc/init.d/xbone-panel start
```

## 真机部署（Linux / systemd）

1. 放置文件：
   - 内核：`/usr/local/bin/mihomo`
   - 后台：`/usr/local/bin/xbone-panel`
   - 配置：`/etc/xbone-panel/panel.json`（参照 `config.example.json`）
2. 启用服务：

```bash
cp scripts/mihomo.service        /etc/systemd/system/
cp scripts/xbone-panel.service  /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now mihomo.service xbone-panel.service
```

## 真机部署（OpenWrt / iStoreOS，procd）

1. 放置内核与后台二进制到 `/usr/local/bin/`，配置放到 `/etc/xbone-panel/panel.json`。
2. 安装守护脚本：

```bash
cp scripts/mihomo.init        /etc/init.d/mihomo
cp scripts/xbone-panel.init   /etc/init.d/xbone-panel
chmod +x /etc/init.d/mihomo /etc/init.d/xbone-panel
/etc/init.d/mihomo enable
/etc/init.d/xbone-panel enable
/etc/init.d/mihomo start
/etc/init.d/xbone-panel start
```

## 待办（真机阶段）

- [x] 内核基础配置模板：控制器、混合端口、allow-lan、模式、DNS、TUN 开关，与订阅配置深合并（订阅优先）。
- [x] 内核进程拉起与保活：异常退出自动重启；后台状态接口返回进程与控制器连通情况。
- [x] 内核日志落盘到文件，状态接口暴露最近报错与日志路径。
- [x] 业务页面：流量明细、工单、公告、帮助中心（知识库）。
- [x] OpenWrt ipk 打包脚本与多架构产物接入 CI。
- [x] 面板口令哈希存储（PBKDF2），支持页面内修改口令。
- [x] 内核/后端网络连通性自检与健康评分；工单发帖、详情对话、回复与关闭。
- [x] 流量统计柱状图；面板配置网页表单编辑并落盘。
- [ ] 配置修改后热重载内核/面板，免重启生效；TUN/网关模式真机验证。

## 已知边界

- 骨架对接“已经在跑的内核 9090 控制口”；守护脚本负责拉起内核，但内核配置模板与 TUN/网关模式尚未在真机验证。
- 后端连通性、订阅解密需在能访问 `panel_url` 的网络环境下验证；纯离线环境无法登录/拉订阅。
- 现有 Flutter 界面代码不复用到本组件，页面布局参照主客户端重做。
