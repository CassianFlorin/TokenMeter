#!/usr/bin/env bash
# Build → Embed Sparkle 2 → Developer ID sign (inside-out, Hardened Runtime)
# → Apple Notarize → Staple → ZIP + EdDSA appcast.xml + DMG + SHA256.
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
# Required for Sparkle 2 in-app update feed (appcast.xml):
#   SPARKLE_KEY_PATH  path to exported EdDSA private key (scripts/setup-update-key.sh)
set -euo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check" ]]; then
  CHECK_ONLY=1
  shift
fi

VERSION="${1:?usage: scripts/package.sh [--check] <version>}"

die() { echo "error: $*" >&2; exit 1; }

if [[ "$VERSION" == *-* ]]; then
  die "no pre-release suffixes allowed (got '$VERSION') so Sparkle CFBundleVersion stays monotonic."
fi
[[ "$VERSION" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]?)\.(0|[1-9][0-9]?)$ ]] \
  || die "version must be X.Y.Z without a leading v, Y and Z in 0-99 (got '$VERSION')."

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
REPO_URL="https://github.com/${GITHUB_REPOSITORY:-CassianFlorin/TokenMeter}"
FEED_URL="${REPO_URL}/releases/latest/download/appcast.xml"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PUB_KEY_FILE="$ROOT/scripts/sparkle-public-key.txt"
SPARKLE_PUBLIC_ED_KEY="${SPARKLE_PUBLIC_ED_KEY:-$(tr -d '[:space:]' < "$PUB_KEY_FILE" 2>/dev/null || true)}"

OUT="$ROOT/dist"
APP_DIR="$OUT/$APP.app"
rm -rf "$OUT"
mkdir -p "$OUT"

IDENTITY="$(security find-identity -v -p codesigning | grep -o "\"Developer ID Application: [^\"]*($TEAM_ID)\"" | head -1 | tr -d '"' || true)"
if [[ -z "$IDENTITY" ]]; then
  IDENTITY="$(security find-identity -v -p codesigning | grep -o "\"Developer ID Application: [^\"]*\"" | head -1 | tr -d '"' || true)"
fi
[[ -n "$IDENTITY" ]] || die "no 'Developer ID Application' identity with a private key found in keychain"
echo "==> Using signing identity: $IDENTITY"

BUILD_ARCH="${BUILD_ARCH:-arm64}"
echo "==> Building $APP v$VERSION ($BUILD_NUM) [release, arch=$BUILD_ARCH]"
swift build -c release --arch "$BUILD_ARCH"

BIN_DIR="$(swift build -c release --arch "$BUILD_ARCH" --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP"
[[ -f "$BIN_PATH" ]] || die "missing compiled binary at $BIN_PATH"
echo "==> Binary architecture: $(lipo -info "$BIN_PATH" 2>&1 || file "$BIN_PATH")"

echo "==> Assembling $APP.app bundle + Sparkle.framework"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$APP_DIR/Contents/Frameworks"
cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/$APP"
chmod +x "$APP_DIR/Contents/MacOS/$APP"

if [[ ! -f "$ROOT/Resources/AppIcon.icns" && -x "$ROOT/scripts/make-appicon.sh" ]]; then
  "$ROOT/scripts/make-appicon.sh"
fi
[[ -f "$ROOT/Resources/AppIcon.icns" ]] || die "missing Resources/AppIcon.icns"
cp "$ROOT/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

SPARKLE_SRC="$BIN_DIR/Sparkle.framework"
if [[ ! -d "$SPARKLE_SRC" ]]; then
  SPARKLE_SRC="$ROOT/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
fi
[[ -d "$SPARKLE_SRC" ]] || die "Sparkle.framework not found in SwiftPM build output"
ditto "$SPARKLE_SRC" "$APP_DIR/Contents/Frameworks/Sparkle.framework"
# Non-sandboxed app: remove unused XPC services so fewer nested binaries need signing/notarization
rm -rf "$APP_DIR/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" \
       "$APP_DIR/Contents/Frameworks/Sparkle.framework/XPCServices"

SPARKLE_PLIST=""
if [[ -n "$SPARKLE_PUBLIC_ED_KEY" ]]; then
  SPARKLE_PLIST=$(cat <<SP
    <key>SUFeedURL</key>
    <string>${FEED_URL}</string>
    <key>SUPublicEDKey</key>
    <string>${SPARKLE_PUBLIC_ED_KEY}</string>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SURequireSignedFeed</key>
    <true/>
    <key>SUVerifyUpdateBeforeExtraction</key>
    <true/>
SP
)
fi

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh-Hans</string>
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
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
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
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Cassian Florin. MIT License.</string>
${SPARKLE_PLIST}
</dict>
</plist>
EOF

