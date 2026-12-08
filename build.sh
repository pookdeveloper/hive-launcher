#!/usr/bin/env bash
# Builds HiveLauncher.app (menu bar app) and a release zip into ./build
# Usage: ./build.sh [version]   (default 0.1.0)
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-0.1.0}"
swift build -c release
APP=build/HiveLauncher.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/HiveLauncher "$APP/Contents/MacOS/HiveLauncher"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>HiveLauncher</string>
  <key>CFBundleIdentifier</key><string>io.github.pookdeveloper.hivelauncher</string>
  <key>CFBundleExecutable</key><string>HiveLauncher</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP" >/dev/null

ZIP="build/HiveLauncher-${VERSION}.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "Built $APP and $ZIP"
