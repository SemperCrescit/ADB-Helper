#!/system/bin/sh
# service.sh —— 开机 late_start service 阶段执行
# 开机自启开着：等 boot_completed 后开启 ADB，并写持久化属性
# 开机自启关着：不开启，只做一次兜底清理

MODDIR=${0%/*}
. "$MODDIR/lib.sh"

# 先拉起状态更新进程（这样即使不开 ADB，描述也会显示「已关闭」）
if [ -f "$MODDIR/boot_status.sh" ]; then
  sh "$MODDIR/boot_status.sh"
fi

LOG=/data/local/tmp/adb_autoboot_ksu.log
exec >>"$LOG" 2>&1
echo "==== $(date) 启动 ===="

if ! autostart_enabled; then
  echo "开机自启已关闭，不开启 ADB"
  # 兜底：万一持久化值还在，这里再清一次并重启 adbd
  CHANGED=0
  ORIG_P=$(get_orig persist.adb.tcp.port)
  if [ "$(getprop persist.adb.tcp.port)" = "5555" ] && [ "$ORIG_P" != "5555" ]; then
    restore_port_persist
    CHANGED=1
  fi
  # 兜底：adbd 已经按旧值监听了 5555，就关掉它
  if port_listening && [ "$(getprop persist.adb.tcp.port)" != "5555" ]; then
    setprop service.adb.tcp.port -1
    CHANGED=1
  fi
  if [ "$CHANGED" = "1" ]; then
    restart_adbd
    echo "兜底清理完成"
  fi
  update_desc
  echo "==== 完成 ===="
  exit 0
fi

i=0
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
  i=$((i+1))
  [ $i -gt 150 ] && { echo "boot_completed 超时"; break; }
done
echo "boot_completed=$(getprop sys.boot_completed)"

rm -f "$TEMPB"
setprop persist.adb.tcp.port 5555
setprop service.adb.tcp.port 5555
setprop persist.sys.usb.config adb

if ! apply_nosecure; then
  echo "resetprop 未找到，连接时可能仍会弹授权框"
fi

clear_adb_keys
restart_adbd

echo "port=$(getprop persist.adb.tcp.port) usb=$(getprop persist.sys.usb.config) secure=$(getprop ro.adb.secure)"
if port_listening; then
  echo "5555 端口: 监听中"
else
  echo "5555 端口: 无监听"
fi
echo "==== 完成 ===="

update_desc
