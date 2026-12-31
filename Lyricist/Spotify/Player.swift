import AppKit
import ScriptingBridge
import Combine

struct Reading {
    var began = Date.now, song: Song?, isPlaying = false, durationMS = 0.0, volume = 1.0, isShuffling = false
    var positionMS: Double?, at = Date.now
}

/// What the stage needs from a music player.
protocol Player: AnyObject {
    func read() async -> Reading  // Spotify takes 16 ms for each answer: all of them on the main thread held up every skip
    func readSettings() async -> Reading
    var song: Song? { get }
    var durationMS: Double { get }
    var positionMS: Double? { get }
    /// Without holding up the screen, and when it was read.
    func position() async -> (ms: Double, at: Date)?
    var isPlaying: Bool { get }
    var volume: Double { get set }
    var isShuffling: Bool { get set }
    func artwork() async -> NSImage?
    /// A video of the album's cover, for the albums that have one.
    func movingCover(for song: Song) async -> URL?
    func album(of song: Song) async -> Album?
    func play(_ song: Album.Entry, in album: Album)
    func togglePlayback()
    func previous()
    func next()
    func seek(toMS ms: Double)
    func open(_ song: Song?)
    func open(_ album: Album)
    /// Spotify reports a position that drifts right after a song starts; telling it to play again corrects it.
    func settleClock()
}

extension Player {
    var settings: Reading { Reading(volume: volume, isShuffling: isShuffling) }
    var reading: Reading {
        var found = settings
        (found.song, found.isPlaying, found.durationMS) = (song, isPlaying, durationMS)
        let asked = Date.now
        found.positionMS = positionMS
        found.at = asked + Date.now.timeIntervalSince(asked) / 2
        return found
    }
    func read() async -> Reading { reading }
    func readSettings() async -> Reading { settings }
}

final class SpotifyPlayer: Player {
    static let bundleID = "com.spotify.client"
    private let app: SpotifyApplication? = SBApplication(bundleIdentifier: SpotifyPlayer.bundleID)

