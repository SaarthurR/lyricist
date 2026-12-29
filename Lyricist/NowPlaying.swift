import AppKit
import SwiftUI

/// The song, its lyrics and the clock that moves them.
@MainActor @Observable
final class NowPlaying {
    enum Link { case checking, notInstalled, notRunning, unasked, denied, ready }

    /// Lines and words are shown this much ahead of the player. 400, from Lyric Fever, covered its slow scroll and lit words early.
    static let leadMS = 100.0
    nonisolated static let coverFade = 1.4

    let player: Player
    private(set) var link = Link.checking
    private(set) var song: Song?
    private(set) var artwork: NSImage?
    private(set) var movingCover: URL?
    private(set) var lines: [LyricLine] = []
    private(set) var lineIndex: Int?
    /// Stays as it was until the next song's lyrics are known, so the layout doesn't jump on a skip.
    private(set) var hasLyrics = false
    private(set) var lacksLyrics = false  // looked for and not found; false while still looking for the first song's
    private(set) var isPlaying = false {
        didSet {
            guard oldValue != isPlaying else { return }
            clock = Clock(ms: oldValue ? clock.running(at: .now) : clock.ms)
        }
    }

    private(set) var album: Album?
    var wantsNews = false  // asked for in the menu
    var showsSongs = false  // the cover is turned over
    var albumColors = StageView.restingColors
    private(set) var volume = 1.0
    private(set) var isShuffling = false

    private struct Clock {
        var ms = 0.0, at = Date.now
        func running(at date: Date) -> Double { ms + date.timeIntervalSince(at) * 1000 }
    }
    private var clock = Clock()

    @ObservationIgnored private let library = LyricsLibrary()
    @ObservationIgnored private let isDemo: Bool
    @ObservationIgnored private var checking: Task<Void, Never>?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var following: Task<Void, Never>?
    @ObservationIgnored private var settling: Task<Void, Never>?
    @ObservationIgnored private var confirming: Task<Void, Never>?
    @ObservationIgnored private var findingAlbum: (song: String, task: Task<Void, Never>)?
    @ObservationIgnored private var beforeMute = 0.5
    @ObservationIgnored private var observers: [Any] = []

