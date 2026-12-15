#!/system/bin/sh
# customize.sh —— 安装时执行

SKIPUNZIP=0

ui_print "- ADB助手：开机自动开启 ADB（WebUI 控制版）"
ui_print "- 不修改开发者选项 / adb_enabled 总开关"

# ---- 备份原始设置 ----
# 如果安装时设备本来就带着本模块旧版本写下的 5555 / adb，
# 这些值不能当成「原始值」备份，否则关闭自启后就清理不掉。
BACKUP="$MODPATH/orig.prop"
CAP_PORT=$(getprop persist.adb.tcp.port)
CAP_SVC=$(getprop service.adb.tcp.port)
CAP_USB=$(getprop persist.sys.usb.config)

LEGACY=0
if [ "$CAP_PORT" = "5555" ]; then
  CAP_PORT=-1
  CAP_SVC=
  if [ "$CAP_USB" = "adb" ]; then
    CAP_USB=mtp,adb
    LEGACY=1
  fi
fi

: > "$BACKUP"
{
  echo "persist.adb.tcp.port=$CAP_PORT"
  echo "service.adb.tcp.port=$CAP_SVC"
  echo "persist.sys.usb.config=$CAP_USB"
  [ "$LEGACY" = "1" ] && echo "legacy_usb=1"
} >> "$BACKUP"

ui_print "- 已备份原始设置:"
cat "$BACKUP" | while read -r line; do ui_print "  $line"; done
[ "$LEGACY" = "1" ] && ui_print "  (检测到旧版本残留，已按干净的原始值备份)"

set_perm_recursive "$MODPATH" 0 0 0755 0644
for f in service.sh post-fs-data.sh uninstall.sh action.sh action_on.sh action_off.sh \
         action_toggle_module.sh status_updater.sh boot_status.sh update_desc.sh lib.sh; do
  [ -f "$MODPATH/$f" ] && set_perm "$MODPATH/$f" 0 0 0755
done
set_perm_recursive "$MODPATH/webroot" 0 0 0755 0644
[ -f "$BACKUP" ] && set_perm "$BACKUP" 0 0 0644

# 清掉所有可能影响启用 / 自启 / 临时会话的标记，从干净状态开始
rm -f "$MODPATH/disable"
rm -f "$MODPATH/autostart.off"
rm -f "$MODPATH/temp.prop"
rm -f "$MODPATH"/module.prop.tmp.*

# 用安装包里的 module.prop 生成字段模板 prop.base。
# 之后每次刷新描述都从它重建整份 /data/adb/modules/$MODID/module.prop，
# 即使 module.prop 被并发写坏（名字/版本/作者变 unknown）也能自动恢复。
grep -v '^description=' "$MODPATH/module.prop" 2>/dev/null \
  | grep -v '^[[:space:]]*$' > "$MODPATH/prop.base"
if [ -s "$MODPATH/prop.base" ]; then
  set_perm "$MODPATH/prop.base" 0 0 0644
else
  rm -f "$MODPATH/prop.base"
  ui_print "- 警告: 未能生成 prop.base，描述更新将缺少兜底模板"
fi

# 结束旧版本的常驻状态进程：它不会随覆盖安装退出，会继续用旧逻辑写描述
if [ -f /data/local/tmp/adb_autoboot_ksu_status.lock ]; then
  set -- $(cat /data/local/tmp/adb_autoboot_ksu_status.lock 2>/dev/null)
  [ -n "$1" ] && kill "$1" 2>/dev/null
  rm -f /data/local/tmp/adb_autoboot_ksu_status.lock
fi
pkill -f adb_autoboot_ksu/status_updater.sh 2>/dev/null

# 立刻把描述写成当前真实状态
[ -f "$MODPATH/update_desc.sh" ] && sh "$MODPATH/update_desc.sh"

# 顺手拉起新版本的状态进程（安装器退出后若被结束，下次开机会自动重启）
nohup sh "$MODPATH/boot_status.sh" >/dev/null 2>&1 &

ui_print "- 安装完成，重启手机生效"
ui_print "- 模块卡片点「打开」进入 WebUI"
ui_print "- 关闭开机自启时，开启 ADB 只在本次开机有效"
