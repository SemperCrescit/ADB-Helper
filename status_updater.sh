#!/system/bin/sh
# status_updater.sh —— 后台常驻，只在状态真正变化时刷新 module.prop
# 锁文件格式：<PID> <versionCode>，方便覆盖升级时识别旧进程

MODDIR=${0%/*}
. "$MODDIR/lib.sh"

LOCK=/data/local/tmp/adb_autoboot_ksu_status.lock
VER=$(grep '^versionCode=' "$PROP_FILE" 2>/dev/null | head -n1 | cut -d= -f2)

if [ -f "$LOCK" ]; then
  OLD=$(cat "$LOCK" 2>/dev/null)
  set -- $OLD
  OPID=$1
  OVER=$2
  if [ -n "$OPID" ] && kill -0 "$OPID" 2>/dev/null && [ "$OVER" = "$VER" ]; then
    exit 0
  fi
fi
echo "$$ $VER" > "$LOCK"

sig() {
  if adb_on; then _s=1; else _s=0; fi
  if autostart_enabled; then _a=1; else _a=0; fi
  echo "$_s$_a$(getprop persist.adb.tcp.port)"
}

LAST=""
while true; do
  CUR=$(sig)
  if [ "$CUR" != "$LAST" ]; then
    sh "$MODDIR/update_desc.sh" >/dev/null 2>&1
    LAST="$CUR"
  fi
  sleep 5
done
