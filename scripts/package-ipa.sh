#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SOURCE="${1:-}"
OUT="${2:-$ROOT/build/ipa}"
FRAMEWORK="${3:-$ROOT/build/ios/OneShotIOS.framework}"
INSERT_DYLIB_TOOL="${INSERT_DYLIB_TOOL:-$ROOT/build/tools/insert_dylib}"
LOAD_NAME="@rpath/OneShotIOS.framework/OneShotIOS"

if [[ -z "$APP_SOURCE" || ! -d "$APP_SOURCE" ]]; then
  echo "ERROR: original BrBase.app is missing." >&2
  echo "Pass BrBase.app explicitly: scripts/package-ipa.sh /path/to/BrBase.app build/ipa" >&2
  exit 42
fi

for tool in plutil codesign otool install_name_tool lipo; do
  command -v "$tool" >/dev/null || { echo "ERROR: required macOS tool is missing: $tool" >&2; exit 41; }
done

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

if [[ ! -d "$FRAMEWORK" || ! -f "$FRAMEWORK/OneShotIOS" ]]; then
  echo "ERROR: OneShotIOS.framework is missing or incomplete: $FRAMEWORK" >&2
  exit 43
fi
if [[ ! -x "$INSERT_DYLIB_TOOL" ]]; then
  echo "ERROR: insert_dylib tool not found: $INSERT_DYLIB_TOOL" >&2
  echo "Build it first with scripts/build-insert-dylib.sh build/tools/insert_dylib" >&2
  exit 47
fi

FRAMEWORK_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$FRAMEWORK/Info.plist")"
[[ "$FRAMEWORK_ID" == "com.blackhub.bronline.oneshot" ]] || {
  echo "ERROR: unexpected framework bundle id: $FRAMEWORK_ID" >&2
  exit 48
}
FRAMEWORK_INSTALL_NAME="$(otool -D "$FRAMEWORK/OneShotIOS" | tail -n 1 | xargs)"
[[ "$FRAMEWORK_INSTALL_NAME" == "$LOAD_NAME" ]] || {
  echo "ERROR: framework install name mismatch: $FRAMEWORK_INSTALL_NAME" >&2
  exit 49
}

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
[[ -f "$BIN" ]] || { echo "ERROR: app executable not found: $BIN" >&2; exit 44; }
ARCHS="$(lipo -archs "$BIN")"
[[ " $ARCHS " == *" arm64 "* ]] || { echo "ERROR: packaged app is not arm64: $ARCHS" >&2; exit 46; }

# Do not patch an App Store-encrypted executable. This workflow expects an
# authorized, decrypted app bundle supplied by the repository owner.
CRYPTID="$(otool -l "$BIN" | awk '
  $1 == "cmd" && ($2 == "LC_ENCRYPTION_INFO_64" || $2 == "LC_ENCRYPTION_INFO") { in_encryption=1; next }
  in_encryption && $1 == "cryptid" { print $2; exit }
  in_encryption && $1 == "cmd" { in_encryption=0 }
')"
if [[ -n "$CRYPTID" && "$CRYPTID" != "0" ]]; then
  echo "ERROR: BrBase executable is encrypted (cryptid=$CRYPTID); provide an authorized decrypted build before Mach-O integration." >&2
  exit 50
fi

# Make the embedded framework resolvable by dyld from the app's Frameworks folder.
if ! otool -l "$BIN" | grep -Fq '@executable_path/Frameworks'; then
  install_name_tool -add_rpath '@executable_path/Frameworks' "$BIN"
fi

# Embed a real LC_LOAD_DYLIB dependency. Merely copying a framework into the
# bundle does not cause iOS to load it.
if ! otool -L "$BIN" | grep -Fq "$LOAD_NAME"; then
  # Refuse to overwrite non-zero Mach-O header bytes when there is no room for a new load command.
  # A negative response keeps the original executable copy intact and fails this package step.
  printf "n\\n" | "$INSERT_DYLIB_TOOL" --inplace --strip-codesig "$LOAD_NAME" "$BIN"
fi
otool -L "$BIN" | grep -Fq "$LOAD_NAME" || {
  echo "ERROR: OneShotIOS LC_LOAD_DYLIB was not added to BrBase." >&2
  exit 51
}
otool -l "$BIN" | grep -Fq '@executable_path/Frameworks' || {
  echo "ERROR: Framework rpath is missing from BrBase." >&2
  exit 52
}

find "$APP" -type f -print0 | sort -z | xargs -0 shasum -a 256 > "$OUT/artifacts/BrBase-app-tree.sha256"
shasum -a 256 "$BIN" > "$OUT/artifacts/BrBase-executable.sha256"
{
  echo "LOAD_COMMAND=$LOAD_NAME"
  echo "RPATH=@executable_path/Frameworks"
  echo "APP_ARCHS=$ARCHS"
  echo "CRYPTID=${CRYPTID:-0}"
} > "$OUT/artifacts/runtime-linkage.txt"

if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
  if [[ -z "${PROVISIONING_PROFILE:-}" || ! -f "${PROVISIONING_PROFILE}" ]]; then
    echo "ERROR: SIGNING_IDENTITY requires PROVISIONING_PROFILE." >&2
    exit 45
  fi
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