echo "==> Signing $APP.app inside-out (Developer ID + Hardened Runtime + Timestamp)"
SIGN_ARGS=(--force --options runtime --timestamp --sign "$IDENTITY")
SPARKLE_FW="$APP_DIR/Contents/Frameworks/Sparkle.framework"
codesign "${SIGN_ARGS[@]}" "$SPARKLE_FW/Versions/B/Autoupdate"
codesign "${SIGN_ARGS[@]}" "$SPARKLE_FW/Versions/B/Updater.app"
codesign "${SIGN_ARGS[@]}" "$SPARKLE_FW"
codesign "${SIGN_ARGS[@]}" "$APP_DIR"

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
ZIP_NAME="$APP-$VERSION$SUFFIX.zip"
ditto -c -k --keepParent "$APP_DIR" "$OUT/$ZIP_NAME"

if [[ -n "${SPARKLE_KEY_PATH:-}" ]]; then
  echo "==> Generating & signing Sparkle appcast.xml"
  [[ -n "$SPARKLE_PUBLIC_ED_KEY" ]] || die "scripts/sparkle-public-key.txt is empty (run scripts/setup-update-key.sh)"
  "$ROOT/scripts/fetch-sparkle.sh"
  SIGN_UPDATE="$ROOT/vendor/Sparkle/bin/sign_update"
  ED_SIG="$("$SIGN_UPDATE" --ed-key-file "$SPARKLE_KEY_PATH" "$OUT/$ZIP_NAME")"
  [[ "$ED_SIG" == *edSignature=* ]] || die "sign_update failed for $ZIP_NAME"

  PREV_TAG="$(git describe --tags --abbrev=0 --match 'v*' HEAD^ 2>/dev/null || true)"
  CHANGES="$(git log --no-merges --format=%s ${PREV_TAG:+"$PREV_TAG..HEAD"} | head -n 30)"

  VERSION="$VERSION" BUILD_NUM="$BUILD_NUM" ED_SIG="$ED_SIG" CHANGES="$CHANGES" \
  REPO_URL="$REPO_URL" ZIP_NAME="$ZIP_NAME" python3 - > "$OUT/appcast.xml" <<'PY'
import os, html
from email.utils import formatdate
e = os.environ
v, repo = e["VERSION"], e["REPO_URL"]
items = "".join(f"<li>{html.escape(l)}</li>" for l in e["CHANGES"].splitlines() if l.strip())
notes = f"<h3>TokenMeter {v}</h3><ul>{items}</ul>" \
        f'<p><a href="{repo}/releases/tag/v{v}">完整更新说明 / Release Notes</a></p>'
print(f'''<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>TokenMeter</title>
    <item>
      <title>TokenMeter {v}</title>
      <pubDate>{formatdate(usegmt=True)}</pubDate>
      <sparkle:version>{e["BUILD_NUM"]}</sparkle:version>
      <sparkle:shortVersionString>{v}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>{repo}/releases/tag/v{v}</sparkle:fullReleaseNotesLink>
      <description><![CDATA[{notes}]]></description>
      <enclosure url="{repo}/releases/download/v{v}/{e["ZIP_NAME"]}" type="application/octet-stream" {e["ED_SIG"]}/>
    </item>
  </channel>
</rss>''')
PY
  xmllint --noout "$OUT/appcast.xml"
  "$SIGN_UPDATE" --ed-key-file "$SPARKLE_KEY_PATH" "$OUT/appcast.xml"
  "$SIGN_UPDATE" --ed-key-file "$SPARKLE_KEY_PATH" --verify "$OUT/appcast.xml" >/dev/null
  echo "==> Verified EdDSA signature on appcast.xml"
fi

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

(cd "$OUT" && shasum -a 256 "$APP-$VERSION$SUFFIX.dmg" "$ZIP_NAME" > "$APP-$VERSION$SUFFIX.sha256")

echo
echo "==> Done! Release artifacts in dist/:"
ls -lh "$OUT/$APP-$VERSION$SUFFIX".* ${SPARKLE_KEY_PATH:+"$OUT/appcast.xml"}
