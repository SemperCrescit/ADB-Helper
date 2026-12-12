#!/system/bin/sh
# action_toggle_module.sh —— 切换「开机自启」
# 不使用 KernelSU 的 disable 标记，只用模块私有的 autostart.off，
# 模块在 KernelSU 里始终保持「已启用」。
# 切换后如果 ADB 正在开，立刻按新模式重放一次：
#   打开自启 -> 补上持久化属性（重启后仍开）
#   关闭自启 -> 清掉持久化属性（本次仍可用，重启自动关）

MODDIR=${0%/*}
. "$MODDIR/lib.sh"
FLAG="$AUTOSTART_FLAG"

# 确保永远不留下 disable（历史上可能有残留）
rm -f "$MODDIR/disable"

if [ -f "$FLAG" ]; then
  rm -f "$FLAG"
  echo "STATE=autostart_on"
  echo "开机自启：已开启（重启后会自动开 ADB）"
  if adb_on; then
    sh "$MODDIR/action_on.sh"
  fi
else
  touch "$FLAG"
  echo "STATE=autostart_off"
  echo "开机自启：已关闭（重启后不会开 ADB，模块仍保持启用）"
  if adb_on; then
    echo "当前已开的 ADB 转为「仅本次开机」，重启后自动关闭"
    sh "$MODDIR/action_on.sh"
  fi
fi

update_desc
echo "== 完成 =="
