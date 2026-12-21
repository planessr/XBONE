#!/bin/sh
# XBONE 路由器面板 管理脚本（安装 / 卸载 / 状态 / 日志）
#
# 一键安装（管道运行自动安装）：
#   curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh
# 交互式菜单（下载到本地后运行）：
#   curl -fsSL https://github.com/planessr/XBONE/releases/download/latest/install.sh -o /tmp/xbone-panel.sh
#   sh /tmp/xbone-panel.sh
#
# 命令行直接执行（免菜单）：
#   sh install.sh install                 安装
#   sh install.sh uninstall               卸载（保留配置）
#   sh install.sh uninstall --purge       彻底卸载（删除配置目录）
#   sh install.sh status                  查看运行状态
#   sh install.sh logs                    查看日志
#   sh install.sh -h                      帮助
#
# 安装可选环境变量：PORT=8088 PANEL_PASSWORD=你的口令
set -eu

REPO="planessr/XBONE"
# 面板包下载地址前缀：默认走 GitHub Release；
# 由服务器下发安装时 XBONE_BASE 会被自动设成自己的下载前缀，全程只连自己的域名。
# 默认走自家面板域名的下载镜像：国内路由器直连 GitHub 基本不通，
# 镜像支持固定别名 xbone-panel-linux-<arch>，永远指向服务器上最新的一版。
BASE="${XBONE_BASE:-https://gly.xbone.fyi/app/download}"
GITHUB_BASE="${GITHUB_BASE:-https://github.com/${REPO}/releases/download/latest}"
BIN_NAME="xbone-panel"
SERVICE_NAME="xbone-panel"
INSTALL_BIN="/usr/local/bin/${BIN_NAME}"
CORE_BIN="/usr/local/bin/mihomo"
MIHOMO_VERSION="${MIHOMO_VERSION:-v1.19.34}"
CONFIG_DIR="/etc/xbone-panel"
CONFIG_FILE="${CONFIG_DIR}/panel.json"
CORE_LOG="${CONFIG_DIR}/core.log"
PORT="${PORT:-8088}"
PANEL_PASSWORD="${PANEL_PASSWORD:-}"
# 下载源：默认直连 GitHub（由服务器下发时 XBONE_BASE 指向自己的域名，根本不连 GitHub）。
# 需要加速才设 GITHUB_PROXY；PROXY_FALLBACK 是直连失败后追加尝试的候选前缀。
GITHUB_PROXY="${GITHUB_PROXY:-}"
# 当前构建的提交短哈希；CI 打包时会写入，用于直接拼出带哈希的资产名。
# 为空则运行时去 GitHub 查最新版本。
PANEL_BUILD="${PANEL_BUILD:-}"

# ---------- 基础判断 ----------

is_systemd() {
  command -v systemctl >/dev/null 2>&1 && [ -d /etc/systemd/system ]
}

is_openwrt() {
  [ -d /etc/init.d ]
}

need_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "❌ 该操作需要 root 权限，请用 root 运行（或加 sudo）。"
    return 1
  fi
  return 0
}

# 默认直连 GitHub（服务器/旁路由一般都能直连）；确实需要加速时再显式指定：
#   GITHUB_PROXY=https://某加速前缀 sh install.sh
PROXY_FALLBACK="${PROXY_FALLBACK:-}"

# 用指定前缀拼接 GitHub 地址
proxy_url_with() {
  prefix="$1"; url="$2"
  p="${prefix%/}"
  printf '%s/%s' "$p" "$url"
}

# 兼容旧调用：仅按 GITHUB_PROXY 拼前缀
proxy_url() {
  url="$1"
  case "$GITHUB_PROXY" in
    "") printf '%s' "$url" ;;
    *) proxy_url_with "$GITHUB_PROXY" "$url" ;;
  esac
}

