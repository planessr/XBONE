#!/bin/sh
# XBONE 路由器面板一键安装脚本
# 用法（root）：
#   curl -fsSL https://github.com/planessr/XBONE/releases/latest/download/install.sh | sh
# 可选环境变量：PORT=8088 PANEL_PASSWORD=你的口令
set -eu

REPO="planessr/XBONE"
BASE="https://github.com/${REPO}/releases/latest/download"
BIN_NAME="xbone-panel"
INSTALL_BIN="/usr/local/bin/${BIN_NAME}"
CONFIG_DIR="/etc/xbone-panel"
CONFIG_FILE="${CONFIG_DIR}/panel.json"
PORT="${PORT:-8088}"
PANEL_PASSWORD="${PANEL_PASSWORD:-}"

# 1. root 检测
if [ "$(id -u)" -ne 0 ]; then
  echo "请使用 root 运行（加 sudo）。"
  exit 1
fi

# 2. 架构探测
arch="$(uname -m)"
case "$arch" in
  x86_64|amd64)  goarch="amd64" ;;
  aarch64|arm64) goarch="arm64" ;;
  armv7l|armv7)  goarch="armv7" ;;
  *) echo "不支持的架构: $arch"; exit 1 ;;
esac
asset="xbone-panel-linux-${goarch}"
echo ">> 架构 $arch -> $asset"

# 3. 下载对应二进制
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
echo ">> 下载 ${BASE}/${asset}"
if command -v curl >/dev/null 2>&1; then
  curl -fSL --retry 3 -o "$tmp" "${BASE}/${asset}"
elif command -v wget >/dev/null 2>&1; then
  wget -O "$tmp" "${BASE}/${asset}"
else
  echo "需要 curl 或 wget。"; exit 1
fi

# 4. 安装二进制
cp "$tmp" "$INSTALL_BIN"
chmod 0755 "$INSTALL_BIN"
echo ">> 已安装到 $INSTALL_BIN"

# 5. 生成配置（已有配置则保留）
mkdir -p "$CONFIG_DIR"
if [ ! -f "$CONFIG_FILE" ]; then
  password_escaped="$(printf '%s' "$PANEL_PASSWORD" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  cat > "$CONFIG_FILE" <<EOF
{
  "listen": ":${PORT}",
  "panel_password": "${password_escaped}",
  "session_ttl_minutes": 1440,
  "panel_url": "https://gly.xbone.fyi",
  "decrypt_key": "oTVO8JCfmnzCBnLGdX4zXtpLRTJVaVFO",
  "subscription_ua": "FlClash",
  "mihomo_controller": "127.0.0.1:9090",
  "mihomo_secret": "",
  "core_binary": "/usr/local/bin/mihomo",
  "core_config_dir": "${CONFIG_DIR}",
  "core_config_file": "${CONFIG_DIR}/config.yaml",
  "core_geo_dir": "${CONFIG_DIR}",
  "refresh_minutes": 60
}
EOF
  echo ">> 已生成配置 $CONFIG_FILE"
else
  echo ">> 保留已有配置 $CONFIG_FILE"
fi

# 6. 注册服务并启动
if command -v systemctl >/dev/null 2>&1 && [ -d /etc/systemd/system ]; then
  cat > /etc/systemd/system/xbone-panel.service <<EOF
[Unit]
Description=XBONE router web panel
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${INSTALL_BIN} -config ${CONFIG_FILE}
Restart=on-failure
RestartSec=3
User=root

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable --now xbone-panel.service
  echo ">> systemd 服务已启动"
elif [ -d /etc/init.d ]; then
  cat > /etc/init.d/xbone-panel <<EOF
#!/bin/sh /etc/rc.common
START=98
USE_PROCD=1
start_service() {
  procd_open_instance
  procd_set_param command ${INSTALL_BIN} -config ${CONFIG_FILE}
  procd_set_param respawn 3 5 5
  procd_set_param stdout 1
  procd_set_param stderr 1
  procd_close_instance
}
stop_service() { procd_kill_instance xbone-panel; }
EOF
  chmod +x /etc/init.d/xbone-panel
  /etc/init.d/xbone-panel enable
  /etc/init.d/xbone-panel restart
  echo ">> OpenWrt procd 服务已启动"
else
  echo ">> 未识别 init 系统，可手动运行: ${INSTALL_BIN} -config ${CONFIG_FILE}"
fi

# 7. 输出访问地址
ipaddr="$(ip -4 addr show scope global 2>/dev/null | awk '/inet /{print $2; exit}')"
[ -z "${ipaddr:-}" ] && ipaddr="路由器IP"
ipaddr="${ipaddr%/*}"
echo ""
echo "✅ 安装完成"
echo "   访问地址: http://${ipaddr}:${PORT}"
echo "   配置文件: ${CONFIG_FILE}"
echo "   状态查看: systemctl status xbone-panel  或  /etc/init.d/xbone-panel status"
