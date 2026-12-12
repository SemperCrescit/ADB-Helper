#!/system/bin/sh
# update_desc.sh —— 刷新 module.prop 的 description
# 状态放在第一行（卡片截断也能看到），第二行是一句话说明。

MODDIR=${0%/*}
. "$MODDIR/lib.sh"
PROP="$PROP_FILE"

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

TMP="$PROP.tmp"
if grep -v '^description=' "$PROP" > "$TMP" 2>/dev/null; then
  printf 'description=%s\\n%s\n' "$LINE1" "$DESC_STATIC" >> "$TMP"
  mv "$TMP" "$PROP"
  chmod 644 "$PROP"
  restorecon "$PROP" 2>/dev/null
  echo "描述已更新: $LINE1"
else
  rm -f "$TMP"
  echo "描述更新失败: $PROP 不可写"
fi
