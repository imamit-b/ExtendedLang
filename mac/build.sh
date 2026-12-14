#!/usr/bin/env bash
# Build ExtendedLang.app (menu-bar app) into mac/build/.
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(cd .. && pwd)"

swift build -c release
APP=build/ExtendedLang.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/ExtendedLang "$APP/Contents/MacOS/ExtendedLang"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.extendedlang.app</string>
  <key>CFBundleName</key><string>ExtendedLang</string>
  <key>CFBundleExecutable</key><string>ExtendedLang</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSScreenCaptureUsageDescription</key><string>ExtendedLang listens to system audio to show subtitles.</string>
  <key>LCServerScript</key><string>${ROOT}/server/run.sh</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP"
