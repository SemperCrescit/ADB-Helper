#!/system/bin/sh
# post-fs-data.sh —— 早期阶段，adbd 启动前执行
# 开机自启开着：关闭连接授权校验（ro.adb.secure=0，仅内存，重启即恢复）
# 开机自启关着：把「持久化」设置清理干净，保证本次开机不会自己开 ADB

MODDIR=${0%/*}
. "$MODDIR/lib.sh"

# 尽早启动状态更新进程，让模块描述里的 ADB 状态一开机就对
if [ -f "$MODDIR/boot_status.sh" ]; then
  sh "$MODDIR/boot_status.sh"
fi

LOG=/data/local/tmp/adb_autoboot_ksu.log
exec >>"$LOG" 2>&1
echo "==== $(date) post-fs-data ===="

if autostart_enabled; then
  if apply_nosecure; then
    echo "ro.adb.secure=$(getprop ro.adb.secure)"
  else
    echo "resetprop 未找到，跳过 ro.adb.secure 修改"
  fi
  echo "==== post-fs-data 完成 ===="
  exit 0
fi

# ---- 开机自启已关闭：只清理，不开启 ----
echo "开机自启已关闭，清理持久化设置"

if [ -f "$TEMPB" ]; then
  # 上一次「仅本次开机」开启时如果动过持久化属性，这里还原
  _p=$(get_temp persist.adb.tcp.port)
  [ -n "$_p" ] && setprop persist.adb.tcp.port "$_p"
  _u=$(get_temp persist.sys.usb.config)
  [ -n "$_u" ] && setprop persist.sys.usb.config "$_u"
  rm -f "$TEMPB"
  echo "已按 temp.prop 还原临时会话"
else
  # 旧版本遗留：曾把 persist.adb.tcp.port 写成 5555
  ORIG_P=$(get_orig persist.adb.tcp.port)
  CUR_P=$(getprop persist.adb.tcp.port)
  if [ "$CUR_P" = "5555" ] && [ "$ORIG_P" != "5555" ]; then
    restore_port_persist
    echo "已还原旧版本遗留的 persist.adb.tcp.port=5555"
  fi
  consume_legacy_usb
fi

setprop service.adb.tcp.port -1

echo "清理完成: port=$(getprop persist.adb.tcp.port) usb=$(getprop persist.sys.usb.config)"
echo "==== post-fs-data 完成 ===="

update_desc
