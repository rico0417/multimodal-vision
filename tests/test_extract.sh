#!/bin/bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/assert.sh"
EXTRACT="$SCRIPT_DIR/../scripts/extract.swift"
FIX="$SCRIPT_DIR/fixtures"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

run_extract() {
  swift "$EXTRACT" "$1" 2>"$TMP/err"
}

J1="$(run_extract "$FIX/text-zh.png")"
assert_eq "$?" "0" "T1 中文图片 exit 0"
echo "$J1" | grep -q '"type":"image"' && echo "PASS: T2 type=image" || { echo "FAIL: T2 type=image"; FAIL=1; }
echo "$J1" | grep -q '多模态' && echo "PASS: T3 中文OCR命中" || { echo "FAIL: T3 中文OCR命中 [$J1]"; FAIL=1; }

J2="$(run_extract "$FIX/code-eng.png")"
echo "$J2" | grep -q 'func' && echo "PASS: T4 代码OCR" || { echo "FAIL: T4 代码OCR"; FAIL=1; }
echo "$J2" | grep -q 'return a + b' && echo "PASS: T5 缩进保留" || { echo "FAIL: T5 缩进保留"; FAIL=1; }

J3="$(run_extract "$FIX/doc-scan.pdf")"
echo "$J3" | grep -q '"type":"pdf"' && echo "PASS: T6 type=pdf" || { echo "FAIL: T6 type=pdf"; FAIL=1; }
echo "$J3" | grep -q '多模态' && echo "PASS: T7 扫描PDF OCR" || { echo "FAIL: T7 扫描PDF OCR"; FAIL=1; }

J4="$(run_extract "$FIX/doc-text.pdf")"
echo "$J4" | grep -q '第2页' && echo "PASS: T8 多页PDF逐页" || { echo "FAIL: T8 多页PDF逐页"; FAIL=1; }

J5="$(run_extract "$FIX/blank.png")"
echo "$J5" | grep -q '"blocks":\[\]' && echo "PASS: T9 空白图空blocks" || { echo "FAIL: T9 空白图空blocks"; FAIL=1; }

run_extract "$FIX/corrupt.png" >/dev/null 2>&1
[ "$?" -eq 1 ] && echo "PASS: T10 损坏文件 exit 1" || { echo "FAIL: T10 损坏文件 exit 1"; FAIL=1; }

run_extract "$TMP/nonexistent.png" >/dev/null 2>&1
[ "$?" -eq 1 ] && echo "PASS: T11 不存在文件 exit 1" || { echo "FAIL: T11 不存在文件 exit 1"; FAIL=1; }

summary
