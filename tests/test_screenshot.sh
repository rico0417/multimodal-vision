#!/bin/bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/assert.sh"
SHOT="$SCRIPT_DIR/../scripts/screenshot.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

OUT="$(bash "$SHOT" "$TMP/shot.png" 2>"$TMP/err")"
if [ ! -s "$TMP/shot.png" ]; then
  echo "NOTE: 截图失败，检查 系统设置>隐私与安全性>屏幕录制 是否已授予终端权限，然后重跑本测试"
  cat "$TMP/err"
  summary
  exit 1
fi
echo "PASS: 截屏文件生成"
assert_eq "$(uname -s)" "Darwin" "本测试仅限 macOS（screencapture）"
[ "$OUT" = "$TMP/shot.png" ] && echo "PASS: 输出路径正确" || { echo "FAIL: 输出路径 [$OUT]"; FAIL=1; }
summary