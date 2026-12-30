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
    @AppStorage("coverMoves") var coverMoves = true
    @AppStorage("wordStyle") var wordStyle = WordStyle.smooth
    @AppStorage("lyricSize") var lyricSize = 1.0
    @AppStorage("background") var background = BackgroundColor.album  // 0xRRGGBB, or the album's colors
    @AppStorage("drift") var drift = 20.0  // seconds per drift, 0 = still
    @AppStorage("glowOn") var glowOn = false  // off until the welcome screen asked, because it needs a permission
    @AppStorage("glowAsked") var glowAsked = false
    @AppStorage("glowAmbient") var glowAmbient = false  // the picked style over a soft halo, moving by itself instead of with the music
    @AppStorage("glowFollows") var glowFollows = GlowMove.breathe
    @AppStorage("glowDrift") var glowDrift = 1.2  // how fast Ambient moves, 0 = still
    @AppStorage("glowSpeed") var glowSpeed = 1.9
    @AppStorage("glowStyle") var glowStyle = GlowStyle.wave
    @AppStorage("glowAmount") var glowAmount = 0.49
    @AppStorage("glowReach") var glowReach = 0.25
    @AppStorage("glowReaction") var glowReaction = 0.11
    @AppStorage("glowSnap") var glowSnap = 0.635  // how fast the glow lets go after a hit; past this it turns into a spike (GlowMotion.spikesFrom)

    @AppStorage("newsSeen") var newsSeen = 0  // the build whose new features were shown last, -1 = came in through the first run
    @AppStorage("turnHints") var turnHints = 0  // how often the cover showed that it turns; turning it once is enough

    var glowMove: GlowMove {
        get { glowAmbient ? .ambient : glowFollows }
        nonmutating set { if newValue == .ambient { glowAmbient = true } else { (glowFollows, glowAmbient) = (newValue, false) } }
    }

    var layout: StageLayout {
        get { StageLayout(cover: showCover, lyrics: showLyrics) }
        nonmutating set { (showCover, showLyrics) = (newValue.hasCover, newValue.hasLyrics) }
    }

    private var values: [String: Any] {
        ["showLyrics": showLyrics, "showCover": showCover, "coverMoves": coverMoves, "wordStyle": wordStyle.rawValue, "lyricSize": lyricSize, "background": background, "drift": drift,
         "glowAmbient": glowAmbient, "glowFollows": glowFollows.rawValue, "glowDrift": glowDrift, "glowSpeed": glowSpeed, "glowStyle": glowStyle.rawValue,
         "glowAmount": glowAmount, "glowReach": glowReach, "glowReaction": glowReaction, "glowSnap": glowSnap]
    }

    /// Writes down every setting at launch, also the untouched ones. An update that brings new defaults then changes nothing for anyone who has the app.
    static func settle() {
        let store = UserDefaults.standard
        let upTo25: [String: Any] = ["glowAmount": 0.34, "glowReach": 0.34, "glowReaction": 0.28, "glowDrift": 0.6, "glowSpeed": 1.0, "glowFollows": "beat"]
        let isOld = Look().glowAsked && !store.bool(forKey: "settled")
        for (key, value) in Look().values where store.object(forKey: key) == nil { store.set(isOld ? upTo25[key] ?? value : value, forKey: key) }
        store.set(true, forKey: "settled")
    }

    @MainActor static func reset() {  // the glow stays on or off: that is a permission, not a taste
        gliding?.finish()
        let store = UserDefaults.standard, before = Look().values
        for key in before.keys { store.removeObject(forKey: key) }
        let standard = Look().values
        if !NSDictionary(dictionary: before).isEqual(to: standard) { store.set(before, forKey: kept) }  // a second reset must not lose what the first one kept
        store.set(standard, forKey: fresh)
        glide(from: before, to: standard)
    }

    @MainActor static var offersUndo: Bool {  // until something is changed after the reset, also when the settings or the app were closed
        guard UserDefaults.standard.dictionary(forKey: kept) != nil, let standard = UserDefaults.standard.dictionary(forKey: fresh) else { return false }
        return gliding?.isRunning == true || NSDictionary(dictionary: Look().values).isEqual(to: standard)
    }
    @MainActor static func undoReset() {
        gliding?.finish()
        guard let saved = UserDefaults.standard.dictionary(forKey: kept) else { return }
        UserDefaults.standard.removeObject(forKey: kept)
        let before = Look().values
        glide(from: before, to: before.merging(saved) { $1 })
    }

    private static let kept = "beforeReset", fresh = "afterReset"
    @MainActor private static var gliding: Glide?
    @MainActor private static func glide(from before: [String: Any], to after: [String: Any]) {
        let store = UserDefaults.standard, sliders = ["glowAmount", "glowReach", "glowReaction", "glowSnap", "glowSpeed", "glowDrift"]
        for (key, value) in after { store.set(sliders.contains(key) ? before[key] : value, forKey: key) }
        gliding = Glide(seconds: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.7) { part in
            for key in sliders {
                guard let from = before[key] as? Double, let to = after[key] as? Double else { continue }
                store.set(part == 1 ? to : from + (to - from) * part, forKey: key)
            }
        }
    }
}

@MainActor private final class Glide {
    private let move: (Double) -> Void
    private var running: Task<Void, Never>?

    init(seconds: Double, move: @escaping (Double) -> Void) {
        self.move = move
        let start = Date.now
        running = Task {
            while !Task.isCancelled {
                let t = seconds > 0 ? min(1, Date.now.timeIntervalSince(start) / seconds) : 1
                move(t == 1 ? 1 : 1 - pow(1 - t, 4))
                if t == 1 { running = nil; return }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    var isRunning: Bool { running != nil }
    func finish() {
        guard let running else { return }
        running.cancel()
        self.running = nil
        move(1)
    }
}
