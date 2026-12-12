#!/system/bin/sh
# boot_status.sh —— 启动状态更新进程
# 用锁文件里的「PID + versionCode」判断：
#   同一个 PID 且版本一致 -> 已在跑，直接返回
#   版本变了（覆盖升级）  -> 杀掉旧进程，换新代码跑

MODDIR=${0%/*}
. "$MODDIR/lib.sh"

LOCK=/data/local/tmp/adb_autoboot_ksu_status.lock
VER=$(grep '^versionCode=' "$PROP_FILE" 2>/dev/null | head -n1 | cut -d= -f2)

if [ -f "$LOCK" ]; then
  OLD=$(cat "$LOCK" 2>/dev/null)
  set -- $OLD
  OPID=$1
  OVER=$2
  if [ -n "$OPID" ] && kill -0 "$OPID" 2>/dev/null; then
    if [ -n "$OVER" ] && [ "$OVER" = "$VER" ]; then
      exit 0
    fi
    # 版本不一致：旧进程还在用旧逻辑写描述，换掉
    kill "$OPID" 2>/dev/null
    sleep 1
  fi
  rm -f "$LOCK"
fi

nohup sh "$MODDIR/status_updater.sh" >/dev/null 2>&1 &
exit 0
