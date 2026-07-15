#!/bin/zsh

set -euo pipefail

ROOT_DIR="${0:A:h:h}"
SDK_PATH="${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk}"
SCRATCH_PATH="$ROOT_DIR/work/.build"

export SDKROOT="$SDK_PATH"
export SWIFT_MODULECACHE_PATH="$ROOT_DIR/work/swift-module-cache"
export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/work/clang-module-cache"

mkdir -p "$SWIFT_MODULECACHE_PATH" "$CLANG_MODULE_CACHE_PATH"

swift run \
  --disable-sandbox \
  --package-path "$ROOT_DIR" \
  --scratch-path "$SCRATCH_PATH" \
  --configuration debug \
  --arch arm64 \
  TextExtractorCoreChecks

swift build \
  --disable-sandbox \
  --package-path "$ROOT_DIR" \
  --scratch-path "$SCRATCH_PATH" \
  --configuration release \
  --arch arm64 \
  --product TextExtractor