# 面板二进制资产名。
#   - 指定 PANEL_BUILD 时用带哈希的名字（离线/指定版本）
#   - 默认用固定别名 xbone-panel-linux-<arch>，由下载镜像解析成最新构建
#     （脚本可能是几天前下载的，写死哈希会把人钉在旧版本上）
resolve_panel_asset() {
  arch="linux-${goarch}"
  # 指定版本：XBONE_PIN_HASH=<hash>
  if [ -n "${XBONE_PIN_HASH:-}" ]; then
    printf 'xbone-panel-%s-%s' "$XBONE_PIN_HASH" "$arch"
    return 0
  fi
  case "$BASE" in
    *github.com*|"")
      # 直连 GitHub 时才需要用哈希名
      if [ -n "$PANEL_BUILD" ]; then
        printf 'xbone-panel-%s-%s' "$PANEL_BUILD" "$arch"
        return 0
      fi
      resolve_panel_asset_github
      return 0
      ;;
    *)
      # 自家镜像：固定别名最稳，跟脚本里写死的构建哈希无关，
      # 否则脚本一旧就会把人钉在旧版本上。
      printf 'xbone-panel-%s' "$arch"
      return 0
      ;;
  esac
}

# 直接问 GitHub 要带哈希的真实资产名（镜像不可用时的兜底）
resolve_panel_asset_github() {
  arch="linux-${goarch}"
  api="https://api.github.com/repos/${REPO}/releases/tags/latest"
  json="$(mktemp)"
  got=""
  for u in $(candidate_urls "$api"); do
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL --connect-timeout 8 --retry 1 -o "$json" "$u" 2>/dev/null && [ -s "$json" ] && { got=1; break; }
    elif command -v wget >/dev/null 2>&1; then
      wget -q -T 8 -O "$json" "$u" 2>/dev/null && [ -s "$json" ] && { got=1; break; }
    fi
  done
  name=""
  if [ -n "$got" ]; then
    # release 里同时留着几次构建，GitHub 的 assets 按名称排序，
    # 取第一个匹配项会拿到旧版本；这里按 updated_at 取最新的一条。
    name="$(tr -d ' \n' < "$json" \
      | sed 's/},{/}\n{/g' \
      | grep "xbone-panel-[0-9a-fA-F]\{6,40\}-${arch}\"" \
      | sed -n 's/.*"name":"\(xbone[^"]*\)".*"updated_at":"\([^"]*\)".*/\2 \1/p' \
      | sort -r | head -1 | cut -d' ' -f2)"
  fi
  rm -f "$json"
  printf '%s' "$name"
}

# 输出下载候选地址：直连 GitHub 优先（每行一个），再追加显式配置的加速源。
# GITHUB_PROXY 只走指定前缀；PROXY_FALLBACK 为空时就是纯直连。
candidate_urls() {
  url="$1"
  if [ -n "$GITHUB_PROXY" ]; then
    proxy_url_with "$GITHUB_PROXY" "$url"; echo
    return
  fi
  printf '%s\n' "$url"
  for p in $PROXY_FALLBACK; do
    proxy_url_with "$p" "$url"; echo
  done
}

# GitHub Release 原始地址（GITHUB_BASE 在文件顶部定义，这里沿用同名变量）

# 尝试单个地址，成功返回 0
try_url() {
  _u="$1"; _o="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fSL --connect-timeout 8 --retry 1 -o "$_o" "$_u"
  elif command -v wget >/dev/null 2>&1; then
    wget --timeout=8 -O "$_o" "$_u"
  else
    echo "❌ 需要 curl 或 wget。"
    return 1
  fi
}

# 下载文件到 $2，依次尝试候选源；服务器没有该文件时自动回退 GitHub 同名资产。
download_file() {
  url="$1"; out="$2"
  first=1
  for u in $(candidate_urls "$url"); do
    if [ "$first" -eq 1 ]; then first=0; else echo ">> 切换下载源重试"; fi
    echo ">> 下载: $u"
    if try_url "$u" "$out"; then return 0; fi
  done
  # 走的是自己的服务器（镜像还没同步到这一版）→ 回退 GitHub 上的同名资产
  name="$(basename "$url")"
  case "$url" in
    *github.com*) ;;
    *)
      gh_url="${GITHUB_BASE}/${name}"
      echo ">> 服务器上没有这个包，回退 GitHub: $gh_url"
      for u in $(candidate_urls "$gh_url"); do
        echo ">> 下载: $u"
        if try_url "$u" "$out"; then return 0; fi
      done
      ;;
  esac
  echo "❌ 所有下载源均失败，请检查网络后重试"
  return 1
}

