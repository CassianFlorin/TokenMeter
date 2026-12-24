#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${TOKENMETER_VERSION:-1.0.0}"
BUILD_NUMBER="${TOKENMETER_BUILD:-1}"
CREATE_ARCHIVE="${TOKENMETER_ARCHIVE:-0}"

echo "Building TokenMeter v${VERSION} (release)..."
swift build -c release

BIN_PATH="$ROOT_DIR/.build/release/TokenMeter"
APP_DIR="$ROOT_DIR/dist/TokenMeter.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/TokenMeter"
chmod +x "$APP_DIR/Contents/MacOS/TokenMeter"

cat > "$APP_DIR/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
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
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_DIR" 2>/dev/null || true
echo "Built app bundle at: $APP_DIR"

if [[ "$CREATE_ARCHIVE" == "1" ]]; then
    ARCH="$(uname -m)"
    ZIP_PATH="$ROOT_DIR/dist/TokenMeter-v${VERSION}-macos-${ARCH}.zip"
    rm -f "$ZIP_PATH"
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"
    shasum -a 256 "$ZIP_PATH" > "${ZIP_PATH}.sha256"
    echo "Created archive: $ZIP_PATH"
fi
