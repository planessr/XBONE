<div align=center>

# XBONE

**多平台代理客户端 · 手机 / 桌面 / 软路由同一套界面与功能**

</div>

---

## ⚡ 一键安装脚本（先看这里）

两个脚本都在本页 Assets 里，也可以直接用下面的命令跑。纯 shell、无第三方依赖，下载走 GitHub 加速源，失败自动回退直连。

### 1. Linux 桌面端 — `install-linux.sh`

**方式 A：一条命令装完（自动识别发行版，有 apt 用 deb，没有就用 AppImage）**

```bash
curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install-linux.sh | sh
```

**方式 B：先下载、看一眼、再执行（更稳妥）**

```bash
curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install-linux.sh -o /tmp/xbone-install.sh
less /tmp/xbone-install.sh        # 检查脚本内容，按 q 退出
sh /tmp/xbone-install.sh          # 安装
```

**执行后会发生什么**

1. 检查架构：支持 `x86_64 / amd64`。ARM 设备（路由器、开发板）不支持桌面版，请用下面的软路由版。
2. 检查权限：装系统目录需要 root；没有 root 但有 `sudo` 会提示输入密码；两者都没有则自动装到用户目录 `~/.local`。
3. 从本页 `latest` 拉取最新文件名（版本号不写死），经加速源下载 deb 或 AppImage。
4. 安装：deb 走 `apt-get install ./xxx.deb` 并自动补依赖；AppImage 放到 `/opt/xbone/XBONE.AppImage`，建立 `xbone` 命令与桌面菜单项。
5. 结束后在应用菜单里找 **XBONE**，或终端执行 `xbone`。

**常用参数**

```bash
METHOD=deb       sh install-linux.sh    # 强制用 deb
METHOD=appimage  sh install-linux.sh    # 强制用 AppImage（任何发行版都能用）
sh install-linux.sh status              # 查看安装位置与版本
sh install-linux.sh uninstall           # 卸载（保留配置目录）
GITHUB_PROXY=    sh install-linux.sh    # 不走加速源，直连 GitHub
```

### 2. 软路由 / OpenWrt / iStoreOS — `install.sh`

路由器上跑的网页面板（不是桌面客户端），支持 `amd64 / arm64 / armv7`。**在路由器上以 root 执行：**

```bash
curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh
```

**执行后会发生什么**

1. 识别系统：systemd（Debian / Ubuntu / 软路由 Linux）或 OpenWrt 的 procd，注册开机自启服务。
2. 自动判断 CPU 架构，下载对应 `xbone-panel-linux-<架构>` 到 `/usr/local/bin/xbone-panel`。
3. 下载 mihomo 内核到 `/usr/local/bin/mihomo`（已存在则跳过）。
4. 生成配置 `/etc/xbone-panel/panel.json`，启动服务，默认端口 **8088**。
5. 浏览器打开 `http://路由器IP:8088` 管理。

**常用用法**

```bash
# 自定义端口与面板口令
PORT=8088 PANEL_PASSWORD=你的口令 sh -c "$(curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install.sh)"

# 先下载再执行（有菜单：安装 / 卸载 / 状态 / 日志）
curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install.sh -o /tmp/xbone-panel.sh
sh /tmp/xbone-panel.sh

# 免菜单直接指定动作
sh install.sh install            # 安装
sh install.sh uninstall          # 卸载（保留配置）
sh install.sh uninstall --purge  # 彻底卸载（删配置）
sh install.sh status             # 运行状态
sh install.sh logs               # 查看日志
```

OpenWrt / iStoreOS 也可以直接在「系统 → 软件包」里安装本页的 `xbone-panel_latest_<架构>.ipk`。

---

## 📦 手动下载安装包

| 平台 | 架构 / 格式 | 产物 |
| --- | --- | --- |
| Android | arm64-v8a / APK | `XBONE-2.6.1-android-arm64-v8a.apk` |
| Windows | amd64 / 安装版 | `XBONE-2.6.1-windows-amd64-setup.exe` |
| Windows | amd64 / 便携版 | `XBONE-2.6.1-windows-amd64-portable.zip` |
| Linux | amd64 / deb | `XBONE-2.6.1-linux-amd64.deb`（Debian / Ubuntu 22.04+） |
| Linux | amd64 / AppImage | `XBONE-2.6.1-linux-amd64.AppImage`（通用免安装） |
| macOS | Apple 芯片 | `XBONE-2.6.1-macos-arm64.dmg` |
| macOS | Intel 芯片 | `XBONE-2.6.1-macos-amd64.dmg` |
| 软路由 | amd64 / arm64 / armv7 | `xbone-panel-linux-*`、`xbone-panel_latest_*.ipk` |
| 脚本 | 一键安装 | `install-linux.sh`、`install.sh` |

**手动安装要点**

- **Windows**：exe 双击跟向导装；zip 解压即用、不写注册表。SmartScreen 提示未知发布者时点「更多信息 → 仍要运行」。
- **Linux deb**：`sudo apt install ./XBONE-2.6.1-linux-amd64.deb`
- **Linux AppImage**：`chmod +x XBONE-2.6.1-linux-amd64.AppImage && ./XBONE-2.6.1-linux-amd64.AppImage`
- **macOS**：未做 Apple 公证，首次打开右键图标 →「打开」，或执行 `xattr -dr com.apple.quarantine /Applications/Flclash.app`。
- **Android**：支持 Android 7.0 及以上 arm64 机型。

---

## 🖥 桌面端说明

- 三端窗口按手机比例 **430×900** 启动（屏幕较小时按可用区域收敛），宽度小于 720 使用手机布局（底部三项导航），拉宽后才出现左侧图标栏。
- Linux 使用系统原生标题栏，可拖动可关闭；Windows / macOS 使用自绘标题栏。
- 界面、功能、配色与手机端保持一致。

> 本 Release 由 `main` 分支 CI 自动构建并滚动覆盖，文件名里的版本号以实际产物为准。源码与使用教程见 [README](https://github.com/planessr/XBONE/blob/main/README.md)。
