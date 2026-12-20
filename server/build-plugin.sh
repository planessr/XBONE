#!/usr/bin/env bash
# 打插件包：版本号只认 Controllers/UpdateController.php 里的 VERSION 常量，
# 自动同步到 config.json 的 version 和「当前版本」字段，再压缩成 XboneUpdate.zip。
#
# 用法： ./build-plugin.sh            # 用 VERSION 常量
#        ./build-plugin.sh 1.6.0      # 先把 VERSION 改成指定版本再打包
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$(pwd)"
CTRL="XboneUpdate/Controllers/UpdateController.php"
CONF="XboneUpdate/config.json"
OUT="$ROOT/../dist_local/plugin/XboneUpdate.zip"

if [ "${1:-}" != "" ]; then
  new="$1"
  perl -0pi -e "s/(public const VERSION = ')[^']*(';)/\${1}${new}\${2}/" "$CTRL"
fi

VER="$(grep -oE "public const VERSION = '[^']+'" "$CTRL" | sed -E "s/.*'([^']+)'/\1/")"
[ -n "$VER" ] || { echo "读不到 VERSION 常量" >&2; exit 1; }

python3 - "$CONF" "$VER" <<'PY'
import json, sys
path, ver = sys.argv[1], sys.argv[2]
d = json.load(open(path))
d['version'] = ver
cfg = d.setdefault('config', {})
show = cfg.setdefault('version_show', {
    'type': 'string',
    'default': ver,
    'label': '当前版本',
    'description': '只读，用来确认装的是哪一版',
})
show['default'] = ver
json.dump(d, open(path, 'w'), ensure_ascii=False, indent=2)
print('config.json 已同步为', ver)
PY

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
(cd XboneUpdate/.. && zip -qr "$OUT" XboneUpdate -x "*.DS_Store")

echo "插件版本: $VER"
echo "产物: $OUT"
md5sum "$OUT"
