<div align="center">

# Orange

[![许可证](https://img.shields.io/github/license/chen08209/FlClash?style=flat-square)](LICENSE)
[![Telegram群组](https://img.shields.io/badge/Telegram-加入群组-blue?style=flat-square&logo=telegram)](https://t.me/V2Hiidify)

**基于 FlClash v0.8.85 的多平台代理客户端，深度集成全新 XBoard 面板支持**

[English](README.md) | [简体中文](README_zh_CN.md)

</div>

---

## 📖 项目简介

Orange 是基于 [FlClash v0.8.85](https://github.com/chen08209/FlClash) 的增强版本，深度集成了 **XBoard v20250905-b144770** 面板支持。本项目采用模块化设计理念，将所有 XBoard 相关功能封装在独立的 `lib/xboard` 模块中，最大限度减少与上游 FlClash 的代码冲突，便于后续跟进上游更新。

### 🎯 核心设计理念

- **FlClash 作为 Core**：将原版 FlClash 视为核心依赖，所有定制功能均在独立模块中实现
- **最小侵入式改动**：涉及原生 UI 修改时（如订阅组件），采用复制原实现并独立维护的方式
- **SDK 化设计**：XBoard SDK 独立于 FlClash，可方便嵌入其他 Flutter 项目使用
- **更新友好**：最大限度减少 `git pull` 上游更新时的合并冲突问题

---

## ✨ 核心特性

### 🛡️ 入口域名防封锁机制
- 多域名竞速策略
- 国内中转服务器支持
- 数据混淆与加密传输
- UA 对等密钥验证

### 🚀 高可用性保障
- 域名竞速自动选择最快节点
- 多源配置自动降级
- 缓存机制提升响应速度
- 自动容灾切换

### 🔐 安全与加密
- TLS 证书验证
- 订阅数据加密
- API 响应混淆
- 私有证书支持

### 🌐 配置文件托管
- GitHub/Gitee 多源配置
- 客户端加密解密
- CDN 加速支持
- 灵活的降级策略

### 📡 扩展功能
- 在线客服系统集成
- 设备上报与远程任务
- 自动更新检查
- WebSocket 实时通信

> 📚 **详细说明**：查看 [核心特性文档](docs/features.md)

---

## 🚀 快速开始

> 📖 **配置教程**：[最小可用性配置指南](docs/quick-start.md) | [配置示例](docs/examples/minimal.md)

### 1. 下载安装包

所有安装包都在 [Release 页面](https://github.com/planessr/XBONE/releases/tag/latest) 提供，推送 `main` 后会自动更新到最新构建。按你的系统选择对应文件：

| 平台 | 安装包文件 | 说明 |
|------|-----------|------|
| Android | `XBONE-<版本>-android-arm64-v8a.apk` | 安卓 7.0+，arm64 机型 |
| Windows | `XBONE-<版本>-windows-amd64-setup.exe` | 安装版，双击下一步即可 |
| Windows | `XBONE-<版本>-windows-amd64-portable.zip` | 便携版，解压即用，不写注册表 |
| Linux | `XBONE-<版本>-linux-amd64.deb` | Debian / Ubuntu 系（amd64） |
| Linux | `XBONE-<版本>-linux-amd64.AppImage` | 通用免安装包，多数发行版可直接运行 |
| macOS | `XBONE-<版本>-macos-arm64.dmg` | Apple 芯片（M 系列） |
| macOS | `XBONE-<版本>-macos-amd64.dmg` | Intel 芯片 |

### 2. 各平台安装步骤

#### 🤖 Android

1. 在 Release 页面下载 `.apk` 文件传到手机。
2. 首次安装时系统会提示“允许安装未知来源应用”，按提示在设置里允许当前浏览器/文件管理器。
3. 点击 `.apk` 完成安装，桌面出现应用图标后打开即可。

#### 💻 Windows

- **安装版（.exe）**：双击 `setup.exe`，按向导选择安装目录，完成后从开始菜单或桌面快捷方式启动。
- **便携版（.zip）**：解压压缩包，进入解压后的文件夹，双击主程序运行即可；配置文件保存在程序同目录。

> 若 Windows SmartScreen 弹出“已保护你的电脑”，点击“更多信息” → “仍要运行”（本应用为自行构建，未购买代码签名证书）。

#### 🐧 Linux

**deb 包（Debian / Ubuntu）：**

```bash
# 进入下载目录后执行（文件名按实际版本替换）
sudo apt install ./XBONE-2.6.1-linux-amd64.deb
```

也可以用：

```bash
sudo dpkg -i XBONE-2.6.1-linux-amd64.deb
sudo apt-get install -f   # 自动补齐缺失依赖
```

**AppImage 通用包：**

```bash
chmod +x XBONE-2.6.1-linux-amd64.AppImage
./XBONE-2.6.1-linux-amd64.AppImage
```

> 部分精简系统缺少 GTK / WebKit 依赖，可先执行：
> `sudo apt install -y libgtk-3-dev libayatana-appindicator3-dev libkeybinder-3.0-dev libwebkit2gtk-4.1-dev`

#### 🍎 macOS

1. 先确认自己的芯片类型：苹果菜单 →“关于本机”，看到“Apple M 系列”选 **arm64**，看到“Intel”选 **amd64**。
2. 打开下载的 `.dmg`，把应用图标拖到“应用程序”文件夹。
3. 首次启动：如果提示“无法打开，因为无法验证开发者”，在“应用程序”里**右键点应用 → 打开**，再确认打开；也可以在终端执行下面命令移除隔离属性后再启动：

```bash
xattr -dr com.apple.quarantine /Applications/Flclash.app
```

### 3. 自己从源码构建

> 🛠️ **详细步骤**：[构建指南](docs/build-guide.md)

### 4. 配置应用

详细配置步骤请查看文档：

> ⚙️ **配置指南**：[快速开始](docs/quick-start.md) | [配置文档](docs/configuration.md) | [配置示例](docs/examples/minimal.md)

---

## 📖 使用教程

<div align="center">

**① 主页** — 启动应用后进入主页，可查看当前连接状态、节点与入口信息。

![主页](images/homepage.jpg)

**② 套餐计划** — 在套餐页面查看可用的订阅套餐与价格。

![套餐计划](images/plans.jpg)

**③ 购买页面** — 选择套餐后在购买页面下单支付，套餐生效后订阅会自动写入客户端。

![购买](images/purchase.jpg)

**④ 邀请页面** — 可查看邀请链接、邀请人数与返利情况。

![邀请](images/invitepage.jpg)

**⑤ 通知公告** — 查看站点公告、维护通知与最新动态。

![通知](images/notice.jpg)

**⑥ 连接上网** — 订阅写入后回到主页，选择可用节点，打开主开关即可连接；如需切换节点或查看延迟，在节点列表里选择对应线路。

</div>

> 💡 首次使用需要先在面板侧完成注册 / 登录；如果应用内打不开面板地址，请确认网络或按 [快速开始](docs/quick-start.md) 配置好转发代理。

---

## 📚 文档导航

| 文档 | 说明 |
|------|------|
| [快速开始](docs/quick-start.md) | 5分钟最小可用性配置教程 |
| [构建指南](docs/build-guide.md) | 完整的构建和运行环境配置 |
| [配置文档](docs/configuration.md) | 完整的配置说明和示例 |
| [核心特性](docs/features.md) | 详细的功能说明和使用方法 |
| [服务端部署](docs/server-deployment.md) | XBoard 面板和 Caddy 反代配置 |
| [安全配置](docs/security.md) | 证书、加密、混淆等安全配置 |
| [文档中心](docs/README.md) | 所有文档的索引和导航 |

---

## 📸 应用截图

<div align="center">

<img src="images/homepage.jpg" width="160" alt="主页"/> <img src="images/plans.jpg" width="160" alt="套餐计划"/> <img src="images/purchase.jpg" width="160" alt="购买页面"/> <img src="images/invitepage.jpg" width="160" alt="邀请页面"/> <img src="images/notice.jpg" width="160" alt="通知公告"/>

<details>
<summary>📱 点击查看大图预览</summary>

<br/>

**主页界面**
![主页](images/homepage.jpg)

---

**套餐计划**
![套餐计划](images/plans.jpg)

---

**购买页面**
![购买](images/purchase.jpg)

---

**邀请页面**
![邀请](images/invitepage.jpg)

---

**通知公告**
![通知](images/notice.jpg)

</details>

</div>

---

## 📱 平台支持

| 平台 | 状态 | 产物 / 备注 |
|-----|------|------|
| Android | ✅ 支持 | arm64-v8a APK，推荐 Android 7.0+ |
| Windows | ✅ 支持 | amd64 安装版 exe + 便携版 zip，Windows 10+ |
| macOS | ✅ 支持 | arm64（Apple 芯片）/ amd64（Intel）dmg，macOS 10.14+ |
| Linux | ✅ 支持 | amd64 deb + AppImage，需 GTK / WebKit 依赖 |
| iOS | ⏳ 规划中 | 待适配 |

---

## ⚠️ 免责声明

1. **开源声明**：
   - 本项目基于开源协议发布
   - 核心代码来自 FlClash 和 Clash Meta
   - XBoard 模块为独立开发

2. **使用风险**：
   - 本软件仅供学习和研究使用
   - 使用前请充分评估隐私和安全风险
   - 用户需自行承担使用本软件的风险

3. **安全警告**：
   - 关闭证书验证将导致严重安全风险
   - 仅在可信的测试环境中使用
   - 生产环境必须启用 HTTPS 证书验证

4. **效果声明**：
   - 数据混淆功能的有效性未经权威验证
   - 不保证能够完全防止检测和封锁
   - 请根据实际需求谨慎使用

---

## 🤝 贡献与支持

### 上游项目

- [FlClash](https://github.com/chen08209/FlClash) - 多平台 Clash 客户端
- [Clash Meta](https://github.com/MetaCubeX/Clash.Meta) - Clash 内核


### Star 支持

如果这个项目对您有帮助，欢迎给个 ⭐ Star！



---

<div align="center">

**© 2025 Orange. All Rights Reserved.**

</div>
