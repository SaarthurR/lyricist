import AppKit
import SwiftUI

/// The song, its lyrics and the clock that moves them.
@MainActor @Observable
final class NowPlaying {
    enum Link { case checking, notInstalled, notRunning, unasked, denied, ready }

    /// Lines and words are shown this much ahead of the player. 400, from Lyric Fever, covered its slow scroll and lit words early.
    static let leadMS = 100.0
    nonisolated static let coverFade = 1.4, lyricsFade = 0.5

    let player: Player
    private(set) var link = Link.checking
    private(set) var isOpening = false  // Spotify starts, and needs a few seconds until it knows its song
    private(set) var isStarting = false  // Play was pressed with no song in Spotify
    private(set) var needsPick = false  // and nothing came of it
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
    var searching = false
    var showsPlaylists = false
    let playlists = Playlists()
    private(set) var playingFrom: Album? {  // the playlist started here, while its songs play; its ID is kept, so it still shows after a restart
        didSet { if !isDemo, playingFrom?.id != oldValue?.id { UserDefaults.standard.set(playingFrom?.id, forKey: "playingFrom") } }
    }
    var showsSongs = false  // the cover is turned over
    var albumColors = StageView.restingColors
    private(set) var volume = 1.0
    private(set) var isShuffling = false

    private struct Clock {
        var ms = 0.0, at = Date.now
        var owed = 0.0  // how far the player is ahead: made up for within a second, so nothing on screen jumps or runs backwards
        func running(at date: Date) -> Double {
            let seconds = max(0, date.timeIntervalSince(at))
            return ms + seconds * 1000 + owed * min(1, seconds)
        }
    }
    private var clock = Clock()
    private(set) var durationMS = 0.0
    private(set) var leaps = 0  // a new song or a seek: the only times the bar goes somewhere else
    private(set) var leapFrom = 0.0
    var fraction: Double { durationMS > 0 ? max(0, min(1, (lyricTimeMS() - Self.leadMS) / durationMS)) : 0 }
    @ObservationIgnored private var toggledAt = Date.distantPast
    private var isToggling: Bool { Date.now.timeIntervalSince(toggledAt) < 0.9 }  // the player still answers with how it was before the click

    var isSeen = true {  // false while the window is covered, minimized or on another space
        didSet { if isSeen != oldValue { isSeen ? refresh() : following?.cancel() } }
    }

