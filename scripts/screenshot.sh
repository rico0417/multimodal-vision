#!/bin/bash
set -euo pipefail
if [ "$(uname -s)" != "Darwin" ]; then
  echo "ERROR: screencapture is macOS-only" >&2
  exit 1
fi
OUT="${1:-}"
if [ -z "$OUT" ]; then
  OUT="$(mktemp -d)/screenshot-$(date +%s).png"
fi
if [ "${MULTIMODAL_SCREENSHOT_INTERACTIVE:-0}" = "1" ]; then
  screencapture -i "$OUT"
else
  screencapture -x -m "$OUT"
fi
echo "$OUT"