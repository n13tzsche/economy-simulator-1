#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="Taxi 0.11 PREVIEW.app/Contents"
mkdir -p "$app/MacOS"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Taxi</string>
<key>CFBundleIdentifier</key><string>local.tomasz.taxi.preview.v011</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleName</key><string>Taxi 0.11 PREVIEW</string>
<key>CFBundleShortVersionString</key><string>0.11</string>
</dict></plist>
PLIST
swiftc -module-cache-path .cache Model.swift Taxi.swift -o "$app/MacOS/Taxi"
codesign --force --sign - "Taxi 0.11 PREVIEW.app"
