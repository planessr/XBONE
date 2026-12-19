# XBONE Update（Xboard 插件）

给 XBONE 客户端做在线更新的服务端插件。**所有检测都由你在后台手动点一下触发**，客户端只认本插件的清单和下载地址，永远不访问 GitHub。

## 工作方式

1. 你在后台点「检测更新」→ 插件去 GitHub 读最新 Release（`planessr/XBONE`，tag `latest`）。
2. 插件把最新构建的安装包**下载到你自己的服务器**（`storage/app/xbone-updates`）。
3. 插件自动写一条发布记录：哈希（文件名里的 7 位短哈希）、发布时间、更新说明（取该提交的 commit message，没有就用 Release 说明）、各平台本地下载地址。
4. 客户端只请求你的 `/api/v1/xbone/update/manifest`，拿到版本哈希 + 更新说明 + 你服务器上的下载地址，直接下载。

只有第 1、2 步会碰 GitHub，而且只在你点击按钮时发生。客户端访问清单不会触发任何 GitHub 请求。

## 接口

- `GET /api/v1/xbone/update/manifest?build=<客户端当前哈希>&os=android&arch=arm64` —— 最新构建 + 历史 + 下载地址；`force` 表示是否强制更新
- `GET /api/v1/xbone/update/history` —— 只有历史列表
- `GET /api/v1/xbone/update/download/{文件名}` —— 从你服务器发文件，支持 Range（断点续传）
- `GET /api/v1/xbone/update/admin?token=...` —— 发布后台
- `POST /api/v1/xbone/update/admin/check?token=...` —— 检测更新 + 下载到服务器 + 自动写记录（后台那个按钮）
- `GET /api/v1/xbone/update/admin/sync?token=...` —— 只取版本信息，不下载
- `POST /api/v1/xbone/update/admin/save?token=...` —— 手填/改一条发布记录
- `POST /api/v1/xbone/update/admin/mirror?token=...` —— 把 Release 里所有 XBONE 包拉到服务器（含历史构建）

清单有缓存（默认 300 秒）并带过期兜底：GitHub 或服务器临时出错时，客户端拿到的是上一次成功的清单，不会因此报错。

## 安装

1. 把本目录整个拷到 Xboard 根目录的 `plugins/` 下，目录名必须是 `XboneUpdate`：

```bash
cp -r XboneUpdate /path/to/xboard/plugins/
chown -R www-data:www-data /path/to/xboard/plugins/XboneUpdate
```

2. 后台 → 插件 → 找到「XBONE Update」→ 安装 / 启用。
3. 配置项：
   - `repo`：`planessr/XBONE`
   - `github_token`：建议填（不填 GitHub API 只有 60 次/小时）
   - `release_tag`：`latest`
   - `proxy_prefix`：拉不动 GitHub 时的加速前缀，留空直连；**只在服务器端使用**
   - `cache_ttl`：清单缓存秒数，默认 300
   - `min_supported`：填一个构建哈希，比它旧的客户端会被要求强制更新
   - `notes_map`：可选，`{"哈希":"自定义说明"}` 覆盖自动取的说明
   - `mirror_dir`：包存放目录，默认 `storage/app/xbone-updates`
   - `admin_token`：后台口令，必须填，否则后台和检测接口都拒绝访问
4. 验证：

```bash
curl -s "https://你的面板域名/api/v1/xbone/update/manifest" | head -c 600
```

## 后台怎么用

**入口就一个固定地址**（建议存成书签）：

```
https://你的面板域名/api/v1/xbone/update/admin
```

- 浏览器里已经登录着面板后台 → 直接进，不用输任何口令。
- 没登录 → 出现一个口令输入框，填插件配置里的 `admin_token`，之后这台设备 30 天免输。
- 也可以用带口令的链接直达：`.../admin?token=你的admin_token`（分享给别人临时看时用）。

进去以后：

- **检测更新（下载到服务器）**：一键完成"查 GitHub → 下包到服务器 → 填好哈希和说明"。首次会等几十秒到一两分钟（看包大小）。
- **只取版本信息（不下载）**：只看最新哈希和说明，占带宽少。
- **保存并下发**：手改说明、或换成自己的 CDN 直链后发布。
- 下方列表是已发布的版本，最新的排最前。

## 产物命名约定（必须遵守）

插件靠文件名识别构建：

```
XBONE-<7位提交哈希>-<平台>-<架构>.<扩展名>
例：XBONE-be4aab9-android-arm64-v8a.apk
    XBONE-be4aab9-windows-amd64.exe
    XBONE-be4aab9-linux-amd64.AppImage
    XBONE-be4aab9-macos-arm64.dmg
```

平台：`android` / `windows` / `macos` / `linux` / `router`。
扩展名：`apk` / `exe` / `zip` / `deb` / `rpm` / `AppImage` / `dmg` / `ipk`。

## 常见问题

- **检测报 `github http 403/429`**：没填 token 或额度用完，填 `github_token`。
- **检测报 `curl failed`**：服务器出网被限制，填 `proxy_prefix`（如 `https://gh-proxy.com/`）。
- **客户端一直显示旧版本**：清单缓存还在（最多 5 分钟），或客户端本地缓存了清单；重进「版本与更新」页会刷新。
- **下载 502**：服务器还没缓存这个包且拉取失败，先在后台点一次「检测更新」。

## 打不开发布页怎么办

按现象对号入座：

- **404**：路由没注册。依次检查：插件是否「已启用」；目录名是否正好是 `plugins/XboneUpdate`；改完文件后在面板清一次缓存（或服务器执行 `php artisan optimize:clear`）。
- **卡 30 秒后 503 / upstream connect error**：旧版插件在等 GitHub（服务器出不了网）或等 Redis。换 v1.3.2 起，清单和发布页完全不联网。
- **能打开但很慢**：服务器到 GitHub 慢，点「检测更新」时耐心等一次，之后客户端都从你服务器拿。

完全不想碰面板路由时，用仓库里的 `server/standalone/xbone-admin.php`：
放到面板 `public/` 下，访问 `https://你的域名/xbone-admin.php`，第一次设置口令即可。它和插件读写同一份 `storage/app/xbone-updates`。
