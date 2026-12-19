#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/build/tools/insert_dylib}"
PIN="ce8b08ccc71bf3dd832b5b0c3296284dd2940f86"
SRC_DIR="$ROOT/build/tools/insert_dylib-src"

mkdir -p "$(dirname "$OUT")" "$SRC_DIR"
if [[ ! -d "$SRC_DIR/.git" ]]; then
  rm -rf "$SRC_DIR"
  git clone --quiet https://github.com/tyilo/insert_dylib.git "$SRC_DIR"
fi
git -C "$SRC_DIR" fetch --quiet --depth 1 origin "$PIN"
git -C "$SRC_DIR" checkout --quiet --detach FETCH_HEAD
ACTUAL="$(git -C "$SRC_DIR" rev-parse HEAD)"
[[ "$ACTUAL" == "$PIN" ]] || { echo "Unexpected insert_dylib revision: $ACTUAL" >&2; exit 1; }

clang -std=gnu11 -O2 -Wno-deprecated-declarations \
  "$SRC_DIR/insert_dylib/main.c" -o "$OUT"
chmod +x "$OUT"
echo "Built insert_dylib at pinned revision $PIN: $OUT"
