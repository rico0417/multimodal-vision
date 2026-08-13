#!/bin/bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/assert.sh"
API="$SCRIPT_DIR/../scripts/vision-api.sh"
FIX="$SCRIPT_DIR/fixtures"
TMP="$(mktemp -d)"

python3 "$SCRIPT_DIR/mock_api.py" &
MOCK_PID=$!
trap 'kill $MOCK_PID 2>/dev/null; wait $MOCK_PID 2>/dev/null; rm -rf "$TMP"' EXIT
for i in $(seq 1 20); do
  curl -s -o /dev/null http://127.0.0.1:8791/ 2>/dev/null && break
  sleep 0.2
done

# T1: 未配置 → exit 2 + 提示
env -i HOME="$TMP" PATH="$PATH" bash "$API" "$FIX/text-zh.png" "x" > "$TMP/o1" 2> "$TMP/e1"
[ "$?" -eq 2 ] && grep -q "not configured" "$TMP/e1" && echo "PASS: T1 未配置exit2" || { echo "FAIL: T1 未配置exit2"; FAIL=1; }

# T2: 配置后收到 mock 响应，且图片以 base64 发送
env -i HOME="$TMP" PATH="$PATH" \
  MULTIMODAL_API_KEY=test MULTIMODAL_API_BASE_URL=http://127.0.0.1:8791/v1 \
  bash "$API" "$FIX/text-zh.png" "图里有什么" > "$TMP/o2" 2> "$TMP/e2"
grep -q "MOCK_VISION_RESULT" "$TMP/o2" && echo "PASS: T2 mock响应" || { echo "FAIL: T2 mock响应 [$(cat "$TMP/o2")]"; FAIL=1; }
grep -q "has_image=True" "$TMP/o2" && echo "PASS: T3 图片已发送" || { echo "FAIL: T3 图片已发送"; FAIL=1; }
grep -q "q=图里有什么" "$TMP/o2" && echo "PASS: T4 问题传递" || { echo "FAIL: T4 问题传递"; FAIL=1; }

# T3: 文件不存在 → exit 1
env -i HOME="$TMP" PATH="$PATH" \
  MULTIMODAL_API_KEY=test MULTIMODAL_API_BASE_URL=http://127.0.0.1:8791/v1 \
  bash "$API" "$TMP/missing.png" "x" > /dev/null 2>&1
[ "$?" -eq 1 ] && echo "PASS: T5 文件缺失exit1" || { echo "FAIL: T5 文件缺失exit1"; FAIL=1; }

summary
