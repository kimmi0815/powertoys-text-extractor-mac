#!/bin/zsh

set -euo pipefail

ROOT_DIR="${0:A:h:h}"
SDK_PATH="${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk}"
SCRATCH_PATH="$ROOT_DIR/work/.build"
APP_PATH="$ROOT_DIR/outputs/Text Extractor.app"
CONTENTS_PATH="$APP_PATH/Contents"
CONFIGURATION="${CONFIGURATION:-release}"

if [[ ! -d "$SDK_PATH" ]]; then
  print -u2 "Required macOS SDK not found: $SDK_PATH"
  exit 1
fi

export SDKROOT="$SDK_PATH"
export SWIFT_MODULECACHE_PATH="$ROOT_DIR/work/swift-module-cache"
export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/work/clang-module-cache"

mkdir -p "$SWIFT_MODULECACHE_PATH" "$CLANG_MODULE_CACHE_PATH"

swift build \
  --disable-sandbox \
  --package-path "$ROOT_DIR" \
  --scratch-path "$SCRATCH_PATH" \
  --configuration "$CONFIGURATION" \
  --arch arm64 \
  --product TextExtractor

BIN_PATH="$(swift build \
  --disable-sandbox \
  --package-path "$ROOT_DIR" \
  --scratch-path "$SCRATCH_PATH" \
  --configuration "$CONFIGURATION" \
  --arch arm64 \
  --show-bin-path)/TextExtractor"

if [[ ! -x "$BIN_PATH" ]]; then
  print -u2 "Built executable not found: $BIN_PATH"
  exit 1
fi

rm -rf "$APP_PATH"
mkdir -p "$CONTENTS_PATH/MacOS" "$CONTENTS_PATH/Resources"
cp "$BIN_PATH" "$CONTENTS_PATH/MacOS/TextExtractor"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_PATH/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$CONTENTS_PATH/Resources/AppIcon.icns"

plutil -lint "$CONTENTS_PATH/Info.plist" >/dev/null

codesign \
  --force \
  --sign - \
  --options runtime \
  --entitlements "$ROOT_DIR/Resources/TextExtractor.entitlements" \
  "$APP_PATH"

codesign --verify --deep --strict --verbose=2 "$APP_PATH"
print "$APP_PATH"
