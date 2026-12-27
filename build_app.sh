#!/bin/bash
# Builds dist/GlassCommander.app. Files are copied over an existing bundle in place.
set -e
cd "$(dirname "$0")"

swift build -c release

APP="dist/GlassCommander.app"
mkdir -p "$APP/Contents/MacOS"
# swapped in under a new name: overwriting a running binary makes macOS kill the app
cp -f "$(swift build -c release --show-bin-path)/GlassCommander" "$APP/Contents/MacOS/GlassCommander.new"
mv -f "$APP/Contents/MacOS/GlassCommander.new" "$APP/Contents/MacOS/GlassCommander"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>GlassCommander</string>
    <key>CFBundleIdentifier</key>
    <string>local.glasscommander</string>
    <key>CFBundleName</key>
    <string>GlassCommander</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST
