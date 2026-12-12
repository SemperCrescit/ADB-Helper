#!/system/bin/sh
# action_off.sh —— 立即关闭 ADB
# 关掉本次监听的 5555，同时还原持久化属性，保证重启后不会再自己开。
# 不触碰模块启用状态，也不改开机自启开关。

MODDIR=${0%/*}
. "$MODDIR/lib.sh"
rm -f "$MODDIR/disable"

echo "== 关闭 ADB =="

# 1) 关掉本次开机的 TCP 监听
setprop service.adb.tcp.port -1

# 2) 还原持久化属性（重启后不会自己开）
restore_port_persist
restore_usb_persist

# 3) 还原运行时 usb 配置（仅本次临时开启记录过才动）
if [ -f "$TEMPB" ]; then
  _sys=$(get_temp sys.usb.config)
  [ -n "$_sys" ] && setprop sys.usb.config "$_sys" 2>/dev/null
  rm -f "$TEMPB"
fi

restart_adbd

echo "persist.adb.tcp.port = $(getprop persist.adb.tcp.port)"
echo "service.adb.tcp.port = $(getprop service.adb.tcp.port)"
echo "persist.sys.usb.config = $(getprop persist.sys.usb.config)"
if port_listening; then
  echo "5555 端口: 仍在监听"
else
  echo "5555 端口: 已关闭"
fi

if autostart_enabled; then
  echo "开机自启: 开启中（下次重启会重新开启 ADB）"
else
  echo "开机自启: 已关闭（下次重启不会开启 ADB）"
fi

update_desc
echo "模块状态: 保持启用"
echo "== 完成 =="
