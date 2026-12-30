#!/bin/sh
set -eu
cd "$(dirname "$0")"
bundle="Taxi 0.38 PREVIEW.app"
mkdir -p .build
stage="$(mktemp -d ".build/stage-v038.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
staged_app="$stage/$bundle"
# Compile before creating the .app directory so LaunchServices/Spotlight never indexes an incomplete bundle without an executable.
swiftc -module-cache-path .cache Weather.swift Model.swift Results.swift Presentation.swift Taxi.swift -o "$stage/Taxi"
mkdir -p "$staged_app/Contents/MacOS"
mv "$stage/Taxi" "$staged_app/Contents/MacOS/Taxi"
cat > "$staged_app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Taxi</string>
<key>CFBundleIdentifier</key><string>local.tomasz.taxi.preview.v038</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleName</key><string>Taxi 0.38 PREVIEW</string>
<key>CFBundleShortVersionString</key><string>0.38</string>
</dict></plist>
PLIST
codesign --force --sign - "$staged_app"
rm -rf "$bundle"
mv "$staged_app" "$bundle"
touch "$bundle"
