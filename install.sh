#!/bin/sh
# Builds Lyricist and puts it in /Applications. Needs Xcode 26 and an Apple silicon Mac on macOS 15 or later.
# SIGN="My Certificate" ./install.sh keeps macOS permissions between builds; without it each build asks again.
set -e
cd "$(dirname "$0")"
./build.sh
app=build/Build/Products/Release/Lyricist.app
if pgrep -xq Lyricist; then osascript -e 'quit app "Lyricist"'; sleep 1; fi
rm -rf /Applications/Lyricist.app
ditto "$app" /Applications/Lyricist.app
echo "Installed. Open Lyricist from Applications."
