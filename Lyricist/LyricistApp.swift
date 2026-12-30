import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct LyricistApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var now = Demo.coverPath == nil ? NowPlaying() : NowPlaying(player: Demo(), isDemo: true)
    @State private var settingsOpen = UserDefaults.standard.bool(forKey: "settings")  // `-settings YES`
    @State private var updater = Updater()
    private let look = Look()

    init() {
        Look.settle()
        StarAsks.countOpening()
    }

    var body: some Scene {
        Window("Lyricist", id: "stage") {
            StageView(settingsOpen: $settingsOpen)
                .environment(now)
                .environment(updater)
                .frame(minWidth: 720, minHeight: 520)
                .task { now.refresh() }
        }
        .defaultSize(width: 1280, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .appInfo) { Button("Check for Updates…") { updater.check() } }
            CommandGroup(after: .appInfo) { Button("What's New") { now.wantsNews = true }.disabled(now.song == nil) }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { settingsOpen.toggle() }.keyboardShortcut(",")
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo Reset") { Look.undoReset() }.keyboardShortcut("z")
            }
            CommandMenu("Playback") {
                if !now.searching {
                    Button(now.isPlaying ? "Pause" : "Play") { now.togglePlayback() }.keyboardShortcut(.space, modifiers: [])
                    Button("Next") { now.player.next() }.keyboardShortcut(.rightArrow, modifiers: [])
                    Button("Previous") { now.player.previous() }.keyboardShortcut(.leftArrow, modifiers: [])
                    Divider()
                    Button("Volume Up") { now.setVolume(now.volume + 0.05) }.keyboardShortcut(.upArrow, modifiers: [])
                    Button("Volume Down") { now.setVolume(now.volume - 0.05) }.keyboardShortcut(.downArrow, modifiers: [])
                    Button(now.isShuffling ? "Turn Shuffle Off" : "Shuffle") { now.toggleShuffle() }.keyboardShortcut("s", modifiers: [])
                    Divider()
                    Button(now.showsPlaylists ? "Hide Playlists" : "Show Playlists") { now.showsPlaylists.toggle() }.keyboardShortcut("p", modifiers: []).disabled(now.song == nil)
                    LyricsMenuItem(now: now).keyboardShortcut("l", modifiers: [])
                    Button(look.showCover ? "Hide Cover" : "Show Cover") { look.showCover.toggle() }.keyboardShortcut("c", modifiers: [])
                    Button(now.showsSongs ? "Show the Cover" : "Show the Album's Songs") { now.showsSongs.toggle(); now.loadAlbum() }
                        .keyboardShortcut("a", modifiers: []).disabled(!look.showCover || now.song == nil)
                }
            }
        }
    }
}
