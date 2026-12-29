import AVFoundation
import AppKit

/// `-demo cover.png`: an invented song that needs no Spotify, for screenshots and for checking changes.
/// `-demoSong song.json` plays another one: title, artist, startMS, durationMS and lines.
/// `-demoVideo cover.mp4` makes the cover move.
/// `-demoSound song.m4a` is what the glow hears, silently, from startMS on. Without it the glow gets a steady made-up beat.
final class Demo: Player {
    /// Read as a default: AppKit takes a loose argument for a file to open, and then shows no window.
    static var coverPath: String? { UserDefaults.standard.string(forKey: "demo") }

    private struct Script: Decodable { let title, artist: String, startMS, durationMS: Double, lines: [LyricLine] }
    private static let script = UserDefaults.standard.string(forKey: "demoSong")
        .flatMap { try? JSONDecoder().decode(Script.self, from: Data(contentsOf: URL(filePath: $0))) }

    /// Invented, so they may be shown anywhere: the welcome screen scrolls past them too.
    static let words = [
        "We left the porch light burning", "for the long way home", "Every window on the river", "was a yellow telephone",
        "And I heard you in the static", "like a station coming through", "Half the words were weather", "and the other half were you",
        "So turn it up, turn it over", "let the needle find the line", "I'll be reading from the paper", "that you folded into mine",
        "We left the porch light burning", "and it hasn't gone out yet",
    ]
    static let lines: [LyricLine] = UserDefaults.standard.bool(forKey: "demoSilent") ? [] : script?.lines ?? words.enumerated().map { LyricLine(startTime: 2000 + Double($0) * 3200, words: $1) }

    private static let launched = Date.now
    private var startedAt = Demo.launched - (Demo.script?.startMS ?? 0) / 1000, heldMS: Double? = nil
    private(set) var song: Song? = Song(id: "demo", title: script?.title ?? "Porch Light", artist: script?.artist ?? "The Folded Paper", album: "Demo")
    let durationMS = script?.durationMS ?? 52_000
    var isPlaying: Bool { heldMS == nil }
    var positionMS: Double? { heldMS ?? (Date.now.timeIntervalSince(startedAt) * 1000).truncatingRemainder(dividingBy: durationMS) }
    func position() async -> (ms: Double, at: Date)? { positionMS.map { ($0, .now) } }
    var volume = 0.7, isShuffling = false
    func artwork() async -> NSImage? { Demo.coverPath.flatMap(NSImage.init(contentsOfFile:)) }
    func movingCover(for song: Song) async -> URL? { UserDefaults.standard.string(forKey: "demoVideo").map { URL(filePath: $0) } }
    func album(of song: Song) async -> Album? {
        let titles = [song.title] + Demo.words.prefix(11).map(\.capitalized)
        return Album(id: "demo", title: "Letters by the River", songs: titles.enumerated().map {
            .init(id: $0 == 0 ? "demo" : "demo\($0)", title: $1, durationMS: 150_000 + Double($0 * 7919 % 97) * 1000, isPlayable: true)
        })
    }
    func play(_ entry: Album.Entry, in album: Album) {
        song = Song(id: entry.id, title: entry.title, artist: song?.artist ?? "", album: "Demo")
        startedAt = .now
        if heldMS != nil { heldMS = nil }
    }
    func togglePlayback() {
        let now = positionMS ?? 0
        if heldMS == nil { heldMS = now } else { heldMS = nil; startedAt = .now - now / 1000 }
    }
    func previous() { seek(toMS: 0) }
    func next() { seek(toMS: 0) }
    func seek(toMS ms: Double) { if heldMS != nil { heldMS = ms } else { startedAt = .now - ms / 1000 } }
    func open(_ song: Song?) {}
    func open(_ album: Album) { opened = album.id }
    private(set) var opened: String?
    func settleClock() {}

    private static let sound = UserDefaults.standard.string(forKey: "demoSound").flatMap { path -> AVAudioPCMBuffer? in
        guard let file = try? AVAudioFile(forReading: URL(filePath: path)),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return buffer
    }
    private static let analyzer = AudioFeatureAnalyzer()

    /// What the glow hears now, or nil without a sound file.
    /// shortcut: ignores pause and seek, follow positionMS if the demo is ever used for more than filming.
    static func hear(elapsed: Float) -> AudioFeatures? {
        guard let sound, let channels = sound.floatChannelData else { return nil }
        let rate = sound.format.sampleRate, end = Int(Date.now.timeIntervalSince(launched) * rate)
        guard end >= 2048, end <= Int(sound.frameLength) else { return .silence }
        let sides = [0, Int(sound.format.channelCount) - 1].map { Array(UnsafeBufferPointer(start: channels[$0] + end - 2048, count: 2048)) }
        return analyzer.analyze(left: sides[0], right: sides[1], sampleRate: rate, elapsed: elapsed)
    }
}
