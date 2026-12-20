# XBONE 官网 · 下载页

静态页面，**自动读发布页接口**：打开时向插件的 `/APP/site` 取一次数据，拿到最新版本号、更新说明和各平台安装包地址；接口不通（离线打开、被墙、没部署插件）时自动退回 `config.js` 里的静态值，页面不会白屏。

采用多文件结构：主页 `index.html` 负责页面，接口地址与兜底下载链接集中在独立的 **`config.js`** 里。

## 零、自动跟随发布页（推荐）

`config.js` 顶部这一行就是开关：

```js
api: 'https://gly.xbone.fyi/APP/site',
```

- 面板发布页里「检测更新」把包拉到服务器、或手动删掉旧包之后，**刷新下载页就能看到最新内容**，不用再改任何文件。
- 接口按平台返回最新包：Android（arm64 / arm32）、macOS（Apple / Intel）、Windows（安装版 / 便携版）、Linux 桌面（deb / rpm / AppImage）、软路由（ipk）。某个平台没有包，那个平台就显示「敬请期待」。
- 想彻底断开接口、只用静态配置：把 `api` 改成 `''` 即可。
- 接口允许跨域（`Access-Control-Allow-Origin: *`），所以页面放在 `gly.xbone.fyi` 或别的域名都能用。

部署建议：把本目录整体上传到 `gly.xbone.fyi` 的站点根目录下新建的 `download/` 目录，访问 `https://gly.xbone.fyi/download/`（同域，不受任何跨域限制）。

## 一、怎么改下载链接和版本号

只编辑同目录下的 **`config.js`**，`index.html` 不用动：

- `links` 里填各平台安装包地址；留空 `''` 的按钮会置灰，显示「敬请期待」，不会跳转。
- `info` 里填版本号、日期、更新说明；留空则不显示对应内容。

```js
links: {
  windows: { url: 'https://你的域名/安装包.exe', urlPortable: 'https://你的域名/便携包.zip' }
},
info: {
  windows: { version: '2.6.1', date: '', changelog: '' }
}
```

- 地址、版本号都用**英文单引号** `' '` 包起来，每行结尾逗号别漏。
- 保存后刷新浏览器（`Ctrl + F5` 强制刷新）即可生效。

## 二、字段对照

| 平台 | 链接字段 | 说明 |
|---|---|---|
| iOS | `url` | 主包地址 |
| Android | `url` / `url32` | 64 位主包 / 电视老设备 32 位包 |
| macOS | `url` / `urlIntel` | Apple 芯片 / Intel 芯片版 |
| Windows | `url` / `urlArm` / `urlPortable` | 常规版 / ARM 版 / 便携版 zip |
| Linux 桌面 | `url` / `urlRpm` / `urlTar` | DEB 包 / RPM 包 / 便携包（AppImage） |
| 软路由 | `url` | 固件包地址 |

## 三、文件结构

| 文件 / 目录 | 说明 |
|---|---|
| `index.html` | 主页（下载、功能、使用方法、常见问题），页面结构与样式 |
| `config.js` | **下载链接与版本信息配置文件，你唯一需要编辑的文件** |
| `logo.png` | 站点图标；换自己的品牌图标时同名替换即可 |
| `support.html` | 技术支持页 |
| `privacy.html` | 隐私政策 |
| `terms.html` | 用户协议 |
| `guide/XBONE_linux.html` | 软路由 / 梅林固件安装引导页（备用） |
| `guide/tf-Tutorial.html` | iOS 内测邀请引导页（备用） |
| `preview.png` | 首页预览图 |

## 四、部署与注意事项

- 本地双击 `index.html` 即可打开；上传到服务器时，`config.js` 必须和 `index.html` 放在**同一个文件夹**，目录结构保持不变。
- 页面不含远程脚本、统计埋点或常驻连接；除你自己填的下载地址外，不会主动访问外部网络。
- 上传后若页面还是旧内容，按 `Ctrl + F5` 强制刷新，排除浏览器缓存。
- 下载链接请先在浏览器里点开确认能真正下载。
- `logo.png` 仍是原站图标图案，换成自有图标时同名替换即可。
- 子页面里的公司名、联系邮箱等文案，按需在对应 `.html` 里修改。
