#!/usr/bin/env bash
# build.sh —— 打包 KernelSU / Magisk 模块 zip
# 用法：sh build.sh   产物在 dist/

set -e
cd "$(dirname "$0")"

NAME=$(grep '^name=' module.prop | head -n1 | cut -d= -f2-)
VER=$(grep '^version=' module.prop | head -n1 | cut -d= -f2-)
OUT="dist/ADB-Helper-${VER}.zip"

mkdir -p dist
rm -f "$OUT"

# 只打包模块需要的东西
FILES="module.prop $(ls *.sh | grep -v '^build.sh$') webroot"

if command -v zip >/dev/null 2>&1; then
  zip -r -q "$OUT" $FILES
else
  python3 - "$OUT" $FILES <<'PY'
import sys, os, zipfile
out, items = sys.argv[1], sys.argv[2:]
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for it in items:
        if os.path.isdir(it):
            for root, _, fs in os.walk(it):
                for f in sorted(fs):
                    p = os.path.join(root, f)
                    zi = zipfile.ZipInfo(os.path.relpath(p, '.'))
                    zi.external_attr = (0o100755 if f.endswith('.sh') else 0o100644) << 16
                    zi.compress_type = zipfile.ZIP_DEFLATED
                    z.writestr(zi, open(p, 'rb').read())
        else:
            zi = zipfile.ZipInfo(it)
            zi.external_attr = (0o100755 if it.endswith('.sh') else 0o100644) << 16
            zi.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(zi, open(it, 'rb').read())
PY
fi

echo "OK: $OUT ($(du -h "$OUT" | cut -f1))  [$NAME]"
