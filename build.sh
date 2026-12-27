#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="Taxi PREVIEW.app/Contents"
mkdir -p "$app/MacOS"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Taxi</string>
<key>CFBundleIdentifier</key><string>local.tomasz.taxi.preview</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleName</key><string>Taxi PREVIEW</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
</dict></plist>
PLIST
swiftc -module-cache-path .cache Model.swift Taxi.swift -o "$app/MacOS/Taxi"
codesign --force --sign - "Taxi PREVIEW.app"
