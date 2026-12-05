#!/bin/sh
# 把已编译的 xbone-panel 二进制打成 OpenWrt / iStoreOS 可安装的 .ipk 包。
# 用法:
#   scripts/build-ipk.sh <binary> <arch> <version> <out_dir>
# 产物: <out_dir>/xbone-panel_<version>_<arch>.ipk
#
# ipk 为 ar 归档，内含：
#   debian-binary     固定 "2.0"
#   control.tar.gz    包元信息 control + postinst（注册 procd 服务）
#   data.tar.gz       文件系统内容（/usr/local/bin/xbone-panel）
set -eu

BIN="${1:?缺少二进制路径}"
ARCH="${2:?缺少架构名，如 amd64/arm64/armv7}"
VERSION="${3:?缺少版本号}"
OUT="${4:?缺少输出目录}"

[ -f "$BIN" ] || { echo "二进制不存在: $BIN" >&2; exit 1; }

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

mkdir -p "$stage/data/usr/local/bin" "$stage/control"

# ---- data 归档：面板二进制 ----
cp "$BIN" "$stage/data/usr/local/bin/xbone-panel"
chmod 0755 "$stage/data/usr/local/bin/xbone-panel"

# ---- control 归档：元信息 ----
cat > "$stage/control/control" <<EOF
Package: xbone-panel
Version: $VERSION
Architecture: $ARCH
Maintainer: planessr
Section: net
Priority: optional
Depends: libc
Description: XBONE router web panel, controls the local mihomo core.
EOF

# postinst：在目标机注册 procd 开机服务（镜像根目录安装时跳过 enable）。
cat > "$stage/control/postinst" <<'EOF'
#!/bin/sh
[ -n "$IPKG_INSTROOT" ] && exit 0
mkdir -p /etc/xbone-panel
cat > /etc/init.d/xbone-panel <<'INIT'
#!/bin/sh /etc/rc.common
START=98
USE_PROCD=1
start_service() {
  procd_open_instance
  procd_set_param command /usr/local/bin/xbone-panel -config /etc/xbone-panel/panel.json
  procd_set_param respawn 3 5 5
  procd_set_param stdout 1
  procd_set_param stderr 1
  procd_close_instance
}
stop_service() { procd_kill_instance xbone-panel; }
INIT
chmod +x /etc/init.d/xbone-panel
/etc/init.d/xbone-panel enable 2>/dev/null || true
EOF
chmod 0755 "$stage/control/postinst"

# ---- 打两个 tar.gz ----
( cd "$stage/data" && tar -czf "$stage/data.tar.gz" . )
( cd "$stage/control" && tar -czf "$stage/control.tar.gz" . )
echo "2.0" > "$stage/debian-binary"

# ---- ar 归档成 ipk ----
mkdir -p "$OUT"
ipk="$OUT/xbone-panel_${VERSION}_${ARCH}.ipk"
ar rcs "$ipk" "$stage/debian-binary" "$stage/control.tar.gz" "$stage/data.tar.gz"

echo ">> 已生成 $ipk"
