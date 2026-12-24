#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${TOKENMETER_VERSION:-1.0.0}"
BUILD_NUMBER="${TOKENMETER_BUILD:-10000}"
CREATE_ARCHIVE="${TOKENMETER_ARCHIVE:-0}"
FEED_URL="https://github.com/${GITHUB_REPOSITORY:-CassianFlorin/TokenMeter}/releases/latest/download/appcast.xml"
PUB_KEY_FILE="$ROOT_DIR/scripts/sparkle-public-key.txt"
SPARKLE_PUBLIC_ED_KEY="${SPARKLE_PUBLIC_ED_KEY:-$(tr -d '[:space:]' < "$PUB_KEY_FILE" 2>/dev/null || true)}"

echo "Building TokenMeter v${VERSION} (release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/TokenMeter"
APP_DIR="$ROOT_DIR/dist/TokenMeter.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$APP_DIR/Contents/Frameworks"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/TokenMeter"
chmod +x "$APP_DIR/Contents/MacOS/TokenMeter"

if [[ ! -f "$ROOT_DIR/Resources/AppIcon.icns" && -x "$ROOT_DIR/scripts/make-appicon.sh" ]]; then
  "$ROOT_DIR/scripts/make-appicon.sh"
fi
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi

# Embed Sparkle.framework (keep symlinks intact via ditto; strip unused XPC services for non-sandboxed app)
SPARKLE_SRC="$BIN_DIR/Sparkle.framework"
if [[ ! -d "$SPARKLE_SRC" ]]; then
  SPARKLE_SRC="$ROOT_DIR/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
fi
if [[ -d "$SPARKLE_SRC" ]]; then
  ditto "$SPARKLE_SRC" "$APP_DIR/Contents/Frameworks/Sparkle.framework"
  rm -rf "$APP_DIR/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" \
         "$APP_DIR/Contents/Frameworks/Sparkle.framework/XPCServices"
fi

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

cat > "$APP_DIR/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh-Hans</string>
    <key>CFBundleExecutable</key>
    <string>TokenMeter</string>
    <key>CFBundleIdentifier</key>
    <string>com.cassianflorin.tokenmeter</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>TokenMeter</string>
    <key>CFBundleDisplayName</key>
    <string>TokenMeter</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
${SPARKLE_PLIST}
</dict>
</plist>
EOF

# Ad-hoc sign inside out for local builds
if [[ -d "$APP_DIR/Contents/Frameworks/Sparkle.framework" ]]; then
  SPARKLE_FW="$APP_DIR/Contents/Frameworks/Sparkle.framework"
  codesign --force --sign - "$SPARKLE_FW/Versions/B/Autoupdate" 2>/dev/null || true
  codesign --force --sign - "$SPARKLE_FW/Versions/B/Updater.app" 2>/dev/null || true
  codesign --force --sign - "$SPARKLE_FW" 2>/dev/null || true
fi
codesign --force --sign - "$APP_DIR" 2>/dev/null || true
echo "Built app bundle at: $APP_DIR"

if [[ "$CREATE_ARCHIVE" == "1" ]]; then
    ARCH="$(uname -m)"
    ZIP_PATH="$ROOT_DIR/dist/TokenMeter-v${VERSION}-macos-${ARCH}.zip"
    rm -f "$ZIP_PATH"
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"
    shasum -a 256 "$ZIP_PATH" > "${ZIP_PATH}.sha256"
    echo "Created archive: $ZIP_PATH"
fi
