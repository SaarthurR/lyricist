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
    @AppStorage("glowStyle") var glowStyle = GlowStyle.wave
    @AppStorage("glowAmount") var glowAmount = 0.18
    @AppStorage("glowReach") var glowReach = 0.48
    @AppStorage("glowReaction") var glowReaction = 0.14
}
