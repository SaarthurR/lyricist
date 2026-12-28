import AppKit

/// `--demo cover.png`: an invented song that needs no Spotify, for screenshots and for checking changes.
final class Demo: Player {
    static var coverPath: String? {
        guard let flag = CommandLine.arguments.firstIndex(of: "--demo") else { return nil }
        return CommandLine.arguments.dropFirst(flag + 1).first ?? ""
    }

    static let lines: [LyricLine] = [
        "We left the porch light burning", "for the long way home", "Every window on the river", "was a yellow telephone",
        "And I heard you in the static", "like a station coming through", "Half the words were weather", "and the other half were you",
        "So turn it up, turn it over", "let the needle find the line", "I'll be reading from the paper", "that you folded into mine",
        "We left the porch light burning", "and it hasn't gone out yet",
    ].enumerated().map { LyricLine(startTime: 2000 + Double($0) * 3200, words: $1) }

    private var startedAt = Date.now, heldMS: Double? = nil
    let song: Song? = Song(id: "demo", title: "Porch Light", artist: "The Folded Paper", album: "Demo")
    let durationMS = 52_000.0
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
