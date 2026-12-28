#!/bin/sh
# installer/dmg.sh: packs the built app into build/Lyricist.dmg. Needs uv (https://docs.astral.sh/uv).
set -e
cd "$(dirname "$0")/.."
rm -f build/Lyricist.dmg
uvx --from dmgbuild==2.0.0 dmgbuild -s installer/dmg.py -D app=build/Build/Products/Release/Lyricist.app Lyricist build/Lyricist.dmg >/dev/null
