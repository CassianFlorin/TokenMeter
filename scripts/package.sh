#!/usr/bin/env bash
# Build → Developer ID sign (Hardened Runtime) → Apple Notarize → Staple → DMG + ZIP + SHA256.
# Runs identically locally and in GitHub Actions (.github/workflows/release.yml).
#
# Usage:
#   scripts/package.sh 1.0.0
#   scripts/package.sh --check 1.0.0
#
# Required for signing:
#   A "Developer ID Application" identity (with private key) in the active keychain.
#   Override team ID via APPLE_TEAM_ID (default: HU729D6ML5).
#
# Required for Apple notarization (App Store Connect API key):
#   NOTARY_KEY_PATH   path to AuthKey_XXXXXXXXXX.p8
#   NOTARY_KEY_ID     App Store Connect API Key ID
#   NOTARY_ISSUER_ID  App Store Connect Issuer UUID
#
# Without notarization env vars (local dev only), artifacts are suffixed "-unnotarized".
set -euo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check" ]]; then
  CHECK_ONLY=1
  shift
fi

VERSION="${1:?usage: scripts/package.sh [--check] <version>}"

die() { echo "error: $*" >&2; exit 1; }

[[ "$VERSION" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]?)\.(0|[1-9][0-9]?)$ ]] \
  || die "version must be X.Y.Z without a leading v (got '$VERSION')."

V_MAJ=${BASH_REMATCH[1]}
V_MIN=${BASH_REMATCH[2]}
V_PAT=${BASH_REMATCH[3]}
BUILD_NUM=$(( V_MAJ * 10000 + V_MIN * 100 + V_PAT ))

if [[ "$CHECK_ONLY" == "1" ]]; then
  echo "ok: $VERSION -> build $BUILD_NUM"
  exit 0
fi

APP="TokenMeter"
BUNDLE_ID="${BUNDLE_ID:-com.cassianflorin.tokenmeter}"
TEAM_ID="${APPLE_TEAM_ID:-HU729D6ML5}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT="$ROOT/dist"
APP_DIR="$OUT/$APP.app"
rm -rf "$OUT"
mkdir -p "$OUT"

IDENTITY="$(security find-identity -v -p codesigning | grep -o "\"Developer ID Application: [^\"]*($TEAM_ID)\"" | head -1 | tr -d '"' || true)"
if [[ -z "$IDENTITY" ]]; then
  # Fallback to any Developer ID Application identity if APPLE_TEAM_ID wasn't overridden
  IDENTITY="$(security find-identity -v -p codesigning | grep -o "\"Developer ID Application: [^\"]*\"" | head -1 | tr -d '"' || true)"
fi
[[ -n "$IDENTITY" ]] || die "no 'Developer ID Application' identity with a private key found in keychain"
echo "==> Using signing identity: $IDENTITY"

echo "==> Building $APP v$VERSION ($BUILD_NUM) [release]"
swift build -c release

BIN_PATH="$ROOT/.build/release/$APP"
[[ -f "$BIN_PATH" ]] || die "missing compiled binary at $BIN_PATH"

echo "==> Assembling $APP.app bundle"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/$APP"
chmod +x "$APP_DIR/Contents/MacOS/$APP"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>${APP}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUM}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "==> Signing $APP.app (Developer ID + Hardened Runtime + Timestamp)"
codesign --force --deep --options runtime --timestamp --sign "$IDENTITY" "$APP_DIR"

echo "==> Verifying signature"
SIG="$(codesign -d --verbose=2 "$APP_DIR" 2>&1)"
echo "$SIG" | grep -E "Authority=Developer ID Application|TeamIdentifier|flags=" || true
echo "$SIG" | grep -q "flags=.*runtime" || die "hardened runtime not enabled (notarization would fail)"
echo "$SIG" | grep -q "Authority=Developer ID Application" || die "not signed with Developer ID Application"
codesign --verify --deep --strict --verbose=1 "$APP_DIR"

NOTARIZE=1
if [[ -z "${NOTARY_KEY_PATH:-}" || -z "${NOTARY_KEY_ID:-}" || -z "${NOTARY_ISSUER_ID:-}" ]]; then
  NOTARIZE=0
  echo "!! No notarization credentials: artifacts are signed but NOT notarized."
  echo "!! Gatekeeper will block them on other Macs. Do not publish unnotarized builds."
fi

notarize() {
  xcrun notarytool submit "$1" \
    --key "$NOTARY_KEY_PATH" \
    --key-id "$NOTARY_KEY_ID" \
    --issuer "$NOTARY_ISSUER_ID" \
    --wait --timeout 60m
}

if [[ "$NOTARIZE" == "1" ]]; then
  echo "==> Notarizing $APP.app"
  ditto -c -k --keepParent "$APP_DIR" "$OUT/notarize.zip"
  notarize "$OUT/notarize.zip"
  rm -f "$OUT/notarize.zip"
  xcrun stapler staple "$APP_DIR"
fi

SUFFIX=""
[[ "$NOTARIZE" == "1" ]] || SUFFIX="-unnotarized"

echo "==> Creating ZIP archive"
ditto -c -k --keepParent "$APP_DIR" "$OUT/$APP-$VERSION$SUFFIX.zip"

echo "==> Creating signed DMG installer"
STAGE="$OUT/stage"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$APP_DIR" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
DMG="$OUT/$APP-$VERSION$SUFFIX.dmg"
hdiutil create -volname "$APP" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

codesign --force --sign "$IDENTITY" --timestamp "$DMG"

if [[ "$NOTARIZE" == "1" ]]; then
  echo "==> Notarizing DMG"
  notarize "$DMG"
  xcrun stapler staple "$DMG"

  echo "==> Gatekeeper & Stapler verification"
  spctl -a -vvv -t open --context context:primary-signature "$DMG" 2>&1 | tail -5
  spctl -a -vvv -t execute "$APP_DIR" 2>&1 | tail -5
  for i in 1 2 3; do
    xcrun stapler validate "$DMG" && break
    [[ "$i" == "3" ]] && exit 1
    sleep 10
  done
fi

(cd "$OUT" && shasum -a 256 "$APP-$VERSION$SUFFIX.dmg" "$APP-$VERSION$SUFFIX.zip" > "$APP-$VERSION$SUFFIX.sha256")

echo
echo "==> Done! Release artifacts in dist/:"
ls -lh "$OUT/$APP-$VERSION$SUFFIX".*
