import AppKit
import SwiftUI

@MainActor @Observable final class Box { var open = true }
struct Root: View {
    @Bindable var box: Box
    let now: NowPlaying, updater: Updater
    var body: some View { StageView(settingsOpen: $box.open).environment(now).environment(updater).task { now.refresh() } }
}
extension NSApplication { @objc var fakeActive: Bool { true } }
extension NSView { @objc func always(_ event: NSEvent?) -> Bool { true } }
final class Host<Content: View>: NSHostingView<Content> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }
final class Offscreen: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
    var pointer: NSPoint?
    override var mouseLocationOutsideOfEventStream: NSPoint { pointer ?? super.mouseLocationOutsideOfEventStream }
    override func constrainFrameRect(_ rect: NSRect, to screen: NSScreen?) -> NSRect { rect }
}

@MainActor final class Laggy: @preconcurrency Player {  // like Spotify: does as told a moment later, and its answers wobble
    let demo = Demo()
    var song: Song? { demo.song }
    var durationMS: Double { demo.durationMS }
    var positionMS: Double? { demo.positionMS.map { $0 + .random(in: -15...15) } }
    func position() async -> (ms: Double, at: Date)? { positionMS.map { ($0, .now) } }
    var isPlaying: Bool { demo.isPlaying }
    var volume = 1.0, isShuffling = false
    func artwork() async -> NSImage? { nil }
    func movingCover(for song: Song) async -> URL? { nil }
    func album(of song: Song) async -> Album? { nil }
    func play(_ song: Album.Entry, in album: Album) {}
    func togglePlayback() { Task { try? await Task.sleep(for: .milliseconds(280)); demo.togglePlayback() } }
    func previous() {}
    func next() {}
    func seek(toMS ms: Double) { demo.seek(toMS: ms) }
    func open(_ song: Song?) {}
    func open(_ album: Album) {}
    func settleClock() {}
}

@MainActor final class Idle: @preconcurrency Player {  // Spotify after a long rest: no song, and play does nothing
    var song: Song?, isPlaying = false, volume = 1.0, isShuffling = false, opened = 0
    var knows = true
    var durationMS: Double { 1000 }
    var positionMS: Double? { 0 }
    func position() async -> (ms: Double, at: Date)? { nil }
    func artwork() async -> NSImage? { nil }
    func movingCover(for song: Song) async -> URL? { nil }
    func album(of song: Song) async -> Album? { nil }
    func play(_ entry: Album.Entry, in album: Album) { if knows { (song, isPlaying) = (Song(id: entry.id, title: "", artist: "", album: ""), true) } }
    func togglePlayback() {}
    func previous() {}
    func next() {}
    func seek(toMS ms: Double) {}
    func open(_ song: Song?) { opened += 1 }
    func open(_ album: Album) {}
    func settleClock() {}
}

