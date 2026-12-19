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

[[ -n "$FRAMEWORK" && -d "$FRAMEWORK" ]] || fail "OneShotIOS.framework build output is required"
FW_BIN="$FRAMEWORK/OneShotIOS"
[[ -f "$FW_BIN" ]] || fail "framework executable missing"
FW_ARCHS="$(lipo -archs "$FW_BIN")"
echo "Framework architectures: $FW_ARCHS"
[[ " $FW_ARCHS " == *" arm64 "* ]] || fail "framework is not arm64"

FW_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$FRAMEWORK/Info.plist")"
[[ "$FW_ID" == "com.blackhub.bronline.oneshot" ]] || fail "unexpected framework bundle id: $FW_ID"
APP_FW="$APP/Frameworks/OneShotIOS.framework/OneShotIOS"
[[ -f "$APP_FW" ]] || fail "framework is missing from the packaged app"

echo "== Runtime linkage =="
LOAD_NAME="@rpath/OneShotIOS.framework/OneShotIOS"
otool -L "$BIN" | grep -Fq "$LOAD_NAME" || fail "BrBase is missing LC_LOAD_DYLIB for OneShotIOS"
otool -l "$BIN" | grep -Fq '@executable_path/Frameworks' || fail "BrBase is missing Frameworks rpath"
otool -D "$APP_FW" | grep -Fq "$LOAD_NAME" || fail "embedded framework install name does not match"
echo "LC_LOAD_DYLIB: $LOAD_NAME"
echo "LC_RPATH: @executable_path/Frameworks"

CRYPTID="$(otool -l "$BIN" | awk '
  $1 == "cmd" && ($2 == "LC_ENCRYPTION_INFO_64" || $2 == "LC_ENCRYPTION_INFO") { in_encryption=1; next }
  in_encryption && $1 == "cryptid" { print $2; exit }
  in_encryption && $1 == "cmd" { in_encryption=0 }
')"
[[ -z "$CRYPTID" || "$CRYPTID" == "0" ]] || fail "app executable is encrypted (cryptid=$CRYPTID)"

echo "== Signature =="
SIGNATURE_INFO="$(mktemp)"
trap 'rm -f "$SIGNATURE_INFO"' EXIT
if codesign -dv --verbose=2 "$APP" >"$SIGNATURE_INFO" 2>&1; then
  if grep -q '^Authority=' "$SIGNATURE_INFO"; then
    codesign --verify --deep --strict "$APP" >/dev/null 2>&1 || fail "signed app signature verification failed"
    echo "Signed app signature verified"
  else
    echo "App has an ad-hoc or unsigned signature; installation is not confirmed"
  fi
else
  echo "App is unsigned; device installation requires signing"
fi

echo "VERIFIED: ARM64 bundle, embedded framework, Mach-O autoload command and rpath"
