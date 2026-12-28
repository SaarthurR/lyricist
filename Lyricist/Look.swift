import SwiftUI

enum WordStyle: String, CaseIterable {
    case line, smooth, word
    var name: String {
        switch self {
        case .line: "Line"
        case .smooth: "Smooth"
        case .word: "Word"
        }
    }
}

/// Everything settings can change. Saved as it changes.
struct Look: DynamicProperty {
    @AppStorage("showLyrics") var showLyrics = true
    @AppStorage("wordStyle") var wordStyle = WordStyle.smooth
    @AppStorage("lyricSize") var lyricSize = 1.0
    @AppStorage("background") var background = BackgroundColor.album  // 0xRRGGBB, or the album's colors
    @AppStorage("drift") var drift = 20.0  // seconds per drift, 0 = still
    @AppStorage("glowOn") var glowOn = false  // off until the welcome screen asked, because it needs a permission
    @AppStorage("glowAsked") var glowAsked = false
    @AppStorage("glowAmbient") var glowAmbient = false  // the picked style over a soft halo, moving by itself instead of with the music
    @AppStorage("glowDrift") var glowDrift = 0.6  // how fast Ambient moves, 0 = still
    @AppStorage("glowStyle") var glowStyle = GlowStyle.wave
    @AppStorage("glowAmount") var glowAmount = 0.34
    @AppStorage("glowReach") var glowReach = 0.34
    @AppStorage("glowReaction") var glowReaction = 0.28
    @AppStorage("glowSnap") var glowSnap = 0.635  // how fast the glow lets go after a hit; past this it turns into a spike (GlowMotion.spikesFrom)

    /// Back to the values above. The glow stays on or off: that is a permission, not a taste.
    func reset() {
        for key in ["showLyrics", "wordStyle", "lyricSize", "background", "drift", "glowAmbient", "glowDrift", "glowStyle", "glowAmount", "glowReach", "glowReaction", "glowSnap"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
