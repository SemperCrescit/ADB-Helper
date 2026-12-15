#!/system/bin/sh
# update_desc.sh —— 刷新 module.prop 的 description
# 状态放在第一行（卡片截断也能看到），第二行是一句话说明。
#
# 为什么不用「读出 module.prop → 删掉 description 行 → 写回去」：
# 开机时 post-fs-data.sh、service.sh、常驻的 status_updater.sh（每 5 秒一次）
# 以及 action_*.sh 都可能同时调用本脚本。老写法多个进程共用一个固定的
# module.prop.tmp：A 正在写临时文件时 B 把它截断成 0 字节，A 接着把它
# 原子替换成 module.prop —— 整份配置就空了（只剩 0 字节）。
# 0 字节的 module.prop 又会让 grep 返回非 0，脚本永远走失败分支，
# 于是再也不会被修好，KernelSU 里名字 / 版本 / 作者 / 介绍全部显示 unknown。
#
# 现在改为：
#   1) 字段（id/name/version/versionCode/author 等）永远取自一份模板
#      prop.base（安装时由 module.prop 生成，此后只增不改）；
#      module.prop 本身完整时以它为准，这样手改版本号也能生效。
#   2) 整份内容写进「带 PID 后缀的唯一临时文件」，校验字段齐全后
#      再 mv 原子替换。任何并发、任何中途被杀都不会丢字段。
#   3) module.prop 一旦被写坏（空文件 / 只剩描述），会自动用 prop.base 复原。

MODDIR=${0%/*}
. "$MODDIR/lib.sh"
PROP="$PROP_FILE"
BASE="$PROP_BASE"

PERSIST_PORT=$(getprop persist.adb.tcp.port)

if adb_on; then
  if autostart_enabled && [ "$PERSIST_PORT" = "5555" ]; then
    S="ADB 已开启"
  else
    S="ADB 已开启（临时）"
  fi
else
  S="ADB 已关闭"
fi

if autostart_enabled; then A="自启：开"; else A="自启：关"; fi

LINE1="状态：$S｜$A"

# 一份可用的 module.prop 至少要含这些字段
complete_prop() {
  [ -f "$1" ] || return 1
  for _k in id name version versionCode author; do
    grep -q "^$_k=" "$1" 2>/dev/null || return 1
  done
  return 0
}

# 取出字段行（去掉 description 和空行）
identity_of() {
  grep -v '^description=' "$1" 2>/dev/null | grep -v '^[[:space:]]*$'
}

# 模板缺失或损坏时，用当前完好的 module.prop 重建一份
if ! complete_prop "$BASE" && complete_prop "$PROP"; then
  _btmp="$BASE.tmp.$$"
  if identity_of "$PROP" > "$_btmp" 2>/dev/null && [ -s "$_btmp" ]; then
    chmod 644 "$_btmp" 2>/dev/null
    mv "$_btmp" "$BASE"
    restorecon "$BASE" 2>/dev/null
  else
    rm -f "$_btmp"
  fi
fi

TMP="$PROP.tmp.$$"
trap 'rm -f "$TMP"' EXIT INT TERM HUP

if complete_prop "$PROP"; then
  identity_of "$PROP" > "$TMP" 2>/dev/null
elif complete_prop "$BASE"; then
  identity_of "$BASE" > "$TMP" 2>/dev/null
  echo "module.prop 缺字段，已按 prop.base 恢复"
else
  # 两份都不可用：只写描述，至少不破坏现场
  : > "$TMP"
  echo "警告: module.prop 与 prop.base 都不可用，请重新安装模块"
fi

printf 'description=%s\\n%s\n' "$LINE1" "$DESC_STATIC" >> "$TMP"

# 校验后才替换，绝不把坏文件盖上去
if grep -q '^id=' "$TMP" 2>/dev/null && grep -q '^name=' "$TMP" 2>/dev/null \
   && grep -q '^version=' "$TMP" 2>/dev/null && grep -q '^author=' "$TMP" 2>/dev/null; then
  chmod 644 "$TMP" 2>/dev/null
  if mv "$TMP" "$PROP"; then
    chmod 644 "$PROP"
    restorecon "$PROP" 2>/dev/null
    echo "描述已更新: $LINE1"
  else
    rm -f "$TMP"
    echo "描述更新失败: $PROP 不可写"
  fi
else
  rm -f "$TMP"
  echo "描述更新已放弃: 生成的 module.prop 字段不全（已保留原文件）"
fi