# 从配置读取监听端口，读不到则回退默认
read_port() {
  p=""
  if [ -f "$CONFIG_FILE" ]; then
    p="$(sed -n 's/.*"listen"[^0-9]*\([0-9]\+\).*/\1/p' "$CONFIG_FILE" | head -1)"
  fi
  [ -n "$p" ] && { echo "$p"; return; }
  echo "$PORT"
}

usage() {
  cat <<'EOF'
XBONE 路由器面板 管理脚本

用法：
  sh install.sh                  进入交互菜单
  sh install.sh install          安装面板
  sh install.sh update           更新面板（保留配置/内核/Geo，失败自动回滚）
  sh install.sh uninstall         卸载面板（保留配置目录）
  sh install.sh uninstall --purge 彻底卸载（连配置目录一起删除）
  sh install.sh status           查看运行状态
  sh install.sh logs            查看日志
  sh install.sh core            安装/修复 mihomo 内核
  sh install.sh -h               显示本帮助

安装可选环境变量：
  PORT=8088 PANEL_PASSWORD=口令 sh install.sh install
  SKIP_CORE=1            跳过 mihomo 内核自动安装
  MIHOMO_VERSION=v1.19.34  指定内核版本
  GITHUB_PROXY=https://某加速前缀  强制指定单一加速前缀
  PROXY_FALLBACK="前缀1 前缀2"      直连失败后再试的加速候选（默认空=纯直连）
EOF
}

do_install_core() {
  need_root || return 1
  detect_arch || return 1
  install_core
  install_geo
}

# ---------- 安装 ----------

# 探测架构，结果写入 goarch
detect_arch() {
  arch="$(uname -m)"
  case "$arch" in
    x86_64|amd64)  goarch="amd64" ;;
    aarch64|arm64) goarch="arm64" ;;
    armv7l|armv7)  goarch="armv7" ;;
    *) echo "❌ 不支持的架构: $arch"; return 1 ;;
  esac
}

# 下载并安装 mihomo 内核；goarch 由 detect_arch 探测。SKIP_CORE=1 可跳过。
install_core() {
  if [ "${SKIP_CORE:-0}" = "1" ]; then
    echo ">> 跳过内核安装（SKIP_CORE=1）"
    return 0
  fi
  if [ -x "$CORE_BIN" ]; then
    echo ">> 内核已存在: $CORE_BIN（如需更换请先删除）"
    return 0
  fi
  core_asset="mihomo-linux-${goarch}-${MIHOMO_VERSION}.gz"
  core_raw="https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_VERSION}/${core_asset}"
  echo ">> 下载内核 ${core_asset}"
  gz="$(mktemp).gz"
  download_file "$core_raw" "$gz" || { echo "❌ 内核下载失败，请检查网络后重试"; rm -f "$gz"; return 1; }
  mkdir -p "$(dirname "$CORE_BIN")"
  if command -v gzip >/dev/null 2>&1; then
    gzip -dc "$gz" > "$CORE_BIN"
  elif command -v gunzip >/dev/null 2>&1; then
    gunzip -c "$gz" > "$CORE_BIN"
  else
    echo "❌ 缺少 gzip 解压工具。"; rm -f "$gz" "$CORE_BIN"; return 1
  fi
  rm -f "$gz"
  chmod 0755 "$CORE_BIN"
  if "$CORE_BIN" -v >/dev/null 2>&1; then
    echo ">> 内核已安装: $CORE_BIN"
  else
    echo "⚠️  内核二进制校验未通过，请确认架构 ${goarch} 与路由器匹配"
  fi
}

