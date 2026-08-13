#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

if [ "${MULTIMODAL_API_ENABLED:-0}" != "1" ]; then
  echo "ERROR: vision API not configured (set MULTIMODAL_API_KEY and MULTIMODAL_API_BASE_URL; see README)" >&2
  exit 2
fi

FILE="${1:-}"
QUESTION="${2:-请描述这张图片的内容}"
if [ -z "$FILE" ] || [ ! -f "$FILE" ]; then
  echo "ERROR: file not found: $FILE" >&2
  exit 1
fi

MIME="$(file -b --mime-type "$FILE")"

TMPDIR_T="$(mktemp -d "${TMPDIR:-/tmp}/vision-api.XXXXXX")"
trap 'rm -rf "$TMPDIR_T"' EXIT
B64_FILE="$TMPDIR_T/base64.txt"
PAYLOAD_FILE="$TMPDIR_T/payload.json"
CONF_FILE="$TMPDIR_T/curl.conf"
ERR_FILE="$TMPDIR_T/curl.err"

base64 < "$FILE" | tr -d '\n' > "$B64_FILE"

MULTIMODAL_API_MODEL="$MULTIMODAL_API_MODEL" python3 - "$MIME" "$QUESTION" "$B64_FILE" > "$PAYLOAD_FILE" <<'PY'
import json, os, sys
mime, question, b64_file = sys.argv[1], sys.argv[2], sys.argv[3]
with open(b64_file, encoding="ascii") as f:
    b64 = f.read().strip()
payload = {
    "model": os.environ.get("MULTIMODAL_API_MODEL", "gpt-4o-mini"),
    "messages": [{"role": "user", "content": [
        {"type": "text", "text": question},
        {"type": "image_url", "image_url": {"url": "data:" + mime + ";base64," + b64}}
    ]}]
}
json.dump(payload, sys.stdout)
PY

printf 'header = "Authorization: Bearer %s"\n' "$MULTIMODAL_API_KEY" > "$CONF_FILE"

URL="${MULTIMODAL_API_BASE_URL%/}/chat/completions"
RESP="$(curl -K "$CONF_FILE" -sS -m 60 -w '\n%{http_code}' -X POST "$URL" \
  -H "Content-Type: application/json" \
  --data-binary "@$PAYLOAD_FILE" 2> "$ERR_FILE" || true)"
CODE="$(printf '%s' "$RESP" | tail -n1)"
BODY="$(printf '%s' "$RESP" | sed '$d')"

if [ -z "$CODE" ] || [ "$CODE" = "000" ]; then
  echo "ERROR: API request failed (network?): $(tr -d '\n' < "$ERR_FILE")" >&2
  exit 1
fi

if [ "$CODE" != "200" ]; then
  echo "ERROR: API returned HTTP $CODE: $BODY" >&2
  exit 1
fi

printf '%s' "$BODY" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["choices"][0]["message"]["content"])'
