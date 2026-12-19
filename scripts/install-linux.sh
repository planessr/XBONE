#!/bin/sh
# XBONE Linux 桌面端 管理脚本（安装 / 卸载 / 状态）
#
# 一键安装（管道运行）：
#   curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install-linux.sh | sh
#
# 下载到本地再运行（推荐，能看清脚本内容）：
#   curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install-linux.sh -o /tmp/xbone-install.sh
#   less /tmp/xbone-install.sh      # 先看一遍
#   sh /tmp/xbone-install.sh        # 安装
#
# 命令行：
#   sh install-linux.sh install        安装（默认）
#   sh install-linux.sh uninstall      卸载
#   sh install-linux.sh status         查看安装状态
#   sh install-linux.sh -h             帮助
#
# 可选环境变量：
#   METHOD=deb        强制用 deb 安装（需要 apt/dpkg）
#   METHOD=appimage   强制用 AppImage（免安装包，任何发行版都能用）
#   METHOD=auto       默认：有 apt 用 deb，否则 AppImage
#   GITHUB_PROXY=...  指定下载加速前缀，设成空字符串则直连 GitHub
set -eu

REPO="planessr/XBONE"
API="https://api.github.com/repos/${REPO}/releases/tags/latest"
BASE="https://github.com/${REPO}/releases/download/latest"
METHOD="${METHOD:-auto}"
GITHUB_PROXY="${GITHUB_PROXY-https://gh-proxy.com}"
APP_DIR="/opt/xbone"
APP_BIN="${APP_DIR}/XBONE.AppImage"
LINK_BIN="/usr/local/bin/xbone"
DESKTOP_FILE="/usr/share/applications/xbone.desktop"
USER_PREFIX="${HOME}/.local"

say() { printf '%s\n' "$*"; }
die() { printf '❌ %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,24p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' || true
  exit 0
}

need_root() {
  if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
    return 0
  fi
  if command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
    say "ℹ 安装到系统目录需要提权，下面会提示输入 sudo 密码。"
    return 0
  fi
  say "⚠ 当前不是 root 且没有 sudo，改用用户目录安装（免提权）。"
  APP_DIR="${USER_PREFIX}/share/xbone"
  APP_BIN="${APP_DIR}/XBONE.AppImage"
  LINK_BIN="${USER_PREFIX}/bin/xbone"
  DESKTOP_FILE="${USER_PREFIX}/share/applications/xbone.desktop"
  SUDO=""
}

check_arch() {
  m="$(uname -m)"
  case "$m" in
    x86_64|amd64) ;;
    aarch64|arm64)
      die "Flutter 官方没有 Linux arm64 引擎，桌面端只提供 amd64。ARM 设备（路由器 / 开发板）请用软路由面板版：
  curl -fsSL https://gh-proxy.com/https://github.com/planessr/XBONE/releases/download/latest/install.sh | sh"
      ;;
    *) die "不支持的架构：$m（目前只有 amd64 / x86_64）" ;;
  esac
}

has_apt() { command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; }

# 输出下载候选地址：加速源 -> 官方直连
candidate_urls() {
  url="$1"
  if [ -n "$GITHUB_PROXY" ]; then
    printf '%s/%s\n' "${GITHUB_PROXY%/}" "$url"
  fi
  printf '%s\n' "$url"
}

download() {
  url="$1"; out="$2"
  old_ifs=$IFS
  IFS='
'
  set -f
  for u in $(candidate_urls "$url"); do
    IFS=$old_ifs
    set +f
    [ -n "$u" ] || continue
    say "↓ 下载：$u"
    if command -v curl >/dev/null 2>&1; then
      curl -fL --retry 3 --connect-timeout 15 -o "$out" "$u" && return 0
    elif command -v wget >/dev/null 2>&1; then
      wget -O "$out" "$u" && return 0
    else
      die "系统里没有 curl 也没有 wget，请先安装其中一个。"
    fi
    say "  该源失败，换下一个…"
  done
  IFS=$old_ifs
  set +f
  return 1
}

# 从 Release 页面 / API 里取匹配后缀的文件名（版本号会变，不能写死）
pick_asset() {
  suffix="$1"
  body=""
  if command -v curl >/dev/null 2>&1; then
    body="$(curl -fsSL --connect-timeout 15 "$API" 2>/dev/null || true)"
  elif command -v wget >/dev/null 2>&1; then
    body="$(wget -qO- --timeout=15 "$API" 2>/dev/null || true)"
  fi
  asset="$(printf '%s' "$body" \
    | tr ',' '\n' \
    | grep '"browser_download_url"' \
    | sed 's/.*"browser_download_url": *"//; s/"$//' \
    | grep -E "${suffix}\$" \
    | head -n 1)"

  # API 限流 / 被墙时，退回抓 Release 页面上的资源链接（不消耗 API 配额）
  if [ -z "$asset" ]; then
    page="https://github.com/${REPO}/releases/expanded_assets/latest"
    if command -v curl >/dev/null 2>&1; then
      html="$(curl -fsSL --connect-timeout 15 "$page" 2>/dev/null || true)"
    elif command -v wget >/dev/null 2>&1; then
      html="$(wget -qO- --timeout=15 "$page" 2>/dev/null || true)"
    else
      html=""
    fi
    asset="$(printf '%s' "$html" \
      | grep -o 'releases/download/latest/[^"<]*' \
      | sort -u \
      | grep -E "${suffix}\$" \
      | head -n 1)"
    [ -n "$asset" ] && asset="https://github.com/${REPO}/${asset}" || true
  fi

  [ -n "$asset" ] || return 1
  printf '%s' "$asset"
}

