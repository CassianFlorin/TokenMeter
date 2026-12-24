#!/usr/bin/env bash
# Download Sparkle 2 release tooling (generate_keys, sign_update) + Sparkle.framework
# into vendor/Sparkle with pinned SHA-256 verification.
set -euo pipefail

VERSION="2.10.1"
SHA256="1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/vendor/Sparkle"
if [[ "$(cat "$DEST/.version" 2>/dev/null || true)" == "$VERSION" && -d "$DEST/Sparkle.framework" && -x "$DEST/bin/sign_update" ]]; then
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

URL="https://github.com/sparkle-project/Sparkle/releases/download/$VERSION/Sparkle-$VERSION.tar.xz"
echo "==> Downloading Sparkle $VERSION"
curl -fsSL --retry 3 -o "$TMP/sparkle.tar.xz" "$URL"
echo "$SHA256  $TMP/sparkle.tar.xz" | shasum -a 256 -c - >/dev/null \
  || { echo "error: Sparkle archive SHA-256 mismatch" >&2; exit 1; }

mkdir -p "$TMP/x"
tar -xJf "$TMP/sparkle.tar.xz" -C "$TMP/x"
rm -rf "$DEST"
mkdir -p "$DEST"
ditto "$TMP/x/Sparkle.framework" "$DEST/Sparkle.framework"
ditto "$TMP/x/bin" "$DEST/bin"
echo "$VERSION" > "$DEST/.version"
echo "Sparkle $VERSION ready at vendor/Sparkle"
