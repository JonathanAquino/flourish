#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
app="$work/Flourish Practice.app"
bundle="$app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
swiftc -target arm64-apple-macosx15.0 -O -module-cache-path "${TMPDIR:-/tmp}/glide-mac-modules" Shared/*.swift Keyboard/Board.swift Mac/Preview.swift -o "$bundle/MacOS/FlourishPractice"
cp words.txt casing.txt emoji.txt Assets.xcassets/FlourishMark.imageset/Flourish.png "$bundle/Resources/"
cat > "$bundle/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Flourish Practice</string>
<key>CFBundleExecutable</key><string>FlourishPractice</string>
<key>CFBundleIdentifier</key><string>ca.jona.GlidePractice</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto --norsrc --noextattr "$app" "../Flourish Practice.app"
ditto -c -k --norsrc --keepParent "$app" "../Flourish-Practice.zip"
