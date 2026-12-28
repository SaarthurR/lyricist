import Foundation

struct Song: Equatable {
    let id, title, artist, album: String
}

/// Finds lyrics for a song and keeps them on disk, one JSON file per song.
@MainActor
final class LyricsLibrary {
    private struct Saved: Codable {
        var lines: [LyricLine]
        /// False until some provider was asked for word timing, so an offline first play asks again.
        var wordTimingChecked: Bool
    }

    private let providers: [LyricProvider] = [LRCLIBLyricProvider(), NetEaseLyricProvider(), KugouLyricProvider(), QQMusicLyricProvider()]
    private let folder: URL

    init(folder: URL = .applicationSupportDirectory.appending(path: "Lyricist/Lyrics")) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func file(_ id: String) -> URL {
        folder.appending(path: id.replacingOccurrences(of: "/", with: "_") + ".json")
    }

    private func save(_ saved: Saved, id: String) {
        try? JSONEncoder().encode(saved).write(to: file(id), options: .atomic)
    }

    /// Lines for the song, empty when nobody has them. `onWordTiming` fires later if a second provider can time the words.
    func lyrics(for song: Song, onWordTiming: @escaping @MainActor ([LyricLine]) -> Void) async -> [LyricLine] {
        if let data = try? Data(contentsOf: file(song.id)), let saved = try? JSONDecoder().decode(Saved.self, from: data),
           !saved.lines.contains(where: { $0.words.contains(/^\[\d+:\d/) }) {  // up to build 11 a repeated line kept a time in its words: ask again
            if !saved.wordTimingChecked { addWordTiming(to: saved.lines, song: song, then: onWordTiming) }
            return saved.lines
        }
        // Ask everyone at once, then take answers in priority order: the wait is the best provider's, not the sum of misses.
        let requests = providers.map { provider in Task { try await Self.ask(provider, song) } }
        defer { requests.forEach { $0.cancel() } }
        for request in requests {
            guard let found = try? await request.value, !Task.isCancelled else { continue }
            let lines = found.filter { !$0.words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            guard !lines.isEmpty else { continue }
            let timed = lines.contains { $0.wordTimings != nil }
            save(Saved(lines: lines, wordTimingChecked: timed), id: song.id)
            if !timed { addWordTiming(to: lines, song: song, then: onWordTiming) }
            return lines
        }
        return []
    }

    private static func ask(_ provider: LyricProvider, _ song: Song) async throws -> [LyricLine] {
        try await provider.fetchNetworkLyrics(trackName: song.title, trackID: song.id, currentlyPlayingArtist: song.artist, currentAlbumName: song.album)
    }

    /// The first provider to answer often times only lines. Another one may time the words of the same lines.
    private func addWordTiming(to lines: [LyricLine], song: Song, then done: @escaping @MainActor ([LyricLine]) -> Void) {
        Task {
            var answered = false
            for provider in providers {
                guard let other = try? await Self.ask(provider, song), !other.isEmpty else { continue }
                answered = true
                let timed = WordTiming.attach(other, to: lines)
                guard timed != lines else { continue }
                save(Saved(lines: timed, wordTimingChecked: true), id: song.id)
                done(timed)
                return
            }
            if answered { save(Saved(lines: lines, wordTimingChecked: true), id: song.id) }
        }
    }
}
