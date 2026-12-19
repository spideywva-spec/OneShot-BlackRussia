#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${1:-}"
FRAMEWORK="${2:-}"

if [[ -z "$APP" || ! -d "$APP" ]]; then
  echo "ERROR: app bundle is required" >&2
  exit 1
fi

echo "Bundle metadata:"
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$APP/Info.plist"

EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")"
BIN="$APP/$EXECUTABLE"
echo "Main executable:"
lipo -archs "$BIN"
otool -l "$BIN" | grep -E 'LC_BUILD_VERSION|platform IOSSIMULATOR|platform IOS|LC_LOAD_DYLIB|OneShotIOS' || true

if [[ -n "$FRAMEWORK" && -d "$FRAMEWORK" ]]; then
  echo "OneShotIOS framework:"
  lipo -archs "$FRAMEWORK/OneShotIOS"
fi