# 下载 GeoIP / GeoSite 数据库到配置目录；已存在且非空则跳过。
# 内核 GEOIP 规则强依赖 geoip.metadb，缺失时会联网下载，直连 GitHub 容易超时 fatal。
install_geo() {
  mkdir -p "$CONFIG_DIR"
  geo_base="https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest"
  if [ ! -s "${CONFIG_DIR}/geoip.metadb" ]; then
    echo ">> 下载 GeoIP 数据库 geoip.metadb"
    download_file "${geo_base}/geoip.metadb" "${CONFIG_DIR}/geoip.metadb" || \
      echo "⚠️  geoip.metadb 下载失败，内核启动时可能再次尝试联网下载"
  else
    echo ">> GeoIP 数据库已存在: ${CONFIG_DIR}/geoip.metadb"
  fi
  if [ ! -s "${CONFIG_DIR}/geosite.dat" ]; then
    echo ">> 下载 GeoSite 数据库 geosite.dat"
    download_file "${geo_base}/geosite.dat" "${CONFIG_DIR}/geosite.dat" || \
      echo "⚠️  geosite.dat 下载失败，规则匹配可能不完整"
  else
    echo ">> GeoSite 数据库已存在: ${CONFIG_DIR}/geosite.dat"
  fi
}

do_install() {
  need_root || return 1

  # 1. 架构探测
  # 默认总是取线上最新构建：脚本本身可能是几天前下载的，写死的 PANEL_BUILD
  # 会把用户钉在旧版本上。需要指定版本时用 PANEL_BUILD=<hash> 覆盖。
  detect_arch || return 1
  asset="$(PANEL_BUILD= resolve_panel_asset)"
  echo ">> 架构 $arch -> $asset"

  # 2. 下载对应二进制
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  if ! download_file "${BASE}/${asset}" "$tmp"; then
    echo ">> 镜像不可用，改为直接查 GitHub 最新构建"
    gh="$(fallback_github_asset)"
    if [ -z "$gh" ]; then
      echo "❌ 查不到可用版本"
      return 1
    fi
    echo ">> 改用 $gh"
    download_file "${GITHUB_BASE}/${gh}" "$tmp" || return 1
  fi

  # 3. 安装二进制
  mkdir -p "$(dirname "$INSTALL_BIN")"
  cp "$tmp" "$INSTALL_BIN"
  chmod 0755 "$INSTALL_BIN"
  echo ">> 已安装到 $INSTALL_BIN"

  # 3.5 下载安装 mihomo 内核与 Geo 数据库
  install_core
  install_geo

  # 4. 生成配置（已有配置则保留）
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
  "subscription_ua": "clash-verge",
  "mihomo_controller": "127.0.0.1:9090",
  "mihomo_secret": "",
  "core_binary": "/usr/local/bin/mihomo",
  "core_config_dir": "${CONFIG_DIR}",
  "core_config_file": "${CONFIG_DIR}/config.yaml",
  "core_geo_dir": "${CONFIG_DIR}",
  "refresh_minutes": 60,
  "mixed_port": 7890,
  "allow_lan": true,
  "mode": "rule",
  "enable_tun": false,
  "dns_enabled": true,
  "dns_nameservers": ["223.5.5.5", "119.29.29.29"]
}
EOF
    echo ">> 已生成配置 $CONFIG_FILE"
  else
    echo ">> 保留已有配置 $CONFIG_FILE"
  fi

  # 5. 注册服务并启动
  if is_systemd; then
    cat > /etc/systemd/system/${SERVICE_NAME}.service <<EOF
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
    systemctl enable --now ${SERVICE_NAME}.service
    echo ">> systemd 服务已启动"
  elif is_openwrt; then
    cat > /etc/init.d/${SERVICE_NAME} <<EOF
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
stop_service() {
  # 停止面板时一并收尾内核子进程，避免残留 mihomo 占用 7890/9090。
  killall mihomo 2>/dev/null || true
}
EOF
    chmod +x /etc/init.d/${SERVICE_NAME}
    /etc/init.d/${SERVICE_NAME} enable
    /etc/init.d/${SERVICE_NAME} restart
    echo ">> OpenWrt procd 服务已启动"
  else
    echo ">> 未识别 init 系统，可手动运行: ${INSTALL_BIN} -config ${CONFIG_FILE}"
  fi

  # 6. 输出访问地址
  ipaddr="$(ip -4 addr show scope global 2>/dev/null | awk '/inet /{print $2; exit}')"
  [ -z "${ipaddr:-}" ] && ipaddr="路由器IP"
  ipaddr="${ipaddr%/*}"
  port="$(read_port)"
  echo ""
  echo "✅ 安装完成"
  echo "   访问地址: http://${ipaddr}:${port}"
  echo "   配置文件: ${CONFIG_FILE}"
}

