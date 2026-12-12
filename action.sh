#!/system/bin/sh
# action.sh —— KernelSU / Magisk 模块卡片的「操作」按钮
# 点一次切换 ADB 开 / 关，不影响模块启用状态与开机自启开关

MODDIR=${0%/*}

if grep -q ':15B3' /proc/net/tcp /proc/net/tcp6 2>/dev/null; then
  sh "$MODDIR/action_off.sh"
  echo "STATE=adb_off"
else
  sh "$MODDIR/action_on.sh"
  echo "STATE=adb_on"
fi