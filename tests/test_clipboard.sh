#!/bin/bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/assert.sh"
CLIP="$SCRIPT_DIR/../scripts/clipboard.sh"
FIX="$SCRIPT_DIR/fixtures"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

assert_eq "$(uname -s)" "Darwin" "本测试仅限 macOS（剪贴板读图）"

# T1: 剪贴板有 PNG 图片 → 导出成功，路径回显
osascript -e 'set the clipboard to (read (POSIX file "'"$FIX"'/text-zh.png") as «class PNGf»)' >/dev/null
OUT="$(bash "$CLIP" "$TMP/out1.png" 2>"$TMP/e1")"
assert_eq "$?" "0" "T1 导出 exit 0"
[ "$OUT" = "$TMP/out1.png" ] && echo "PASS: T2 路径回显" || { echo "FAIL: T2 路径回显 [$OUT]"; FAIL=1; }
[ -s "$TMP/out1.png" ] && echo "PASS: T3 文件非空" || { echo "FAIL: T3 文件非空"; FAIL=1; }
file "$TMP/out1.png" | grep -q "PNG" && echo "PASS: T4 是PNG" || { echo "FAIL: T4 是PNG"; FAIL=1; }

# T5: 导出的图片可被 extract.swift 正常识别（内容完整）
J="$(swift "$SCRIPT_DIR/../scripts/extract.swift" "$TMP/out1.png" 2>/dev/null)"
echo "$J" | grep -q '多模态' && echo "PASS: T5 导出图OCR内容完整" || { echo "FAIL: T5 导出图OCR内容完整"; FAIL=1; }

# T6: 剪贴板无图片 → exit 1 + stderr 提示
osascript -e 'set the clipboard to ""' >/dev/null
bash "$CLIP" "$TMP/x.png" >/dev/null 2>"$TMP/e2"
[ "$?" -eq 1 ] && grep -qi "no image" "$TMP/e2" && echo "PASS: T6 无图exit1+提示" || { echo "FAIL: T6 无图exit1+提示 [$(cat "$TMP/e2")]"; FAIL=1; }

summary