# ---------- 更新 ----------

# 下载最新面板二进制替换现有版本；保留配置目录、内核与 Geo 库，不覆盖已有设置。
# 镜像下载失败时，再按 GitHub 上的真实带哈希名兜底
fallback_github_asset() {
  gh="$(resolve_panel_asset_github)"
  if [ -n "$gh" ]; then
    printf '%s' "$gh"
  fi
}

do_update() {
  need_root || return 1
  detect_arch || return 1
  # 始终以线上最新为准，脚本自身写死的 PANEL_BUILD 只作为离线兜底
  asset="$(PANEL_BUILD= resolve_panel_asset)"

  if [ ! -x "$INSTALL_BIN" ]; then
    echo ">> 未检测到已安装面板，转为全新安装"
    do_install
    return $?
  fi

  echo ">> 架构 $arch -> $asset"
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  if ! download_file "${BASE}/${asset}" "$tmp"; then
    echo ">> 镜像不可用，改为直接查 GitHub 最新构建"
    gh="$(fallback_github_asset)"
    if [ -z "$gh" ]; then
      echo "❌ 查不到可用版本，现有版本未改动"
      return 1
    fi
    echo ">> 改用 $gh"
    download_file "${GITHUB_BASE}/${gh}" "$tmp" || { echo "❌ 面板下载失败，现有版本未改动"; return 1; }
  fi

  # 校验文件大小：GitHub 错误页面通常只有几十 KB，正常面板二进制 > 500KB。
  size="$(wc -c < "$tmp" | tr -d ' ')"
  if [ "${size:-0}" -lt 500000 ]; then
    echo "❌ 下载文件异常（仅 ${size} 字节，疑似错误页面），已放弃更新"
    rm -f "$tmp"
    return 1
  fi

  echo ">> 停止面板服务"
  if is_systemd; then
    systemctl stop ${SERVICE_NAME}.service 2>/dev/null || true
  elif is_openwrt; then
    /etc/init.d/${SERVICE_NAME} stop 2>/dev/null || true
  fi
  pkill -f "$INSTALL_BIN" 2>/dev/null || true
  sleep 1

  # 备份旧版本，启动失败时自动回滚。
  bak="${INSTALL_BIN}.bak"
  cp "$INSTALL_BIN" "$bak" 2>/dev/null || true

  echo ">> 替换二进制（新版本 ${size} 字节）"
  cp "$tmp" "$INSTALL_BIN"
  chmod 0755 "$INSTALL_BIN"
  rm -f "$tmp"

  echo ">> 启动面板服务"
  if is_systemd; then
    systemctl enable --now ${SERVICE_NAME}.service 2>/dev/null || systemctl start ${SERVICE_NAME}.service 2>/dev/null || true
  elif is_openwrt; then
    /etc/init.d/${SERVICE_NAME} restart 2>/dev/null || true
  else
    echo ">> 未识别 init 系统，请手动重启: ${INSTALL_BIN} -config ${CONFIG_FILE}"
  fi

  # 等待进程拉起，未起来则回滚旧版本。
  sleep 3
  if proc_running; then
    port="$(read_port)"
    ipaddr="$(ip -4 addr show scope global 2>/dev/null | awk '/inet /{print $2; exit}')"
    [ -z "${ipaddr:-}" ] && ipaddr="路由器IP"
    ipaddr="${ipaddr%/*}"
    echo ""
    echo "✅ 更新完成，面板已重启"
    echo "   访问地址: http://${ipaddr}:${port}"
    echo "   配置目录: ${CONFIG_DIR}（已保留，未改动）"
    echo "   旧版本备份: ${bak}"
  else
    echo "⚠️  新版本未能启动，正在回滚到旧版本..."
    cp "$bak" "$INSTALL_BIN"
    chmod 0755 "$INSTALL_BIN"
    if is_systemd; then
      systemctl start ${SERVICE_NAME}.service 2>/dev/null || true
    elif is_openwrt; then
      /etc/init.d/${SERVICE_NAME} restart 2>/dev/null || true
    fi
    echo "❌ 回滚完成，请查看日志排查: sh $0 logs"
    return 1
  fi
}

