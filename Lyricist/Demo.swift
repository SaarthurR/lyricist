import AppKit

/// `-demo cover.png`: an invented song that needs no Spotify, for screenshots and for checking changes.
/// `-demoSong song.json` plays another one: title, artist, startMS, durationMS and lines.
final class Demo: Player {
    /// Read as a default: AppKit takes a loose argument for a file to open, and then shows no window.
    static var coverPath: String? { UserDefaults.standard.string(forKey: "demo") }

    private struct Script: Decodable { let title, artist: String, startMS, durationMS: Double, lines: [LyricLine] }
    private static let script = UserDefaults.standard.string(forKey: "demoSong")
        .flatMap { try? JSONDecoder().decode(Script.self, from: Data(contentsOf: URL(filePath: $0))) }

    static let lines: [LyricLine] = script?.lines ?? [
        "We left the porch light burning", "for the long way home", "Every window on the river", "was a yellow telephone",
        "And I heard you in the static", "like a station coming through", "Half the words were weather", "and the other half were you",
        "So turn it up, turn it over", "let the needle find the line", "I'll be reading from the paper", "that you folded into mine",
        "We left the porch light burning", "and it hasn't gone out yet",
    ].enumerated().map { LyricLine(startTime: 2000 + Double($0) * 3200, words: $1) }

    private var startedAt = Date.now - (Demo.script?.startMS ?? 0) / 1000, heldMS: Double? = nil
    let song: Song? = Song(id: "demo", title: script?.title ?? "Porch Light", artist: script?.artist ?? "The Folded Paper", album: "Demo")
    let durationMS = script?.durationMS ?? 52_000
    var isPlaying: Bool { heldMS == nil }
    var positionMS: Double? { heldMS ?? (Date.now.timeIntervalSince(startedAt) * 1000).truncatingRemainder(dividingBy: durationMS) }
    func artwork() async -> NSImage? { Demo.coverPath.flatMap(NSImage.init(contentsOfFile:)) }
    func togglePlayback() {
        let now = positionMS ?? 0
        if heldMS == nil { heldMS = now } else { heldMS = nil; startedAt = .now - now / 1000 }
    }
    func previous() { seek(toMS: 0) }
    func next() { seek(toMS: 0) }
    func seek(toMS ms: Double) { if heldMS != nil { heldMS = ms } else { startedAt = .now - ms / 1000 } }
    func open(_ song: Song?) {}
    func settleClock() {}
}
