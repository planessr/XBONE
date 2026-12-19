# XBONE Update（Xboard 插件）

给 XBONE 客户端做在线更新的服务端插件：从 GitHub Releases 拉取安装包清单，按平台/架构下发给客户端；版本号用**提交短哈希**（和客户端「版本与更新」页一致），更新历史来自仓库提交记录。

## 它能干什么

- `GET /api/v1/xbone/update/manifest` —— 返回最新构建、更新说明、各平台下载地址、历史版本
- `GET /api/v1/xbone/update/history` —— 只返回历史列表
- `GET /api/v1/xbone/update/download/{文件名}` —— 下载通道：默认 302 跳 GitHub（可拼加速前缀），也可切成服务器中转并透传 Range
- 带缓存（默认 300 秒）和过期兜底：GitHub 抽风时继续返回上一次成功的清单

## 安装

1. 把本目录整个拷到 Xboard 根目录的 `plugins/` 下，并确认目录名是 `XboneUpdate`：

```bash
cp -r XboneUpdate /path/to/xboard/plugins/
chown -R www-data:www-data /path/to/xboard/plugins/XboneUpdate
```

2. 在 Xboard 后台 → 插件 → 找到「XBONE Update」→ 安装 / 启用。
3. 点进配置，按需填写：
   - `repo`：`planessr/XBONE`
   - `github_token`：强烈建议填（不然 GitHub API 只有 60 次/小时，多人同时检查更新容易打满）
   - `download_mode`：`redirect`（默认，省带宽）或 `proxy`（服务器中转）
   - `proxy_prefix`：默认 `https://gh-proxy.com/`，留空则直连
   - `min_supported`：填某个构建哈希，低于它的版本会被标记为强制更新
4. 验证：

```bash
curl -s "https://你的面板域名/api/v1/xbone/update/manifest" | head -c 600
```

看到 `latest` / `history` 就通了。

## 产物命名约定（重要）

插件靠文件名识别构建，Release 里的安装包必须形如：

```
XBONE-<7位提交哈希>-<平台>-<架构>.<扩展名>
例：XBONE-be4aab9-android-arm64-v8a.apk
    XBONE-be4aab9-windows-amd64.exe
    XBONE-be4aab9-linux-amd64.AppImage
    XBONE-be4aab9-macos-arm64.dmg
```

平台取值：`android` / `windows` / `macos` / `linux` / `router`。
架构取值：`amd64` / `arm64` / `arm` / `armv7` / `arm64-v8a` 等，客户端会先用 `平台-架构` 精确匹配，匹配不到再退到 `平台`。

## 客户端怎么用

客户端拉 `/api/v1/xbone/update/manifest?os=android&arch=arm64&build=<当前哈希>&channel=stable`，
对比 `latest.version`（哈希）与本地构建哈希；不同且 `published_at` 比本地构建时间新，就显示「发现新版本」。

## 排错

- 返回 `update source unavailable`：服务器访问不了 api.github.com，检查出网 / 配 `github_token`。
- `history` 为空：仓库是私有仓库或 token 没权限。
- 下载 404：Release 里没有符合命名约定的文件，先看 `assets` 字段里插件识别到了什么。
