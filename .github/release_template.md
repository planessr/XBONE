<div align=center>

**XBONE — 多平台代理客户端**

[前往 Release 页面查看全部产物](https://github.com/planessr/XBONE/releases/tag/latest)

</div>

**按你的操作系统选择对应安装包：**

<div align=left>
<table>
    <thead align=left>
        <tr>
            <th>操作系统</th>
            <th>架构 / 格式</th>
            <th>产物文件</th>
        </tr>
    </thead>
    <tbody align=left>
        <tr>
            <td>Android</td>
            <td>arm64-v8a / APK</td>
            <td><code>XBONE-&lt;版本&gt;-android-arm64-v8a.apk</code></td>
        </tr>
        <tr>
            <td rowspan="2">Windows</td>
            <td>amd64 / 安装版</td>
            <td><code>XBONE-&lt;版本&gt;-windows-amd64-setup.exe</code></td>
        </tr>
        <tr>
            <td>amd64 / 便携版</td>
            <td><code>XBONE-&lt;版本&gt;-windows-amd64-portable.zip</code></td>
        </tr>
        <tr>
            <td rowspan="2">Linux</td>
            <td>amd64 / deb 包</td>
            <td><code>XBONE-&lt;版本&gt;-linux-amd64.deb</code>（Debian / Ubuntu 系）</td>
        </tr>
        <tr>
            <td>amd64 / AppImage</td>
            <td><code>XBONE-&lt;版本&gt;-linux-amd64.AppImage</code>（通用免安装包）</td>
        </tr>
        <tr>
            <td rowspan="2">macOS</td>
            <td>arm64 / Apple 芯片</td>
            <td><code>XBONE-&lt;版本&gt;-macos-arm64.dmg</code>（M 系列芯片）</td>
        </tr>
        <tr>
            <td>amd64 / Intel 芯片</td>
            <td><code>XBONE-&lt;版本&gt;-macos-amd64.dmg</code>（Intel 芯片）</td>
        </tr>
    </tbody>
</table>
</div>

**产物说明：**

- **Android**：`arm64-v8a` Release APK，支持 Android 7.0 及以上 arm64 机型。
- **Windows**：`amd64` 提供安装版 `.exe`（双击按向导安装）与便携版 `.zip`（解压即用，不写注册表）。
- **Linux**：`amd64` 提供 `deb` 包（Debian / Ubuntu，`sudo apt install ./xxx.deb`）与通用 `AppImage`（赋予执行权限后直接运行）。
- **macOS**：Apple 芯片选 `arm64`，Intel 芯片选 `amd64`，均为 `.dmg`；首次启动若提示无法验证开发者，可在「应用程序」右键打开，或执行 `xattr -dr com.apple.quarantine /Applications/Flclash.app` 移除隔离属性。

> 本 Release 由 `main` 分支自动构建，随每次推送滚动更新；实际文件名以 Release 页面列出的产物为准。安装与配置教程见 [README](https://github.com/planessr/XBONE/blob/main/README.md)。
