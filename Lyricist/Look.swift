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

enum GlowMove: String, CaseIterable {
    case breathe, beat, flow, ambient
    var name: String { rawValue.capitalized }
    var tip: String {
        switch self {
        case .beat: "Pushes out on each kick"
        case .breathe: "Swells with the music"
        case .flow: "The music runs along the edge"
        case .ambient: "Moves by itself"
        }
    }
}

/// Everything settings can change. Saved as it changes.
struct Look: DynamicProperty {
    @AppStorage("showLyrics") var showLyrics = true
    @AppStorage("showCover") var showCover = true
    @AppStorage("wordStyle") var wordStyle = WordStyle.smooth
    @AppStorage("lyricSize") var lyricSize = 1.0
    @AppStorage("background") var background = BackgroundColor.album  // 0xRRGGBB, or the album's colors
    @AppStorage("drift") var drift = 20.0  // seconds per drift, 0 = still
    @AppStorage("glowOn") var glowOn = false  // off until the welcome screen asked, because it needs a permission
    @AppStorage("glowAsked") var glowAsked = false
    @AppStorage("glowAmbient") var glowAmbient = false  // the picked style over a soft halo, moving by itself instead of with the music
    @AppStorage("glowFollows") var glowFollows = GlowMove.breathe
    @AppStorage("glowDrift") var glowDrift = 0.6  // how fast Ambient moves, 0 = still
    @AppStorage("glowSpeed") var glowSpeed = 1.0
    @AppStorage("glowStyle") var glowStyle = GlowStyle.wave
    @AppStorage("glowAmount") var glowAmount = 0.34
    @AppStorage("glowReach") var glowReach = 0.34
    @AppStorage("glowReaction") var glowReaction = 0.28
    @AppStorage("glowSnap") var glowSnap = 0.635  // how fast the glow lets go after a hit; past this it turns into a spike (GlowMotion.spikesFrom)

    var glowMove: GlowMove {
        get { glowAmbient ? .ambient : glowFollows }
        nonmutating set { if newValue == .ambient { glowAmbient = true } else { (glowFollows, glowAmbient) = (newValue, false) } }
    }

    var layout: StageLayout {
        get { StageLayout(cover: showCover, lyrics: showLyrics) }
        nonmutating set { (showCover, showLyrics) = (newValue.hasCover, newValue.hasLyrics) }
    }

    /// Back to the values above. The glow stays on or off: that is a permission, not a taste.
    func reset() {
        let saved = UserDefaults.standard.dictionaryRepresentation().filter { Self.tastes.contains($0.key) }
        guard !saved.isEmpty else { return }  // a second reset must not lose what the first one kept
        UserDefaults.standard.set(saved, forKey: Self.kept)
        for key in Self.tastes { UserDefaults.standard.removeObject(forKey: key) }
    }

    var canUndoReset: Bool { UserDefaults.standard.dictionary(forKey: Self.kept) != nil }
    func undoReset() {
        guard let saved = UserDefaults.standard.dictionary(forKey: Self.kept) else { return }
        for key in Self.tastes { UserDefaults.standard.set(saved[key], forKey: key) }
        UserDefaults.standard.removeObject(forKey: Self.kept)
    }

    private static let kept = "beforeReset"
    private static let tastes = ["showLyrics", "showCover", "wordStyle", "lyricSize", "background", "drift", "glowAmbient", "glowFollows", "glowDrift", "glowSpeed", "glowStyle", "glowAmount", "glowReach", "glowReaction", "glowSnap"]
}
