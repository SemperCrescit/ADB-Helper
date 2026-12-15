#!/system/bin/sh
# lib.sh —— 公共函数与路径，被其它脚本 source，不要直接执行
# 用法：MODDIR=${0%/*}; . "$MODDIR/lib.sh"

[ -n "$MODDIR" ] || MODDIR=${0%/*}

PROP_FILE="$MODDIR/module.prop"
PROP_BASE="$MODDIR/prop.base"       # 安装时生成的字段模板（不含 description），
                                    # 描述更新永远以它兜底，防止 module.prop 被写坏
BACKUP="$MODDIR/orig.prop"          # 安装时备份的原始设置
TEMPB="$MODDIR/temp.prop"           # 「仅本次开机」开启前记录的现场
AUTOSTART_FLAG="$MODDIR/autostart.off"

DESC_STATIC="开机自动开 ADB（TCP 5555，免授权），不改开发者选项；WebUI 可开关 ADB 与开机自启。"

# ---------- 备份读取 ----------
_prop_get() {
  _f="$1"; _k="$2"
  [ -f "$_f" ] || return 0
  grep "^$_k=" "$_f" 2>/dev/null | head -n1 | cut -d= -f2-
}
get_orig() { _prop_get "$BACKUP" "$1"; }
get_temp() { _prop_get "$TEMPB" "$1"; }

# module.prop 里的 versionCode；module.prop 被写坏时回退到模板
prop_version_code() {
  _vc=$(grep '^versionCode=' "$PROP_FILE" 2>/dev/null | head -n1 | cut -d= -f2-)
  [ -n "$_vc" ] || _vc=$(grep '^versionCode=' "$PROP_BASE" 2>/dev/null | head -n1 | cut -d= -f2-)
  printf '%s' "$_vc"
}

# 判断某个 PID 是否确实是本模块的 status_updater.sh。
# 锁文件里记的 PID 会跨重启保留，而重启后 PID 会被系统重新分配，
# 只靠 kill -0 判断会把无关进程误当成旧进程（进而误杀）。
is_status_updater() {
  [ -n "$1" ] || return 1
  [ -r "/proc/$1/cmdline" ] || return 1
  tr '\0' ' ' < "/proc/$1/cmdline" 2>/dev/null | grep -q 'status_updater\.sh'
}

# ---------- 开关判断 ----------
autostart_enabled() { [ ! -f "$AUTOSTART_FLAG" ]; }

adb_on() {
  [ "$(getprop service.adb.tcp.port)" = "5555" ] && return 0
  port_listening
}

port_listening() {
  grep -q ':15B3' /proc/net/tcp /proc/net/tcp6 2>/dev/null
}

# ---------- resetprop ----------
find_resetprop() {
  for p in /data/adb/ksu/bin/resetprop /data/adb/magisk/resetprop \
           /data/adb/ap/bin/resetprop /data/adb/modules/resetprop/resetprop; do
    [ -x "$p" ] && { echo "$p"; return 0; }
  done
  p=$(command -v resetprop 2>/dev/null)
  [ -n "$p" ] && { echo "$p"; return 0; }
  p=$(find /data/adb -maxdepth 4 -name resetprop -type f 2>/dev/null | head -n1)
  [ -n "$p" ] && echo "$p"
  return 0
}

# 关闭连接授权校验（内存态，重启自动恢复）
apply_nosecure() {
  RP=$(find_resetprop)
  if [ -n "$RP" ]; then
    "$RP" -n ro.adb.secure 0
    "$RP" -n persist.sys.usb.adbsecure 0
    return 0
  fi
  return 1
}

# ---------- 运行时操作 ----------
restart_adbd() {
  stop adbd 2>/dev/null
  sleep 1
  start adbd 2>/dev/null
  sleep 1
}

clear_adb_keys() {
  [ -f /data/misc/adb/adb_keys ] && : > /data/misc/adb/adb_keys
  return 0
}

# ---------- 临时会话现场 ----------
write_temp_session() {
  [ -f "$TEMPB" ] && return 0
  {
    echo "persist.adb.tcp.port=$(getprop persist.adb.tcp.port)"
    echo "persist.sys.usb.config=$(getprop persist.sys.usb.config)"
    echo "sys.usb.config=$(getprop sys.usb.config)"
    echo "persist_usb=0"
  } > "$TEMPB"
  chmod 600 "$TEMPB" 2>/dev/null
}

mark_temp_usb() {
  [ -f "$TEMPB" ] || return 0
  grep -v '^persist_usb=' "$TEMPB" > "$TEMPB.t" 2>/dev/null && mv "$TEMPB.t" "$TEMPB"
  echo "persist_usb=1" >> "$TEMPB"
  chmod 600 "$TEMPB" 2>/dev/null
}

# ---------- 持久化属性还原 ----------
# 关机/关闭时用：把 persist.adb.tcp.port 还原成安装前的值（安装前就是 5555 则保留）
restore_port_persist() {
  _orig=$(get_orig persist.adb.tcp.port)
  if [ -n "$_orig" ] && [ "$_orig" != "5555" ]; then
    setprop persist.adb.tcp.port "$_orig"
  else
    setprop persist.adb.tcp.port -1
  fi
}

restore_usb_persist() {
  _orig=$(get_temp persist.sys.usb.config)
  [ -z "$_orig" ] && _orig=$(get_orig persist.sys.usb.config)
  if [ -n "$_orig" ]; then
    setprop persist.sys.usb.config "$_orig"
  else
    setprop persist.sys.usb.config mtp,adb
  fi
}

# 清掉旧版本可能写进 orig.prop 的 legacy 标记（只还原一次）
consume_legacy_usb() {
  [ -f "$BACKUP" ] || return 0
  grep -q '^legacy_usb=1' "$BACKUP" 2>/dev/null || return 0
  _orig=$(get_orig persist.sys.usb.config)
  if [ "$(getprop persist.sys.usb.config)" = "adb" ]; then
    if [ -n "$_orig" ] && [ "$_orig" != "adb" ]; then
      setprop persist.sys.usb.config "$_orig"
    fi
  fi
  grep -v '^legacy_usb=' "$BACKUP" > "$BACKUP.t" 2>/dev/null && mv "$BACKUP.t" "$BACKUP"
  chmod 644 "$BACKUP" 2>/dev/null
}

update_desc() {
  if [ -f "$MODDIR/update_desc.sh" ]; then
    sh "$MODDIR/update_desc.sh"
  fi
  return 0
}
