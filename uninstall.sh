#!/system/bin/sh
# uninstall.sh —— 模块卸载时执行
# 还原 service / action 改过的一切，不留残留，并停掉状态更新进程。

MODDIR=${0%/*}
. "$MODDIR/lib.sh"

LOG=/data/local/tmp/adb_autoboot_ksu_uninstall.log
exec >>"$LOG" 2>&1
echo "==== $(date) 卸载还原 ===="

# 停掉状态更新进程
if [ -f /data/local/tmp/adb_autoboot_ksu_status.lock ]; then
  PID=$(cat /data/local/tmp/adb_autoboot_ksu_status.lock 2>/dev/null)
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
  rm -f /data/local/tmp/adb_autoboot_ksu_status.lock
fi
pkill -f adb_autoboot_ksu/status_updater.sh 2>/dev/null

setprop service.adb.tcp.port -1
restore_port_persist
restore_usb_persist

# 临时会话里改过的运行时 usb 配置也还原
if [ -f "$TEMPB" ]; then
  _sys=$(get_temp sys.usb.config)
  [ -n "$_sys" ] && setprop sys.usb.config "$_sys" 2>/dev/null
  rm -f "$TEMPB"
fi

restart_adbd

echo "还原后: port=$(getprop persist.adb.tcp.port) usb=$(getprop persist.sys.usb.config)"
if port_listening; then
  echo "5555 端口: 仍在监听"
else
  echo "5555 端口: 已关闭"
fi
echo "==== 完成 ===="
