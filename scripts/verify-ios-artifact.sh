#!/usr/bin/env bash
set -euo pipefail

APP="${1:-}"
FRAMEWORK="${2:-}"

fail() { echo "ERROR: $*" >&2; exit 1; }
[[ -n "$APP" && -d "$APP" ]] || fail "app bundle is required"
[[ -f "$APP/Info.plist" ]] || fail "app Info.plist is missing"

plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist"; }
expect() {
  local actual
  actual="$(plist "$1" "$2")"
  [[ "$actual" == "$3" ]] || fail "$2 mismatch: expected '$3', got '$actual'"
  printf '%s: %s\n' "$2" "$actual"
}

echo "== App metadata =="
expect "$APP" CFBundleIdentifier com.blackhub.bronline
expect "$APP" CFBundleShortVersionString 1.107.0
expect "$APP" CFBundleVersion 1163
expect "$APP" MinimumOSVersion 15.0

EXECUTABLE="$(plist "$APP" CFBundleExecutable)"
BIN="$APP/$EXECUTABLE"
[[ -f "$BIN" ]] || fail "app executable missing: $BIN"
ARCHS="$(lipo -archs "$BIN")"
echo "App architectures: $ARCHS"
[[ " $ARCHS " == *" arm64 "* ]] || fail "app executable is not arm64"

[[ -n "$FRAMEWORK" && -d "$FRAMEWORK" ]] || fail "OneShotIOS.framework is required"
FW_BIN="$FRAMEWORK/OneShotIOS"
[[ -f "$FW_BIN" ]] || fail "framework executable missing"
FW_ARCHS="$(lipo -archs "$FW_BIN")"
echo "Framework architectures: $FW_ARCHS"
[[ " $FW_ARCHS " == *" arm64 "* ]] || fail "framework is not arm64"

FW_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$FRAMEWORK/Info.plist")"
[[ "$FW_ID" == "com.blackhub.bronline.oneshot" ]] || fail "unexpected framework bundle id: $FW_ID"

echo "== Linkage =="
echo "Framework is packaged under BrBase.app/Frameworks/OneShotIOS.framework"
[[ -d "$APP/Frameworks/OneShotIOS.framework" ]] || fail "OneShotIOS framework is missing from packaged app"
echo "Runtime load integration is not claimed: BrBase Mach-O symbols and game offsets are not mapped"

echo "== Signature =="
SIGNATURE_INFO="$(mktemp)"
trap 'rm -f "$SIGNATURE_INFO"' EXIT
if codesign -dv --verbose=2 "$APP" >"$SIGNATURE_INFO" 2>&1; then
  if grep -q '^Authority=' "$SIGNATURE_INFO"; then
    if codesign --verify --deep --strict "$APP" >/dev/null 2>&1; then
      echo "Signed app signature verified"
    else
      echo "Existing app signature is invalidated by unsigned payload modification"
    fi
  else
    echo "App has an ad-hoc or unsigned signature; device installation is not confirmed"
  fi
else
  echo "App is unsigned; device installation requires signing"
fi

echo "VERIFIED: app bundle and OneShotIOS ARM64 framework structure"
