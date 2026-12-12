#!/system/bin/sh
# action_on.sh —— 立即开启 ADB
#   开机自启开启：写持久化属性，重启后仍会开启
#   开机自启关闭：只做本次开机有效，不动持久化属性，重启自动关闭

MODDIR=${0%/*}
. "$MODDIR/lib.sh"
rm -f "$MODDIR/disable"

if autostart_enabled; then
  MODE=persist
else
  MODE=temp
fi

if [ "$MODE" = "persist" ]; then
  echo "== 开启 ADB（重启后保持） =="
else
  echo "== 开启 ADB（仅本次开机） =="
fi

if [ "$MODE" = "persist" ]; then
  rm -f "$TEMPB"
  setprop persist.adb.tcp.port 5555
  setprop service.adb.tcp.port 5555
  setprop persist.sys.usb.config adb
else
  # 记录现场，供关闭 / 下次开机还原
  write_temp_session
  # 先把持久化端口清掉，确保重启后不会自己开 5555
  restore_port_persist
  setprop service.adb.tcp.port 5555
  # sys.* 运行时属性，重启自动消失
  setprop sys.usb.config adb 2>/dev/null
fi

if apply_nosecure; then
  echo "ro.adb.secure 已置 0（仅本次开机）"
else
  echo "警告: 未找到 resetprop，可能仍会弹授权框"
fi

clear_adb_keys
restart_adbd

# 运行时 usb 配置没生效时，退一步临时写持久配置（下次开机自动还原）
if [ "$MODE" = "temp" ] && ! port_listening; then
  echo "sys.usb.config 未生效，临时写入 persist.sys.usb.config（重启前自动还原）"
  setprop persist.sys.usb.config adb
  mark_temp_usb
  clear_adb_keys
  restart_adbd
fi

echo "persist.adb.tcp.port = $(getprop persist.adb.tcp.port)"
echo "service.adb.tcp.port = $(getprop service.adb.tcp.port)"
echo "persist.sys.usb.config = $(getprop persist.sys.usb.config)"
if port_listening; then
  echo "5555 端口: 监听中"
else
  echo "5555 端口: 无监听"
fi

if [ "$MODE" = "temp" ]; then
  echo "重启后: 不会自动开启（开机自启已关闭）"
else
  echo "重启后: 会自动开启"
fi

update_desc
echo "模块状态: 保持启用"
echo "== 完成 =="
