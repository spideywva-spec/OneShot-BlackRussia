#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/build/ios}"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CLANG="$(xcrun --find clang++)"
FRAMEWORK="$OUT/OneShotIOS.framework"

rm -rf "$FRAMEWORK"
mkdir -p "$FRAMEWORK/Headers" "$FRAMEWORK/Modules"

"$CLANG" \
  -std=c++17 \
  -target arm64-apple-ios15.0 \
  -isysroot "$SDK" \
  -fvisibility=hidden \
  -fobjc-arc \
  -install_name "@rpath/OneShotIOS.framework/OneShotIOS" \
  -dynamiclib \
  -framework Foundation \
  -framework UIKit \
  -framework ObjectiveC \
  -Xlinker -rpath -Xlinker @executable_path/Frameworks \
  "$ROOT/IOS/OneShotIOS.cpp" \
  "$ROOT/IOS/OneShotOverlay.cpp" \
  "$ROOT/IOS/OneShotFloatingMenu.mm" \
  -o "$FRAMEWORK/OneShotIOS"

cp "$ROOT/IOS/OneShotIOS.h" "$FRAMEWORK/Headers/"
cp "$ROOT/IOS/module.modulemap" "$FRAMEWORK/Modules/"
cp "$ROOT/IOS/Info.plist" "$FRAMEWORK/Info.plist"

echo "$FRAMEWORK"
