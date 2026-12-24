#!/usr/bin/env bash
# Generate Resources/AppIcon.icns from scripts/render-icon.swift via sips + iconutil.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

MASTER="$TMP/icon-1024.png"
ICONSET="$TMP/AppIcon.iconset"
mkdir -p "$ICONSET" "$ROOT/Resources"

swift "$ROOT/scripts/render-icon.swift" "$MASTER"

for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$MASTER" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  dbl=$(( sz * 2 ))
  sips -z "$dbl" "$dbl" "$MASTER" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$ROOT/Resources/AppIcon.icns"
cp "$MASTER" "$ROOT/Resources/AppIcon-1024.png"
echo "Generated Resources/AppIcon.icns ($(stat -f%z "$ROOT/Resources/AppIcon.icns") bytes)"