@main struct ClickOut {
    /// The real stage in a window outside every screen, clicked with made-up events. Run with -demo cover.png -glowAsked YES -glowOn NO.
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        // The window is never in front, and SwiftUI drops a first click in a window behind.
        method_exchangeImplementations(class_getInstanceMethod(NSView.self, #selector(NSView.acceptsFirstMouse(for:)))!,
                                       class_getInstanceMethod(NSView.self, #selector(NSView.always(_:)))!)
        method_exchangeImplementations(class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.isActive))!,
                                       class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.fakeActive))!)
        let box = Box(), demo = Demo(), playing = NowPlaying(player: demo, isDemo: true), size = NSSize(width: 1280, height: 800)
        let window = Offscreen(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = Host(rootView: Root(box: box, now: playing, updater: Updater()).frame(width: size.width, height: size.height))
        window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
        window.orderFrontRegardless()

        func settle(_ seconds: Double) { RunLoop.main.run(until: .now + seconds) }
        func send(_ type: NSEvent.EventType, _ x: Double, _ y: Double) {
            app.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: size.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                             windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            settle(0.05)
        }
        func click(_ x: Double, _ y: Double, draggedBy drag: Double = 0, leavesOpen: Bool, _ what: String) {
            if !box.open { box.open = true; settle(1) }
            send(.leftMouseDown, x, y)
            if drag > 0 { for step in 1...5 { send(.leftMouseDragged, x + drag * Double(step) / 5, y) } }
            send(.leftMouseUp, x + drag, y)
            settle(0.3)
            guard box.open == leavesOpen else { print("FAILED: \(what)"); exit(1) }
        }
        let saved = UserDefaults.standard
        saved.dictionaryRepresentation().keys.filter { ["glow", "show", "word", "settled", "beforeReset", "star", "coffee", "seconds"].contains(where: $0.hasPrefix) }.forEach(saved.removeObject)
        func expect(_ ok: Bool, _ what: String) { if !ok { print("FAILED: \(what)"); exit(1) } }
        func expect(soon ok: () -> Bool, _ what: String) {  // GitHub's Macs are slow
            let end = Date.now + 10
            while !ok(), Date.now < end { settle(0.05) }
            expect(ok(), what)
        }
        expect(PlaybackWindow.shouldHide(wasHidden: false, before: [1], after: [1, 2]), "Spotify appeared on the other screen")
        expect(PlaybackWindow.shouldHide(wasHidden: false, before: [], after: [2]), "a covered player came to the front")
        expect(PlaybackWindow.shouldHide(wasHidden: true, before: nil, after: nil), "a hidden player stays hidden")
        expect(!PlaybackWindow.shouldHide(wasHidden: false, before: [2], after: [2]), "leave the already visible player alone")
        saved.set(0.77, forKey: "glowAmount")
        Look.settle()
        expect(Look().glowAmount == 0.77 && Look().glowReach == 0.34 && Look().glowSpeed == 1 && Look().glowFollows == .beat, "an update keeps what was picked and what was never touched")
        saved.removeObject(forKey: "glowReach")
        Look.settle()
        expect(Look().glowReach == 0.25, "a setting written down later gets today's default")
        saved.set("word", forKey: "wordStyle"); saved.set(false, forKey: "showCover")
        Look.reset(); Look.reset(); settle(1)
        expect(soon: { Look().glowAmount == 0.49 }, "reset glides to the standard")
        expect(Look().glowAmount == 0.49 && Look().showCover && saved.object(forKey: "glowAmount") != nil, "reset")
        expect(Look.offersUndo, "a reset offers undo")
        expect(GlowMove(rawValue: "breathe") == .melody, "Melody was called Breathe: a saved pick still counts")
        let laptop = PanelSize(window: CGSize(width: 1470, height: 923)), monitor = PanelSize(window: CGSize(width: 1920, height: 1080)), slim = PanelSize(window: CGSize(width: 1000, height: 1080))
        expect(laptop == PanelSize() && monitor.scale > 1.1 && monitor.air > 0 && slim.scale == 1 && slim.air >= monitor.air, "the settings grow on a monitor and stay as they are on a laptop")
        expect([923, 1000, 1080, 1440, 2160].allSatisfy { let panel = PanelSize(window: CGSize(width: $0 * 16 / 9, height: $0)); return 768 * panel.scale + 21 * panel.air <= $0 - 32 }, "the settings never need to scroll")
        expect(soon: { saved.set(0.5, forKey: "glowAmount"); return !Look.offersUndo }, "a change after the reset offers reset again")
        Look.undoReset(); settle(1)
        expect(soon: { Look().glowAmount == 0.77 }, "undo glides back")
        expect(Look().glowAmount == 0.77 && Look().wordStyle == .word && !Look().showCover && !Look.offersUndo, "undo brings the old settings back")
        Look.reset(); settle(1)
        settle(3)
        click(950, 44, leavesOpen: true, "a click on the settings keeps them open")
        click(20, 400, draggedBy: 150, leavesOpen: true, "a drag beside the settings keeps them open")
        click(20, 400, leavesOpen: false, "a click beside the song closes the settings")
        click(233, 300, leavesOpen: false, "a click on the cover closes the settings")
        click(900, 60, leavesOpen: false, "a click between the lyrics closes the settings")
        let list = Album(id: "p", title: "Late drives", songs: [.init(id: "x", title: "X", durationMS: 1, isPlayable: false), .init(id: "y", title: "Y", durationMS: 1, isPlayable: true)], source: .playlist)
        let other = Album(id: "q", title: "Other", songs: list.songs, source: .playlist), own = UserDefaults(suiteName: "clickout.playlists")!
        own.removePersistentDomain(forName: "clickout.playlists")
        let shelf = Playlists(store: own)
        shelf.add(list); shelf.add(other); shelf.add(list)
        expect(shelf.all == [other, list] && Playlists(store: own).all == [other, list], "playlists are kept once each, the newest first, also after a restart")
        shelf.remove(list); expect(Playlists(store: own).all == [other], "a removed playlist is gone")
        shelf.undoRemove(); expect(shelf.all == [other, list] && shelf.removed == nil, "undo puts it back where it was")
        own.removePersistentDomain(forName: "clickout.playlists")
        playing.searching = true; settle(1)
        let was = demo.isPlaying
        send(.leftMouseDown, 320, 713); send(.leftMouseUp, 320, 713)
        expect(soon: { !playing.searching && demo.isPlaying != was }, "a click on pause while searching closes the search and pauses")
        playing.searching = true; settle(0.5); playing.showsSongs = true
        expect(soon: { !playing.searching }, "turning the cover closes the search")
        playing.showsSongs = false
        playing.showsPlaylists = true; settle(1)
        func press(_ x: Double) { send(.leftMouseDown, x, 651); send(.leftMouseUp, x, 651) }
        let played = demo.isPlaying; press(581)
        expect(soon: { demo.isPlaying != played }, "pause works beside the open playlists"); settle(0.3)
        expect(playing.showsPlaylists, "and leaves them open")
        let at = demo.positionMS ?? 0; press(629)
        expect(soon: { abs((demo.positionMS ?? 0) - at) > 10_000 }, "so does 15 seconds on"); settle(0.3)
        expect(playing.showsPlaylists, "and it leaves them open")
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window); settle(0.3)
        expect(playing.showsPlaylists, "another app in front, like Spotify when a song is picked, leaves the playlists open")
        playing.play(list, shuffled: false); settle(0.3)
        expect(playing.showsPlaylists, "a song picked in them leaves them open")
        press(581); settle(0.3)
        send(.leftMouseDown, 700, 770); send(.leftMouseUp, 700, 770)
        expect(soon: { !playing.showsPlaylists }, "a click beside the playlists closes them")
        let short = ["नदी के पार उजाला है", "घर की राह", "रात का रंग गहरा है"].map { LyricLine(startTime: 0, words: $0) }, long = LyricLine(startTime: 0, words: String(repeating: "every window on the river ", count: 8))
        for width in [640.0, 960] {
            let column = Double(LyricsView.centering([long], scale: 1, width: width)), words = Double(LyricsView.centering(short, scale: 1, width: width))
            expect(abs(column - 50) < 12 && words > column + 50, "short lines alone on the screen stand in the middle, long ones stay where they were")
            expect(words + width / 2 <= width, "and no line leaves the window")
        }
        expect(LyricsView.centering([], scale: 1, width: 640) == 50, "a song without lyrics changes nothing")
        playing.play(list, shuffled: false)
        expect(demo.song?.id == "y" && playing.playingFrom == list, "a playlist starts at its first song that can be played")
        if !demo.isPlaying { demo.togglePlayback() }
        settle(1)
        playing.playOrPause(list); let paused = !demo.isPlaying; playing.playOrPause(list)
        expect(paused && demo.isPlaying && demo.song?.id == "y" && playing.isFrom(list) && !playing.isFrom(other), "the button of the playlist that plays pauses it and goes on where it was")
        playing.shuffle(list); expect(playing.isShuffling && demo.isShuffling && playing.isFrom(list), "its shuffle button is the player's own")
        playing.playOrPause(other); expect(!demo.isShuffling && playing.isFrom(other), "play on another one starts it in order")
        playing.shuffle(list); expect(demo.isShuffling && playing.isFrom(list), "shuffle on another one starts it in random order")
        playing.toggleShuffle(); settle(1)
        expect(list.entry(of: Song(id: "relinked", title: "Y", artist: "", album: ""))?.id == "y", "a song Spotify plays under another ID is still found in its playlist")
        demo.togglePlayback()
        settle(1)
        func cells(in view: NSView) -> [LyricCellView] { (view as? LyricCellView).map { [$0] } ?? view.subviews.flatMap(cells) }
        box.open = true
        settle(1)
        playing.showsPlaylists = true
        expect(soon: { !playing.showsPlaylists }, "the playlists stay shut while the settings are open")
        let words = cells(in: window.contentView!).map { $0.convert($0.textRect, to: nil) }.filter { $0.midY > 100 && $0.midY < 350 }
        guard let line = words.first, let before = demo.positionMS else { print("FAILED: no lyrics to click"); exit(1) }
        click(line.midX, size.height - line.midY, leavesOpen: false, "a click on a lyric closes the settings")
        guard demo.positionMS != before else { print("FAILED: that click still jumps to the line"); exit(1) }
        playing.showsPlaylists = true; settle(1.5)
        guard let other = cells(in: window.contentView!).map({ $0.convert($0.textRect, to: nil) }).filter({ $0.midY > 100 && $0.midY < 350 }).last, let from = demo.positionMS else { print("FAILED: no lyrics beside the playlists"); exit(1) }
        send(.leftMouseDown, other.midX, size.height - other.midY); send(.leftMouseUp, other.midX, size.height - other.midY)
        expect(soon: { demo.positionMS != from }, "a click on a lyric jumps there with the playlists open too")
        playing.showsPlaylists = false; settle(1)
        func hear(_ seconds: Int, newSong: Int? = nil, comes: Bool = false) -> Bool {
            saved.set(seconds, forKey: "secondsHeard")
            if let newSong { playing.play(playing.album!.songs[newSong], in: playing.album!) }
            let before = saved.integer(forKey: "starNos")
            let end = Date.now + (comes ? 8 : 1.6)
            while saved.integer(forKey: "starNos") == before, Date.now < end { settle(0.05) }
            return saved.integer(forKey: "starNos") > before
        }
        playing.loadAlbum(); playing.togglePlayback()
        settle(1.5)
        expect(!hear(300, newSong: 1) && saved.integer(forKey: "secondsHeard") > 300, "no star page in the first minutes")
        expect(!hear(400), "no star page in the middle of a song")
        box.open = true; settle(1)
        expect(!hear(400, newSong: 2), "no star page over the settings")
        box.open = false; settle(1)
        expect(hear(400, newSong: 3, comes: true), "the star page comes as a song starts")
        func press(_ key: String, _ code: UInt16) {
            _ = window.performKeyEquivalent(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                                   context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!)
            settle(1)
        }
        press("\u{1b}", 53)
        expect(!hear(700, newSong: 1), "no second star page the same day")
        func open(_ times: Int) { for _ in 0..<times { StarAsks.countOpening() } }
        func isTime(_ heard: Int = 60) -> Bool { StarAsks.isTime(heardNow: heard, isNewSong: true) }
        open(7); expect(!isTime(), "not before the 8th opening")
        open(1); expect(isTime() && !isTime(20), "again at the 8th opening, after a minute of music")
        StarAsks.asked(); open(24); expect(!isTime(), "not before the 25th opening after that")
        open(1); expect(isTime(), "a last time at the 25th")
        StarAsks.asked(); open(100); expect(!isTime() && StarAsks.isOver, "never after the third no")
        saved.set(1, forKey: "starNos"); saved.set(false, forKey: "starAsked"); expect(isTime(), "still open after one no")
        saved.set(true, forKey: "starAsked"); expect(!isTime(), "never once Star was clicked")
        func coffee(_ hours: Double) -> Bool { saved.set(Int(hours * 3600), forKey: "secondsHeard"); return CoffeeAsks.isTime(isNewSong: true) }
        expect(!coffee(1.9) && coffee(2) && !CoffeeAsks.isTime(isNewSong: false), "the coffee page comes after 2 hours, as a song starts")
        saved.set(false, forKey: "starAsked"); saved.set(0, forKey: "starNos"); expect(!coffee(3), "never before the star page"); saved.set(1, forKey: "starNos")
        CoffeeAsks.asked(); expect(!coffee(9.9) && coffee(10), "once more after 10 hours")
        CoffeeAsks.asked(); expect(!coffee(100) && CoffeeAsks.isOver, "never after the second no")
        let scroller = NSScrollView(frame: NSRect(origin: .zero, size: size)), page = Offscreen(contentRect: scroller.frame, styleMask: .borderless, backing: .buffered, defer: false), wheel = Wheel()
        scroller.documentView = NSView(frame: NSRect(x: 0, y: 0, width: size.width, height: 2000))
        page.contentView = scroller
        page.setFrameOrigin(window.frame.origin)
        page.orderFrontRegardless()
        page.pointer = NSPoint(x: 640, y: 400)
        func finger(_ points: Int32, _ phase: Int64 = 2) -> Double {
            let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: points, wheel2: 0, wheel3: 0)!
            for (field, value) in [(CGEventField.scrollWheelEventIsContinuous, 1), (.scrollWheelEventScrollPhase, phase), (CGEventField(rawValue: 51)!, Int64(page.windowNumber))] { e.setIntegerValueField(field, value: value) }
            expect(wheel.takes(NSEvent(cgEvent: e)!), "a finger on the album's list moves it")
            return scroller.contentView.bounds.minY
        }
        for (end, way) in [(0.0, Int32(12)), (2000 - size.height, -12)] {
            scroller.contentView.scroll(to: NSPoint(x: 0, y: end))
            _ = finger(way, 1)
            for _ in 0..<20 { _ = finger(way); settle(0.016); expect(scroller.contentView.bounds.minY == end, "the album's list never goes past its end") }
            _ = finger(-way)
            expect(soon: { abs(scroller.contentView.bounds.minY - end) > 11 }, "one move back at the end of the album's list moves it by as much")
            _ = finger(0, 4)
            expect(soon: { wheel.isResting }, "the list comes to rest")
        }
        let laggy = Laggy(), song = NowPlaying(player: laggy, isDemo: true)
        song.refresh(); settle(0.5)
        song.seek(toMS: 20_000); settle(0.5)
        let leaps = song.leaps
        func watch(_ seconds: Double, _ what: String) {
            let end = Date.now + seconds
            var at = Date.now, last = song.lyricTimeMS()
            while Date.now < end {
                settle(0.01)
                let asked = Date.now, shown = song.lyricTimeMS(), passed = Date.now.timeIntervalSince(at) * 1000
                expect(shown >= last - 0.01 && shown - last <= (song.isPlaying ? passed * 1.7 + 1 : 0.01), "\(what): the time went from \(last) to \(shown) in \(passed) ms")
                (last, at) = (shown, asked)
            }
        }
        for pause in [1.5, 0.2, 2.6] {
            song.togglePlayback(); watch(pause, "paused")
            song.togglePlayback(); watch(3.2, "playing again")
            expect(abs(song.lyricTimeMS() - NowPlaying.leadMS - laggy.demo.positionMS!) < 60, "the lyrics are with the music again after a pause")
        }
        expect(song.leaps == leaps, "the bar never leaves its place over a pause")
        song.togglePlayback(); settle(1.2); laggy.demo.seek(toMS: 40_000)
        expect(soon: { song.leaps == leaps + 1 && abs(song.fraction * song.durationMS - 40_000) < 60 }, "a seek made in Spotify while paused is noticed")
        for (last, knows) in [("last", true), ("last", false), (nil, true)] {
            saved.set(last, forKey: "lastSong")
            let idle = Idle(), silent = NowPlaying(player: idle, isDemo: true)
            idle.knows = knows
            silent.togglePlayback(); silent.togglePlayback()
            if last != nil, knows { expect(soon: { silent.song?.id == "last" && !silent.isStarting && idle.opened == 0 }, "play without a song in Spotify plays the last one") } else {
                expect(soon: { silent.needsPick && !silent.isStarting && idle.opened == 1 }, "play that brings no song opens Spotify to pick one")
                idle.song = Song(id: "picked", title: "", artist: "", album: ""); silent.refresh()
                expect(soon: { silent.song != nil && !silent.needsPick }, "and the picked song shows")
            }
        }
        print("ok")
    }
}
