#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SOURCE="${1:-}"
OUT="${2:-$ROOT/build/ipa}"
FRAMEWORK="${3:-$ROOT/build/ios/OneShotIOS.framework}"

if [[ -z "$APP_SOURCE" || ! -d "$APP_SOURCE" ]]; then
  echo "ERROR: original BrBase.app is missing." >&2
  echo "Pass BrBase.app explicitly: scripts/package-ipa.sh /path/to/BrBase.app build/ipa" >&2
  exit 42
fi

command -v plutil >/dev/null
command -v codesign >/dev/null
command -v install_name_tool >/dev/null

mkdir -p "$OUT/Payload" "$OUT/artifacts"
rm -rf "$OUT/Payload/BrBase.app"
find "$APP_SOURCE" -type f -print0 | sort -z | xargs -0 shasum -a 256 > "$OUT/artifacts/BrBase-original-app-tree.sha256"
cp -a "$APP_SOURCE" "$OUT/Payload/BrBase.app"
APP="$OUT/Payload/BrBase.app"

SOURCE_EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP_SOURCE/Info.plist")"
SOURCE_BIN="$APP_SOURCE/$SOURCE_EXECUTABLE"
if [[ ! -f "$SOURCE_BIN" ]]; then
  echo "ERROR: source app executable not found: $SOURCE_BIN" >&2
  exit 44
fi
SOURCE_ARCHS="$(lipo -archs "$SOURCE_BIN")"
[[ " $SOURCE_ARCHS " == *" arm64 "* ]] || {
  echo "ERROR: source app executable is not arm64: $SOURCE_ARCHS" >&2
  exit 46
}

if [[ ! -d "$FRAMEWORK" ]]; then
  echo "ERROR: OneShotIOS.framework is missing: $FRAMEWORK" >&2
  exit 43
fi

mkdir -p "$APP/Frameworks"
rm -rf "$APP/Frameworks/OneShotIOS.framework"
cp -a "$FRAMEWORK" "$APP/Frameworks/"

plutil -replace CFBundleIdentifier -string com.blackhub.bronline "$APP/Info.plist"
plutil -replace CFBundleShortVersionString -string 1.107.0 "$APP/Info.plist"
plutil -replace CFBundleVersion -string 1163 "$APP/Info.plist"
plutil -replace MinimumOSVersion -string 15.0 "$APP/Info.plist"

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist")"
MIN_IOS="$(/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$APP/Info.plist")"
[[ "$BUNDLE_ID" == "com.blackhub.bronline" ]]
[[ "$VERSION" == "1.107.0" ]]
[[ "$BUILD" == "1163" ]]
[[ "$MIN_IOS" == "15.0" ]]

EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")"
BIN="$APP/$EXECUTABLE"
if [[ ! -f "$BIN" ]]; then
  echo "ERROR: app executable not found: $BIN" >&2
  exit 44
fi

if ! otool -l "$BIN" | grep -A3 LC_RPATH | grep -F '@executable_path/Frameworks' >/dev/null; then
  if ! install_name_tool -add_rpath "@executable_path/Frameworks" "$BIN"; then
    echo "ERROR: unable to add Frameworks rpath to app executable." >&2
    otool -l "$BIN" | grep -A3 LC_RPATH || true
    exit 47
  fi
fi
if ! otool -L "$BIN" | grep -F '@rpath/OneShotIOS.framework/OneShotIOS' >/dev/null; then
  if ! install_name_tool -add_dylib "@rpath/OneShotIOS.framework/OneShotIOS" "$BIN"; then
    echo "ERROR: unable to add OneShotIOS framework load dependency to app executable." >&2
    otool -L "$BIN" >&2
    exit 48
  fi
fi

find "$APP" -type f -print0 | sort -z | xargs -0 shasum -a 256 > "$OUT/artifacts/BrBase-app-tree.sha256"
shasum -a 256 "$BIN" > "$OUT/artifacts/BrBase-executable.sha256"

if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
  if [[ -z "${PROVISIONING_PROFILE:-}" || ! -f "${PROVISIONING_PROFILE}" ]]; then
    echo "ERROR: SIGNING_IDENTITY requires PROVISIONING_PROFILE." >&2
    exit 45
  fi
  PROFILE_DIR="$OUT/embedded-profile"
  mkdir -p "$PROFILE_DIR"
  cp "$PROVISIONING_PROFILE" "$APP/embedded.mobileprovision"
  codesign --force --deep --sign "$SIGNING_IDENTITY" \
    --preserve-metadata=identifier,entitlements,flags "$APP/Frameworks/OneShotIOS.framework"
  if [[ -n "${ENTITLEMENTS_FILE:-}" && -f "$ENTITLEMENTS_FILE" ]]; then
    codesign --force --deep --sign "$SIGNING_IDENTITY" \
      --entitlements "$ENTITLEMENTS_FILE" "$APP"
  else
    codesign --force --deep --sign "$SIGNING_IDENTITY" "$APP"
  fi
  codesign --verify --deep --strict "$APP"
  echo "SIGNED=1" > "$OUT/artifacts/signing.txt"
else
  echo "SIGNED=0" > "$OUT/artifacts/signing.txt"
  echo "WARNING: IPA is unsigned and will not install on a normal device." >&2
fi

rm -f "$OUT/BrBase.ipa"
(cd "$OUT" && zip -qry "BrBase.ipa" "Payload")
echo "$OUT/BrBase.ipa"