# ---------- 卸载 ----------

do_uninstall() {
  purge="${1:-0}"
  need_root || return 1

  echo ">> 停止并禁用面板服务"
  if is_systemd && [ -f /etc/systemd/system/${SERVICE_NAME}.service ]; then
    systemctl stop ${SERVICE_NAME}.service 2>/dev/null || true
    systemctl disable ${SERVICE_NAME}.service 2>/dev/null || true
    rm -f /etc/systemd/system/${SERVICE_NAME}.service
    systemctl daemon-reload 2>/dev/null || true
  fi
  if [ -f /etc/init.d/${SERVICE_NAME} ]; then
    /etc/init.d/${SERVICE_NAME} disable 2>/dev/null || true
    /etc/init.d/${SERVICE_NAME} stop 2>/dev/null || true
    rm -f /etc/init.d/${SERVICE_NAME}
  fi

  # 兜底：杀掉可能残留的面板进程
  pkill -f "$INSTALL_BIN" 2>/dev/null || true

  echo ">> 删除二进制 ${INSTALL_BIN}"
  rm -f "$INSTALL_BIN"

  if [ "$purge" = "1" ]; then
    echo ">> 彻底删除配置目录 ${CONFIG_DIR}"
    rm -rf "$CONFIG_DIR"
  else
    echo ">> 保留配置目录 ${CONFIG_DIR}（需要一并删除请选「彻底卸载」）"
  fi

  echo "✅ 卸载完成"
}

# ---------- 状态 ----------

proc_running() {
  ps w 2>/dev/null | grep -v grep | grep -q "$INSTALL_BIN"
}

do_status() {
  port="$(read_port)"
  echo "===== XBONE 面板运行状态 ====="
  echo "二进制: ${INSTALL_BIN}"
  echo "配置文件: ${CONFIG_FILE}"
  echo "监听端口: ${port}"
  echo ""

  # 服务状态
  if is_systemd; then
    echo "[服务] systemd"
    if [ -f /etc/systemd/system/${SERVICE_NAME}.service ]; then
      systemctl is-active ${SERVICE_NAME}.service 2>/dev/null | sed 's/^/  active: /' || true
      systemctl status ${SERVICE_NAME}.service --no-pager 2>/dev/null | head -5 || true
    else
      echo "  未安装 systemd 服务文件"
    fi
  elif is_openwrt; then
    echo "[服务] OpenWrt procd"
    if [ -f /etc/init.d/${SERVICE_NAME} ]; then
      /etc/init.d/${SERVICE_NAME} status 2>/dev/null || true
    else
      echo "  未安装 init.d 服务文件"
    fi
  else
    echo "[服务] 未识别 init 系统"
  fi
  echo ""

  # 进程
  echo "[进程]"
  if proc_running; then
    echo "  ✅ 面板进程正在运行"
    ps w 2>/dev/null | grep -v grep | grep "$INSTALL_BIN" || true
  else
    echo "  ❌ 面板进程未运行"
  fi
  echo ""

  # 端口监听
  echo "[端口 :${port}]"
  if command -v netstat >/dev/null 2>&1; then
    if netstat -tlnp 2>/dev/null | grep -q ":${port} "; then
      echo "  ✅ 端口 ${port} 处于监听"
      netstat -tlnp 2>/dev/null | grep ":${port} " || true
    else
      echo "  ❌ 端口 ${port} 未监听"
    fi
  elif command -v ss >/dev/null 2>&1; then
    if ss -tlnp 2>/dev/null | grep -q ":${port} "; then
      echo "  ✅ 端口 ${port} 处于监听"
      ss -tlnp 2>/dev/null | grep ":${port} " || true
    else
      echo "  ❌ 端口 ${port} 未监听"
    fi
  else
    echo "  （无 netstat/ss，无法检测端口）"
  fi
  echo ""

  # 内核
  echo "[内核 mihomo]"
  if [ -x "$CORE_BIN" ]; then
    echo "  ✅ 内核二进制: $CORE_BIN"
  else
    echo "  ❌ 内核二进制未安装: $CORE_BIN"
  fi
  if ps w 2>/dev/null | grep -v grep | grep -q "$CORE_BIN"; then
    echo "  ✅ 内核进程正在运行"
  else
    echo "  ❌ 内核进程未运行"
  fi
  echo ""

  # 健康自检
  echo "[健康自检]"
  body=""
  if command -v curl >/dev/null 2>&1; then
    body="$(curl -s -m 3 "http://127.0.0.1:${port}/api/health" || true)"
  elif command -v wget >/dev/null 2>&1; then
    body="$(wget -qO- -T 3 "http://127.0.0.1:${port}/api/health" || true)"
  fi
  if [ -n "$body" ]; then
    echo "$body"
  else
    echo "  （无法连接面板接口，可能进程未启动或端口不对）"
  fi
}

