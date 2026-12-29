"""What must stay the same between versions, or installed apps break: updates, permissions, saved settings, the web page's copy of the app."""
import plistlib, re, unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).parent.parent
read = lambda path: (ROOT / path).read_text()
PROJECT, LOOK, LIVE = read("Lyricist.xcodeproj/project.pbxproj"), read("Lyricist/Look.swift"), read("docs/live.js")
INFO = plistlib.loads((ROOT / "Lyricist/Support/Info.plist").read_bytes())
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"


def one(pattern, text):
    found = set(re.findall(pattern, text))
    assert len(found) == 1, f"{pattern}: {found}"
    return found.pop()


class Updates(unittest.TestCase):
    def test_installed_apps_can_still_update(self):
        self.assertEqual(INFO["SUFeedURL"], "https://saarthurr.github.io/lyricist/appcast.xml")
        self.assertEqual(INFO["SUPublicEDKey"], "+nC6yv7rrhQRV7Bq+kQL8plpoElRkaRdmxsWQNR6ll0=")
        self.assertEqual(one(r"PRODUCT_BUNDLE_IDENTIFIER = ([\w.]+);", PROJECT), "com.saarthranka.lyricist")

    def test_feed_names_this_build(self):
        item = ET.parse(ROOT / "docs/appcast.xml").find("channel/item")
        version, file = item.findtext(SPARKLE + "shortVersionString"), item.find("enclosure")
        self.assertLessEqual(int(item.findtext(SPARKLE + "version")), int(one(r"CURRENT_PROJECT_VERSION = (\d+);", PROJECT)))
        self.assertEqual(file.get("url"), f"https://github.com/SaarthurR/lyricist/releases/download/v{version}/Lyricist.zip")
        self.assertEqual(len(file.get(SPARKLE + "edSignature")), 88)
        self.assertGreater(int(file.get("length")), 1_000_000)


class Permissions(unittest.TestCase):
    def test_macos_can_ask(self):
        self.assertTrue(INFO["NSAppleEventsUsageDescription"] and INFO["NSAudioCaptureUsageDescription"])
        rights = plistlib.loads((ROOT / "Lyricist/Support/Lyricist.entitlements").read_bytes())
        self.assertTrue(rights["com.apple.security.automation.apple-events"])
        self.assertTrue(rights["com.apple.security.cs.disable-library-validation"])


class Settings(unittest.TestCase):
    KEYS = "showLyrics showCover wordStyle lyricSize background drift glowOn glowAsked glowAmbient glowFollows glowDrift glowSpeed glowStyle glowAmount glowReach glowReaction glowSnap".split()

    def test_saved_settings_keep_their_names(self):
        missing = set(self.KEYS) - set(re.findall(r'@AppStorage\("(\w+)"\)', LOOK))
        self.assertFalse(missing, "renaming a setting resets it for everyone")

    def test_web_page_starts_like_the_app(self):
        fresh = dict(re.findall(r"(\w+):([^,]+)", one(r"FRESH=\{(.+?)\}", LIVE)))
        for page, app in dict(size="lyricSize", drift="drift", amount="glowAmount", reach="glowReach", react="glowReaction", snap="glowSnap", move="glowDrift").items():
            self.assertEqual(float(fresh[page]), float(one(rf'"{app}"\) var \w+ = ([\d.]+)', LOOK)), app)

    def test_glow_styles_keep_their_order(self):
        cases = one(r"enum GlowStyle: Int, CaseIterable \{\s*case (.+)", read("Lyricist/Glow/MusicGlowView.swift")).split(", ")
        self.assertEqual(cases[:7], "wave liquid swells ribbon smoke lights ambient".split(), "the number is what is saved: add new ones at the end")
        shader = read("Lyricist/Glow/MusicGlow.metal")
        for number, name in enumerate(cases[1:], 1):
            self.assertRegex(shader, rf"(?i)style == {number}\) \{{\s*// {name}")


class Licenses(unittest.TestCase):
    def test_every_named_license_is_here(self):
        for name in re.findall(r"`([\w.-]+\.txt)`", read("licenses/README.md")):
            self.assertTrue((ROOT / "licenses" / name).exists(), name)


if __name__ == "__main__":
    unittest.main()