    @ObservationIgnored private let library = LyricsLibrary()
    @ObservationIgnored private let isDemo: Bool
    @ObservationIgnored private var opening: Task<Void, Never>?
    @ObservationIgnored private var checking: Task<Void, Never>?
    @ObservationIgnored private var arriving: Task<Void, Never>?
    @ObservationIgnored private var refreshing: Task<Void, Never>?
    @ObservationIgnored private var asksAgain = false
    @ObservationIgnored private var clears = 0
    @ObservationIgnored private var changedAt = Date.distantPast
    @ObservationIgnored private var fadedAt = Date.distantPast  // when the last song's lyrics are out of sight
    @ObservationIgnored private var timedLines: [LyricLine]?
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
            case OSStatus(errAEEventWouldRequireUserConsent): update(.unasked)
            default: if !isOpening { update(.unasked) }  // a Spotify that is still starting can't say
            }
        }
    }

    private func update(_ found: Link) {
        arriving?.cancel()
        guard found == .ready, link != .ready else {
            link = found
            if found != .ready { clear(); needsPick = false }
            return
        }
        arriving = Task {  // ready once the song is known, or "Nothing is playing" would flash by
            let reading = await player.read()
            guard !Task.isCancelled else { return }
            let before = link
            link = .ready
            take(reading)
            if before == .notRunning, song == nil { waitForSong() }
        }
    }

    func openSpotify() {
        (player as? SpotifyPlayer)?.launch()
        waitForSong()
    }

    /// Spotify only tells when something changes, not when it has started and shows the song it was closed with.
    private func waitForSong() {
        guard !isOpening else { return }
        isOpening = true
        opening = Task {
            defer { isOpening = false }
            var asked = 0
            for _ in 0..<20 where song == nil && asked < 6 {
                guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
                switch link {
                case .ready: refresh(); asked += 1
                case .notRunning, .checking: refreshLink()
                case .notInstalled, .unasked, .denied: return
                }
            }
        }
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
        guard !isDemo else { return take(player.reading) }
        asksAgain = true
        guard refreshing == nil else { return }
        refreshing = Task {
            while asksAgain {
                asksAgain = false
                let era = clears, reading = await player.read()
                if link == .ready, era == clears { take(reading) }
            }
            refreshing = nil
        }
    }

    private func take(_ reading: Reading) {
        let now = reading.song, isNew = now != song
        if isNew || !isToggling { isPlaying = reading.isPlaying }
        takeSettings(reading)
        guard let now else { return clear() }
        guard isNew else { return follow() }
        let before = fraction
        durationMS = reading.durationMS
        leap(toMS: (reading.positionMS ?? 0) + (isPlaying ? Date.now.timeIntervalSince(reading.at) * 1000 : 0) + Self.leadMS, from: before)
        load(now)
    }

    private func clear() {
        clears += 1
        loading?.cancel(); following?.cancel(); settling?.cancel()
        isPlaying = false
        (song, artwork, movingCover, lines, lineIndex, hasLyrics, lacksLyrics) = (nil, nil, nil, [], nil, false, false)
        album = nil
    }

    private func load(_ next: Song) {
        if song?.album != next.album || song?.artist != next.artist { movingCover = nil }
        if song == nil, playingFrom == nil, !isDemo, let id = UserDefaults.standard.string(forKey: "playingFrom") { playingFrom = playlists.all.first { $0.id == id && $0.entry(of: next) != nil } }
        song = next
        needsPick = false
        if !isDemo, next.id.count == 22 { UserDefaults.standard.set(next.id, forKey: "lastSong") }
        if !lines.isEmpty { fadedAt = .now + Self.lyricsFade }
        (lines, lineIndex, timedLines) = ([], nil, nil)
        if album?.songs.contains(where: { $0.id == next.id }) == false { album = nil }
        if let from = playingFrom, from.songs.count < Album.most, from.entry(of: next) == nil { playingFrom = nil }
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
                guard let self, song == next else { return }
                timedLines = timed
                if !lines.isEmpty { lines = timed }
            })
            let image = await cover
            guard !Task.isCancelled else { return }
            artwork = image
            let lyrics = await found
            try? await Task.sleep(for: .seconds(max(0, fadedAt.timeIntervalSinceNow)))  // sooner, and the words would change while they can still be read
            guard !Task.isCancelled else { return }
            lines = timedLines ?? lyrics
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
        searching = false
        playingFrom = album.source == .playlist ? album : nil
        player.play(entry, in: album)
        if isDemo { refresh() }
    }

    func play(_ list: Album, shuffled: Bool) {
        let songs = list.songs.filter(\.isPlayable)
        guard let first = shuffled ? songs.randomElement() : songs.first else { return }
        shuffle(shuffled)  // also when it seems right already: it may have been changed in Spotify
        play(first, in: list)
    }

    func isFrom(_ list: Album) -> Bool { song != nil && playingFrom?.id == list.id }
    func playOrPause(_ list: Album) { isFrom(list) ? togglePlayback() : play(list, shuffled: false) }
    func shuffle(_ list: Album) { isFrom(list) ? toggleShuffle() : play(list, shuffled: true) }

    // MARK: Following the song

    /// Where the lyrics are right now, frozen while paused.
    func lyricTimeMS(at date: Date = .now) -> Double { isPlaying ? clock.running(at: date) : clock.ms }

    private func leap(toMS ms: Double, from before: Double) {
        clock = Clock(ms: ms)
        if abs(fraction - before) > 0.004 { (leapFrom, leaps) = (before, leaps + 1) }
    }

    /// What the player says. A little off is only its answer being late, also after a pause; far off is a seek.
    private func adopt(_ ms: Double, at date: Date) {
        let shown = lyricTimeMS(), off = ms + Self.leadMS + (isPlaying ? Date.now.timeIntervalSince(date) * 1000 : 0) - shown
        if abs(off) > 600 { leap(toMS: shown + off, from: fraction) } else if isPlaying, abs(off) > 25 { clock = Clock(ms: shown, owed: off) }
    }

    private func follow() {
        following?.cancel()
        let time = lyricTimeMS()
        lineIndex = lines.lastIndex { $0.startTimeMS <= time }
        guard isSeen else { return }
        following = Task {
            while !Task.isCancelled {
                guard let position = await player.position(), !Task.isCancelled else { return }
                if !isToggling { adopt(position.ms, at: position.at) }
                let time = lyricTimeMS()
                let index = lines.lastIndex { $0.startTimeMS <= time }
                if index != lineIndex { lineIndex = index }
                // Wake for the next line, or within a second: that is how a seek made in Spotify is noticed.
                // No tolerance: macOS woke it up to 57 ms late, and the first word was cut short.
                let next = (index ?? -1) + 1
                let wait = !isPlaying ? 2000 : next < lines.count ? min(1000, max(1, lines[next].startTimeMS - time)) : 1000
                guard (try? await Task.sleep(for: .milliseconds(wait), tolerance: .zero)) != nil else { return }
            }
        }
    }

    // MARK: Controls

    func togglePlayback() {
        guard link == .ready else { return }
        guard song != nil else { return start() }
        player.togglePlayback()
        toggledAt = .now
        isPlaying.toggle()  // at once: Spotify's own word comes a moment later, and wins
        confirming?.cancel()
        confirming = Task {
            guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            refresh()
        }
    }

    private func start() {  // Spotify forgets its song after a long rest, and then takes play without a word and does nothing
        guard !isStarting else { return }
        isStarting = true
        Task {
            defer { isStarting = false }
            player.togglePlayback()
            if await songComes(within: 1) { return }
            if let last = UserDefaults.standard.string(forKey: "lastSong") {
                let from = playlists.all.first { $0.id == UserDefaults.standard.string(forKey: "playingFrom") && $0.songs.contains { $0.id == last } }
                play(.init(id: last, title: "", durationMS: 0, isPlayable: true), in: from ?? Album(id: "", title: "", songs: [], source: .search))
                if await songComes(within: 5) { return }
            }
            guard link == .ready else { return }
            needsPick = true
            pickInSpotify()
        }
    }

    private func songComes(within seconds: Int) async -> Bool {
        for _ in 0..<seconds * 4 where song == nil {
            refresh()
            try? await Task.sleep(for: .milliseconds(250))
        }
        return song != nil
    }

    func pickInSpotify() { player.open(nil) }

    /// Volume and shuffle can be changed in Spotify too, and it doesn't say so.
    func readSettings() {
        guard link == .ready else { return }
        guard !isDemo else { return takeSettings(player.settings) }
        Task { takeSettings(await player.readSettings()) }
    }

    private func takeSettings(_ reading: Reading) {
        guard reading.began.timeIntervalSince(changedAt) > 0.3 else { return }  // read before Spotify had heard of the change
        if volume != reading.volume { volume = reading.volume }
        if isShuffling != reading.isShuffling { isShuffling = reading.isShuffling }
    }

    func setVolume(_ wanted: Double) {
        let next = (max(0, min(1, wanted)) * 100).rounded() / 100
        guard next != volume else { return }
        (volume, player.volume, changedAt) = (next, next, .now)
    }

    func toggleMute() {
        if volume > 0 { beforeMute = volume; setVolume(0) } else { setVolume(beforeMute) }
    }

    func toggleShuffle() { shuffle(!isShuffling) }

    private func shuffle(_ isOn: Bool) {
        isShuffling = isOn
        (player.isShuffling, changedAt) = (isShuffling, .now)
    }

    func seek(toMS ms: Double) {
        following?.cancel()
        let target = max(0, ms)
        player.seek(toMS: target)
        leap(toMS: target + Self.leadMS, from: fraction)
        lineIndex = lines.lastIndex { $0.startTimeMS <= target + Self.leadMS }
        following = Task {
            guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }  // the player needs a moment to land
            follow()
        }
    }

    func skip(seconds: Double) {
        guard song != nil else { return }
        seek(toMS: min(lyricTimeMS() - Self.leadMS + seconds * 1000, durationMS))
    }

    func seek(toLine index: Int) {
        guard lines.indices.contains(index) else { return }
        seek(toMS: lines[index].startTimeMS - Self.leadMS + 1)
    }
}
