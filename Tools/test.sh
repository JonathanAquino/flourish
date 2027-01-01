#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
plutil -lint Keyboard/Info.plist Glide.xcodeproj/project.pbxproj
test "$(plutil -extract NSExtension.NSExtensionAttributes.RequestsOpenAccess raw Keyboard/Info.plist)" = false
if grep -En 'URLSession|NSURLConnection|import Network|UserDefaults|import WebKit' Shared/*.swift Keyboard/*.swift App/*.swift; then
    echo 'Review potential external data channel'
    exit 1
fi
# Clipboard writes are restricted to the explicit report export action in the host app.
if grep -En 'UIPasteboard' Shared/*.swift Keyboard/*.swift; then exit 1; fi
test "$(grep -h 'UIPasteboard' App/*.swift | wc -l)" -eq 1
grep -q 'UIPasteboard.general.setItems' App/Glide.swift
swiftc -frontend -parse App/Glide.swift Keyboard/*.swift Shared/*.swift
swiftc -target "$(uname -m)-apple-macosx15.0" -parse-as-library -O -module-cache-path "${TMPDIR:-/tmp}/glide-mac-modules" Shared/*.swift Tests/main.swift -o "$out/check"
"$out/check"
if xcrun --sdk iphonesimulator --show-sdk-path >/dev/null 2>&1; then
    xcodebuild -project Glide.xcodeproj -target Glide -configuration Debug -sdk iphonesimulator SYMROOT="$out/build" OBJROOT="$out/objects" CODE_SIGNING_ALLOWED=NO build
    app="$out/build/Debug-iphonesimulator/Glide.app"
    for bundle in "$app" "$app/PlugIns/GlideKeys.appex"; do
        assetutil --info "$bundle/Assets.car" | grep -Eq '"Name"[[:space:]]*:[[:space:]]*"FlourishMark"' || {
            echo "FlourishMark missing from $bundle" >&2
            exit 1
        }
    done
else
    echo "iOS simulator SDK unavailable. Skipping iOS compilation."
fi