    static var isInstalled: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil }
    static var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty }

    func launch() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) else { return }
        let quietly = NSWorkspace.OpenConfiguration(), stage = NSApp.mainWindow
        (quietly.activates, quietly.hides) = (false, true)
        NSWorkspace.shared.openApplication(at: url, configuration: quietly) { [weak self] spotify, _ in
            Task { @MainActor [weak self] in
                guard let self, let spotify, NSApp.isActive || spotify.isActive else { return }
                before = (true, nil, stage)
                keepBehind(spotify, for: 10)  // its window comes seconds after the start, and in front
            }
        }
    }

    /// macOS's Automation permission. `ask` shows the system prompt. Blocks until Spotify or the prompt answers: never on the main thread.
    /// By process, not bundle ID: after Spotify restarts, macOS can still send the bundle ID to the old one, and that never answers.
    nonisolated static func permission(ask: Bool) -> OSStatus {
        guard let spotify = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return OSStatus(procNotFound) }
        let target = NSAppleEventDescriptor(processIdentifier: spotify.processIdentifier)
        return AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
    }

    var song: Song? {
        guard Self.isRunning, let track = app?.currentTrack, let title = track.name, !title.isEmpty,
              let id = track.spotifyUrl?.spotifyProcessedUrl(), !id.isEmpty else { return nil }
        return Song(id: id, title: title, artist: track.artist ?? "", album: track.album ?? "")
    }
    var durationMS: Double { Double(app?.currentTrack?.duration ?? 0) }
    var positionMS: Double? { Self.isRunning ? app?.playerPosition.map { $0 * 1000 } : nil }
    private let reads = DispatchQueue(label: "Lyricist.spotify.reads", qos: .userInitiated)
    private func ask<Answer>(_ question: @escaping (SpotifyPlayer) -> Answer) async -> Answer {
        nonisolated(unsafe) let question = { [self] in question(self) }
        return await withCheckedContinuation { answer in
            reads.async { nonisolated(unsafe) let found = question(); answer.resume(returning: found) }
        }
    }
    func read() async -> Reading { await ask(\.reading) }
    func readSettings() async -> Reading { await ask(\.settings) }
    func position() async -> (ms: Double, at: Date)? {
        guard Self.isRunning, let found = app else { return nil }
        nonisolated(unsafe) let app = found  // only asked from the queue below
        return await withCheckedContinuation { answer in
            reads.async {
                let asked = Date.now, seconds = app.playerPosition
                answer.resume(returning: seconds.map { ($0 * 1000, asked + Date.now.timeIntervalSince(asked) / 2) })
            }
        }
    }
    var isPlaying: Bool { Self.isRunning && app?.playerState == .playing }

    // One after the other, or a fast drag could end on an older value.
    private let writes = DispatchQueue(label: "Lyricist.spotify.settings", qos: .userInitiated)
    var volume: Double {
        get { Self.isRunning ? Double(app?.soundVolume ?? 100) / 100 : 1 }
        set {
            guard Self.isRunning, let app else { return }
            writes.async { app.setSoundVolume?(Int((newValue * 100).rounded())) }
        }
    }
    var isShuffling: Bool {
        get { Self.isRunning && app?.shuffling == true }
        set {
            guard Self.isRunning, let app else { return }
            writes.async { app.setShuffling?(newValue) }
        }
    }

    private let covers = { let kept = NSCache<NSString, NSImage>(); kept.countLimit = 20; return kept }()
    func artwork() async -> NSImage? {  // the same image for the same album, so its cover stays still from song to song
        guard let address = await ask({ $0.app?.currentTrack?.artworkUrl }), let url = URL(string: address) else { return nil }
        if let known = covers.object(forKey: address as NSString) { return known }
        guard let (data, _) = try? await URLSession.shared.data(from: url), let image = NSImage(data: data) else { return nil }
        covers.setObject(image, forKey: address as NSString)
        return image
    }

    func movingCover(for song: Song) async -> URL? { await MovingCover.file(for: song) }

    func album(of song: Song) async -> Album? { song.id.count == 22 ? await AlbumPage.album(ofSong: song.id) : nil }

    // Each call is a blocking round trip to Spotify, so it stays off the main thread.
    private func send(_ command: @escaping (SpotifyApplication) -> Void) {
        guard Self.isRunning, let app else { return }
        DispatchQueue.global(qos: .userInitiated).async { command(app) }
    }
    private var activation: AnyCancellable?
    private var guarding: Task<Void, Never>?
    private var returning: AnyCancellable?
    private var before: (hidden: Bool, displays: Set<CGDirectDisplayID>?, stage: NSWindow?)?

    private func keepBehind(_ spotify: NSRunningApplication, for seconds: Int = 1) {  // Spotify puts itself in front on every "play this song", twice in a row and before its window is up
        let before = self.before ?? (spotify.isHidden, PlaybackWindow.displays(for: spotify.processIdentifier), NSApp.mainWindow)
        self.before = before
        func putBack() {
            if spotify.isActive { NSApp.activate() }
            if !spotify.isHidden, PlaybackWindow.shouldHide(wasHidden: before.hidden, before: before.displays, after: PlaybackWindow.displays(for: spotify.processIdentifier)) { spotify.hide() }
        }
        activation = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification).sink { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app == spotify || app == .current || before.stage?.isOnActiveSpace == false else { return self?.stopGuarding() ?? () }  // someone went to another app on purpose
            if app == spotify { NSApp.activate() }
            putBack()
        }
        returning = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification).sink { _ in  // macOS can still slide over to Spotify's desktop: a switch once asked for can't be called off
            guard let stage = before.stage, !stage.isOnActiveSpace else { return }
            NSApp.activate(ignoringOtherApps: true)  // the plain one is turned down here
            stage.makeKeyAndOrderFront(nil)
        }
        guarding?.cancel()
        guarding = Task { @MainActor [weak self] in
            for _ in 0..<seconds * 20 {
                guard (try? await Task.sleep(for: .milliseconds(50))) != nil else { return }
                putBack()
            }
            self?.stopGuarding()
        }
    }

    private func stopGuarding() {
        guarding?.cancel()
        (guarding, activation, returning, before) = (nil, nil, nil, nil)
    }

    func play(_ song: Album.Entry, in album: Album) {
        guard let spotify = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first else { return }
        let pid = spotify.processIdentifier
        if NSApp.isActive || before != nil { keepBehind(spotify) }
        DispatchQueue.global(qos: .userInitiated).async {
            guard let target = SBApplication(processIdentifier: pid) else { return }
            target.sendMode = AESendMode(kAEWaitReply | kAENeverInteract)
            (target as SpotifyApplication).playTrack?("spotify:track:\(song.id)", inContext: album.context)
        }
    }
    func togglePlayback() { send { $0.playpause?() } }
    func previous() { send { $0.previousTrack?() } }
    func next() { send { $0.nextTrack?() } }
    func settleClock() { send { if $0.playerState == .playing { $0.play?() } } }
    func seek(toMS ms: Double) {
        guard let app else { return }
        reads.async { app.setPlayerPosition?(ms / 1000) }  // in line with the reads: the next one has to see the new spot
    }

    func open(_ album: Album) {
        if let url = URL(string: "spotify:album:\(album.id)") { NSWorkspace.shared.open(url) }
    }
    func open(_ song: Song?) {
        if let song, song.id.count == 22, let url = URL(string: "spotify:track:\(song.id)") {
            NSWorkspace.shared.open(url)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) {
            stopGuarding()
            NSWorkspace.shared.openApplication(at: url, configuration: .init())  // also brings back a window that was closed
        }
    }
}
