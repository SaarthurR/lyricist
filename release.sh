#!/bin/sh
# ./release.sh 1.2 "What is new, in one line."  Publishes a version that every installed Lyricist picks up by itself.
# Needs the signing certificate and the Sparkle key in this Mac's keychain (account "lyricist").
set -e
cd "$(dirname "$0")"
version=$1 notes=$2
[ -n "$version" ] && [ -n "$notes" ] || { echo 'usage: ./release.sh 1.2 "What is new."'; exit 1; }
[ "$(git branch --show-current)" = main ] && [ -z "$(git status --porcelain)" ] || { echo "Commit everything on main first."; exit 1; }
gh release view "v$version" >/dev/null 2>&1 && { echo "v$version is already out."; exit 1; }
./check
project=Lyricist.xcodeproj/project.pbxproj
number=$(( $(sed -n 's/.*CURRENT_PROJECT_VERSION = \([0-9]*\);.*/\1/p' $project | head -1) + 1 ))
sed -i '' "s/CURRENT_PROJECT_VERSION = [0-9]*;/CURRENT_PROJECT_VERSION = $number;/; s/MARKETING_VERSION = [0-9.]*;/MARKETING_VERSION = $version;/" $project
SIGN="${SIGN:-Atticus Local Signing}" ./build.sh
./installer/dmg.sh  # for people; installed apps update from the zip
zip=build/Lyricist.zip url=https://github.com/SaarthurR/lyricist/releases/download/v$version/Lyricist.zip
rm -f $zip; ditto -c -k --sequesterRsrc --keepParent build/Build/Products/Release/Lyricist.app $zip
sign=$(find build/SourcePackages/artifacts -path '*Sparkle/bin/sign_update' | head -1)
signature=$("$sign" --account lyricist $zip)
python3 - "$version" "$number" "$notes" "$url" "$signature" <<'P'
import sys, html, email.utils
version, number, notes, url, signature = sys.argv[1:]
open("docs/appcast.xml", "w").write(f'''<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Lyricist</title>
    <item>
      <title>{version}</title>
      <pubDate>{email.utils.formatdate()}</pubDate>
      <sparkle:version>{number}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
      <description>{html.escape(notes)}</description>
      <enclosure url="{url}" type="application/octet-stream" {signature}/>
    </item>
  </channel>
</rss>
''')
P
git add $project docs/appcast.xml && git commit -qm "Lyricist $version"
# The download goes up and is checked before the feed names it, so no app is ever sent to a missing or broken file.
git push -q origin "HEAD:refs/tags/v$version"
gh release create "v$version" $zip build/Lyricist.dmg --latest --title "Lyricist $version" --notes "$notes"
curl -fsSL --retry 5 --retry-all-errors -o build/published.zip "$url"
cmp $zip build/published.zip
git push -q origin main
for i in $(seq 60); do curl -fs "https://saarthurr.github.io/lyricist/appcast.xml?$i" | cmp -s - docs/appcast.xml && { echo "Lyricist $version is out."; exit 0; }; sleep 5; done
echo "The feed is pushed but not live yet: check https://saarthurr.github.io/lyricist/appcast.xml"; exit 1