    init(player: Player = SpotifyPlayer(), isDemo: Bool = false) {
        self.player = player
        self.isDemo = isDemo
        guard !isDemo else { link = .ready; return }
        let refresh: @Sendable (Notification) -> Void = { [weak self] _ in Task { @MainActor in self?.refreshLink() } }
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main, using: refresh))
        }
        // Coming back from System Settings.
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main, using: refresh))
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: .init("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main) { [weak self] note in
                let stopped = note.userInfo?["Player State"] as? String == "Stopped"
                Task { @MainActor in stopped ? self?.clear() : self?.refresh() }
            })
        refreshLink()
    }

    // MARK: Connection

    func refreshLink() {
        guard !isDemo else { return }
        checking?.cancel()
        guard SpotifyPlayer.isInstalled else { return update(.notInstalled) }
        guard SpotifyPlayer.isRunning else { return update(.notRunning) }
        checking = Task {
            let answer = await Task.detached { SpotifyPlayer.permission(ask: false) }.value
            guard !Task.isCancelled else { return }
            switch answer {
            case noErr: update(.ready)
            case OSStatus(errAEEventNotPermitted): update(.denied)
            case OSStatus(procNotFound): update(.notRunning)
            default: update(.unasked)
            }
        }
    }

    private func update(_ found: Link) {
        let before = link
        link = found
        if link != .ready { clear() } else if before != .ready { refresh() }
    }

    func connect() {
        Task {
            _ = await Task.detached { SpotifyPlayer.permission(ask: true) }.value
            refreshLink()
        }
    }

    // MARK: Song

    /// Reads the player: which song, playing or not, and where in it.
    func refresh() {
        guard link == .ready else { return }
        isPlaying = player.isPlaying
        readSettings()
        if let position = player.positionMS { clock = Clock(ms: position + Self.leadMS) }
        let now = player.song
        if now != song, let now { load(now) } else if now == nil { clear() } else { follow() }
    }

    private func clear() {
        loading?.cancel(); following?.cancel(); settling?.cancel()
        isPlaying = false
        (song, artwork, movingCover, lines, lineIndex, hasLyrics, lacksLyrics) = (nil, nil, nil, [], nil, false, false)
        album = nil
    }

    private func load(_ next: Song) {
        if song?.album != next.album || song?.artist != next.artist { movingCover = nil }
        song = next
        (lines, lineIndex) = ([], nil)
        if album?.songs.contains(where: { $0.id == next.id }) == false { album = nil }
        if showsSongs { loadAlbum() }
        loading?.cancel(); following?.cancel(); settling?.cancel()
        settling = Task {
            guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            player.settleClock()
        }
        loading = Task { [weak self] in
            guard let self else { return }
            async let cover = player.artwork()
            async let found = isDemo ? Demo.lines : library.lyrics(for: next, onWordTiming: { [weak self] timed in
                if self?.song == next { self?.lines = timed }
            })
            let image = await cover
            guard !Task.isCancelled else { return }
            artwork = image
            let lyrics = await found
            guard !Task.isCancelled else { return }
            lines = lyrics
            (hasLyrics, lacksLyrics) = (!lyrics.isEmpty, lyrics.isEmpty)
            follow()
            await updateMovingCover()
        }
    }

    func updateMovingCover() async {
        guard Look().coverMoves else {
            if (try? await Task.sleep(for: .seconds(Self.coverFade + 0.1))) != nil, !Look().coverMoves { movingCover = nil }
            return
        }
        guard movingCover == nil, let song, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let video = await player.movingCover(for: song)
        if !Task.isCancelled, self.song == song, Look().coverMoves { movingCover = video }
    }

    func loadAlbum() {
        guard let song, album == nil, findingAlbum?.song != song.id else { return }
        findingAlbum?.task.cancel()
        findingAlbum = (song.id, Task {
            let found = await player.album(of: song)
            guard !Task.isCancelled else { return }
            if found != nil { findingAlbum = nil }  // no luck: not again for this song
            if self.song == song { album = found }
        })
    }

    func play(_ entry: Album.Entry, in album: Album) {
        player.play(entry, in: album)
        if isDemo { refresh() }
    }

    // MARK: Following the song

    /// Where the lyrics are right now, frozen while paused.
    func lyricTimeMS(at date: Date = .now) -> Double { isPlaying ? clock.running(at: date) : clock.ms }

    private func follow() {
        following?.cancel()
        let time = lyricTimeMS()
        lineIndex = lines.lastIndex { $0.startTimeMS <= time }
        guard isPlaying, !lines.isEmpty else { return }
        following = Task {
            while !Task.isCancelled {
                guard let position = player.positionMS else { return }
                let time = position + Self.leadMS
                clock = Clock(ms: time)
                let index = lines.lastIndex { $0.startTimeMS <= time }
                if index != lineIndex { lineIndex = index }
                // Wake for the next line, or within a second: that is how a seek made in Spotify is noticed.
                // No tolerance: macOS woke it up to 57 ms late, and the first word was cut short.
                let next = (index ?? -1) + 1
                let wait = next < lines.count ? min(1000, max(1, lines[next].startTimeMS - time)) : 500
                guard (try? await Task.sleep(for: .milliseconds(wait), tolerance: .zero)) != nil else { return }
            }
        }
    }

    // MARK: Controls

    func togglePlayback() {
        player.togglePlayback()
        if isDemo { return refresh() }
        guard link == .ready, song != nil else { return }
        isPlaying.toggle()  // at once: Spotify's own word comes a moment later, and wins
        confirming?.cancel()
        confirming = Task {
            guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            refresh()
        }
    }

    /// Volume and shuffle can be changed in Spotify too, and it doesn't say so.
    func readSettings() {
        guard link == .ready else { return }
        (volume, isShuffling) = (player.volume, player.isShuffling)
    }

    func setVolume(_ wanted: Double) {
        let next = (max(0, min(1, wanted)) * 100).rounded() / 100
        guard next != volume else { return }
        (volume, player.volume) = (next, next)
    }

    func toggleMute() {
        if volume > 0 { beforeMute = volume; setVolume(0) } else { setVolume(beforeMute) }
    }

    func toggleShuffle() {
        isShuffling.toggle()
        player.isShuffling = isShuffling
    }

    func seek(toMS ms: Double) {
        following?.cancel()
        let target = max(0, ms)
        player.seek(toMS: target)
        clock = Clock(ms: target + Self.leadMS)
        lineIndex = lines.lastIndex { $0.startTimeMS <= target + Self.leadMS }
        guard isPlaying else { return }
        following = Task {
            guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }  // the player needs a moment to land
            follow()
        }
    }

    func skip(seconds: Double) {
        guard song != nil else { return }
        seek(toMS: min(lyricTimeMS() - Self.leadMS + seconds * 1000, player.durationMS))
    }

    func seek(toLine index: Int) {
        guard lines.indices.contains(index) else { return }
        seek(toMS: lines[index].startTimeMS - Self.leadMS + 1)
    }
}
