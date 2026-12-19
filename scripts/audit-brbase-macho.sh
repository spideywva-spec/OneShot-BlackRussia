#!/usr/bin/env bash
set -euo pipefail

APP="${1:-BlackRussia/BrBase.app}"
OUT="${2:-build/ios-reverse-audit}"
BIN="$APP/BrBase"

if [[ ! -d "$APP" || ! -f "$BIN" ]]; then
  echo "Missing original app bundle or BrBase Mach-O: $APP" >&2
  exit 2
fi
mkdir -p "$OUT"
{
  echo "# BrBase Mach-O static inspection"
  echo
  echo "- Bundle: $APP"
  echo "- Date (UTC): $(date -u +%FT%TZ)"
  echo
  echo "## Binary architecture and file info"
  file "$BIN"
  echo
  echo "## Bundle metadata"
  /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist" || true
  /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist" || true
  /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist" || true
  echo
  echo "## Load commands / linked libraries"
  otool -L "$BIN"
  echo
  echo "## Mach-O header"
  otool -hv "$BIN"
  echo
  echo "## Sections"
  otool -l "$BIN"
  echo
  echo "## Exported symbols"
  nm -gU "$BIN" 2>&1 || true
  echo
  echo "## Objective-C runtime metadata (if present)"
  strings -a "$BIN" | grep -E '(^|:)([A-Za-z_][A-Za-z0-9_]*)(:|$)|@interface|@selector' | head -n 1200 || true
  echo
  echo "## Candidate game/render/network strings (static evidence only)"
  strings -a "$BIN" | grep -Ei 'player|ped|vehicle|camera|world|pool|raknet|rpc|render|metal|opengl|vulkan|health|armor|weapon|hud|samp|black.?rush' | sort -u | head -n 5000 || true
} > "$OUT/REPORT.md"

strings -a "$BIN" > "$OUT/strings-all.txt"
otool -l "$BIN" > "$OUT/load-commands.txt"
nm -gU "$BIN" > "$OUT/exported-symbols.txt" 2> "$OUT/nm-errors.txt" || true
shasum -a 256 "$BIN" > "$OUT/binary-sha256.txt"

echo "Static inspection complete: $OUT/REPORT.md"