# ---------- 日志 ----------

do_logs() {
  echo "===== 内核日志（${CORE_LOG}，最近 80 行）====="
  if [ -f "$CORE_LOG" ]; then
    tail -n 80 "$CORE_LOG"
  else
    echo "（暂无内核日志）"
  fi
  echo ""
  echo "===== 面板服务日志（最近 80 行）====="
  if is_systemd; then
    journalctl -u ${SERVICE_NAME} -n 80 --no-pager 2>/dev/null || echo "（无 journalctl 记录）"
  elif is_openwrt; then
    logread 2>/dev/null | grep -i "${BIN_NAME}" | tail -n 80 || echo "（logread 中暂无面板记录）"
  else
    echo "（前台运行时，日志直接打印在当前终端）"
  fi
}

# ---------- 交互菜单 ----------

menu() {
  while true; do
    clear 2>/dev/null || echo ""
    echo "=========================================="
    echo "      XBONE 路由器面板 管理菜单"
    echo "=========================================="
    echo "  1) 安装面板"
    echo "  2) 更新面板"
    echo "  3) 卸载面板（保留配置）"
    echo "  4) 彻底卸载（删除配置目录）"
    echo "  5) 查看运行状态"
    echo "  6) 查看日志"
    echo "  7) 安装/修复内核"
    echo "  0) 退出"
    echo "------------------------------------------"
    printf "请选择 [0-7]: "
    read opt < /dev/tty || { echo ""; break; }
    case "$opt" in
      1) echo ""; do_install ;;
      2) echo ""; do_update ;;
      3) echo ""; do_uninstall 0 ;;
      4) echo ""; do_uninstall 1 ;;
      5) echo ""; do_status ;;
      6) echo ""; do_logs ;;
      7) echo ""; do_install_core ;;
      0) echo "再见"; exit 0 ;;
      *) echo "❌ 无效选择，请输入 0-7" ;;
    esac
    echo ""
    printf "按回车返回菜单..."; read _ < /dev/tty || true
  done
}

# ---------- 入口 ----------

ACTION=""
PURGE=0
for arg in "$@"; do
  case "$arg" in
    install)   ACTION="install" ;;
    update)    ACTION="update" ;;
    uninstall) ACTION="uninstall" ;;
    status)    ACTION="status" ;;
    logs)      ACTION="logs" ;;
    core)      ACTION="core" ;;
    --purge)   PURGE=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "未知选项: $arg"; usage; exit 1 ;;
  esac
done

case "$ACTION" in
  install)   need_root; do_install ;;
  update)    need_root; do_update ;;
  uninstall) need_root; do_uninstall "$PURGE" ;;
  status)    do_status ;;
  logs)      do_logs ;;
  core)      need_root; do_install_core ;;
  "")
    # 能访问终端（/dev/tty）就进入交互菜单；纯后台/无终端环境才直接完整安装。
    if [ -c /dev/tty ]; then
      menu
    else
      echo ">> 无终端环境，自动执行完整安装"
      need_root; do_install
    fi
    ;;
esac