install_deb() {
  asset="$(pick_asset 'linux-amd64\.deb')" || die "拿不到 deb 文件名（可能触发了 GitHub API 限流），请稍后重试或手动下载 deb。"
  name="$(basename "$asset")"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  download "$asset" "$tmp/$name" || die "下载失败：$name"
  say "📦 安装 $name"
  if has_apt; then
    $SUDO apt-get install -y "$tmp/$name"
  else
    $SUDO dpkg -i "$tmp/$name" || $SUDO apt-get -f install -y
  fi
}

install_appimage() {
  asset="$(pick_asset 'linux-amd64\.AppImage')" || die "拿不到 AppImage 文件名（可能触发了 GitHub API 限流），请稍后重试或手动下载 AppImage。"
  name="$(basename "$asset")"
  $SUDO mkdir -p "$APP_DIR"
  download "$asset" "/tmp/$name" || die "下载失败：$name"
  $SUDO mv -f "/tmp/$name" "$APP_BIN"
  $SUDO chmod +x "$APP_BIN"
  $SUDO mkdir -p "$(dirname "$LINK_BIN")"
  $SUDO ln -sf "$APP_BIN" "$LINK_BIN"
  mkdir -p "$(dirname "$DESKTOP_FILE")" 2>/dev/null || $SUDO mkdir -p "$(dirname "$DESKTOP_FILE")"
  tmpdesk="/tmp/xbone.desktop"
  cat > "$tmpdesk" <<EOF
[Desktop Entry]
Type=Application
Name=XBONE
Comment=XBONE 代理客户端
Exec=${APP_BIN}
Icon=${APP_BIN}
Terminal=false
Categories=Network;Utility;
EOF
  $SUDO cp "$tmpdesk" "$DESKTOP_FILE" 2>/dev/null || cp "$tmpdesk" "$DESKTOP_FILE"
  rm -f "$tmpdesk"
  say "ℹ 已安装到 $APP_BIN，命令：xbone"
}

cmd_install() {
  check_arch
  need_root
  case "$METHOD" in
    deb) install_deb ;;
    appimage) install_appimage ;;
    auto)
      if has_apt; then install_deb; else install_appimage; fi
      ;;
    *) die "METHOD 只能是 auto / deb / appimage" ;;
  esac
  say ""
  say "✅ 安装完成。在应用菜单里找 XBONE，或终端执行：xbone"
}

cmd_uninstall() {
  need_root
  for pkg in xbone flclash; do
    if has_apt && dpkg -s "$pkg" >/dev/null 2>&1; then
      say "🗑 卸载 deb 包：$pkg"
      $SUDO apt-get remove -y "$pkg" || $SUDO dpkg -r "$pkg"
    fi
  done
  if [ -f "$APP_BIN" ]; then
    say "🗑 删除 AppImage 安装"
    $SUDO rm -rf "$APP_DIR" "$LINK_BIN" "$DESKTOP_FILE"
  fi
  say "✅ 已卸载（用户配置目录 ~/.local/share/com.follow.clash 保留，需要彻底清理可手动删除）"
}

cmd_status() {
  say "系统架构：$(uname -m)"
  say "安装方式：$METHOD"
  for pkg in xbone flclash; do
    if has_apt && dpkg -s "$pkg" >/dev/null 2>&1; then
      say "deb 包：$pkg $(dpkg -s "$pkg" | grep -i '^Version' | cut -d' ' -f2 || true)"
    fi
  done
  if [ -f "$APP_BIN" ]; then
    say "AppImage：$APP_BIN（$(du -h "$APP_BIN" | cut -f1)）"
  fi
  if command -v xbone >/dev/null 2>&1; then
    say "命令：$(command -v xbone)"
  elif command -v flclash >/dev/null 2>&1; then
    say "命令：$(command -v flclash)"
  else
    say "未检测到已安装的 XBONE"
  fi
}

case "${1:-install}" in
  install) cmd_install ;;
  uninstall) cmd_uninstall ;;
  status) cmd_status ;;
  -h|--help|help) usage ;;
  *) die "未知参数：$1（可用：install / uninstall / status / -h）" ;;
esac
