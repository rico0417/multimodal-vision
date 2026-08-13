#!/bin/bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/assert.sh"
CFG="$SCRIPT_DIR/../scripts/config.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# T1: 无配置 → 平台 macos（本机），API 禁用
env -i HOME="$TMP" PATH="$PATH" bash -c "source '$CFG'; echo \$MULTIMODAL_PLATFORM \$MULTIMODAL_API_ENABLED \$MULTIMODAL_API_MODEL" > "$TMP/out1"
PLATFORM=$(uname -s | grep -q Darwin && echo macos || echo other)
assert_eq "$(awk '{print $1, $2}' "$TMP/out1")" "$PLATFORM 0" "T1 无配置: 平台+api禁用"

# T2: 设置 key+base_url → API 启用，model 默认 gpt-4o-mini
env -i HOME="$TMP" PATH="$PATH" MULTIMODAL_API_KEY=k MULTIMODAL_API_BASE_URL=http://127.0.0.1:9999/v1 bash -c "source '$CFG'; echo \$MULTIMODAL_API_ENABLED \$MULTIMODAL_API_MODEL" > "$TMP/out2"
assert_eq "$(cat "$TMP/out2")" "1 gpt-4o-mini" "T2 默认模型"

# T3: 配置文件生效（无环境变量）
printf 'MULTIMODAL_API_KEY=filekey\nMULTIMODAL_API_BASE_URL=http://file/v1\nMULTIMODAL_API_MODEL=filemodel\n' > "$TMP/conf"
env -i HOME="$TMP" PATH="$PATH" MULTIMODAL_CONFIG_FILE="$TMP/conf" bash -c "source '$CFG'; echo \$MULTIMODAL_API_ENABLED \$MULTIMODAL_API_MODEL" > "$TMP/out3"
assert_eq "$(cat "$TMP/out3")" "1 filemodel" "T3 配置文件生效"

# T4: 环境变量优先级高于配置文件
env -i HOME="$TMP" PATH="$PATH" MULTIMODAL_CONFIG_FILE="$TMP/conf" MULTIMODAL_API_MODEL=envmodel bash -c "source '$CFG'; echo \$MULTIMODAL_API_MODEL" > "$TMP/out4"
assert_eq "$(cat "$TMP/out4")" "envmodel" "T4 env 覆盖配置文件"

# T5: MULTIMODAL_PLATFORM 环境变量可覆盖
env -i HOME="$TMP" PATH="$PATH" MULTIMODAL_PLATFORM=windows bash -c "source '$CFG'; echo \$MULTIMODAL_PLATFORM" > "$TMP/out5"
assert_eq "$(cat "$TMP/out5")" "windows" "T5 平台覆盖"

summary
