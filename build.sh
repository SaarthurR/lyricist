#!/bin/sh
# Builds and signs build/Build/Products/Release/Lyricist.app. SIGN="My Certificate" picks the certificate.
set -e
cd "$(dirname "$0")"
xcodebuild -project Lyricist.xcodeproj -scheme Lyricist -configuration Release -derivedDataPath build ARCHS=arm64 -quiet build
app=build/Build/Products/Release/Lyricist.app
sparkle=$app/Contents/Frameworks/Sparkle.framework/Versions/B
strip -S "$app/Contents/MacOS/Lyricist"  # debug symbols name the folders of the Mac that built it
# From the inside out: signing with --deep would put Lyricist's permissions on the updater's helpers too.
for part in "$sparkle/XPCServices/Installer.xpc" "$sparkle/XPCServices/Downloader.xpc" "$sparkle/Autoupdate" "$sparkle/Updater.app" "$app/Contents/Frameworks/Sparkle.framework"; do
  codesign --force --options runtime --preserve-metadata=entitlements --sign "${SIGN:--}" "$part"
done
codesign --force --options runtime --entitlements Lyricist/Support/Lyricist.entitlements --sign "${SIGN:--}" "$app"
codesign --verify --deep --strict "$app"
