import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { !SmallWindow.shared.isOpen }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard SmallWindow.shared.isOpen else { return true }
        SmallWindow.shared.close()
        return false
    }
}

@main
struct LyricistApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var now = Demo.coverPath == nil ? NowPlaying() : NowPlaying(player: Demo(), isDemo: true)
    @State private var settingsOpen = UserDefaults.standard.bool(forKey: "settings")  // `-settings YES`
    @State private var updater = Updater()
    private let look = Look()

    init() { Look.settle() }

    var body: some Scene {
        Window("Lyricist", id: "stage") {
            StageView(settingsOpen: $settingsOpen)
                .environment(now)
                .environment(updater)
                .frame(minWidth: 720, minHeight: 520)
                .task {
                    now.refresh()
                    if UserDefaults.standard.bool(forKey: "small") { SmallWindow.shared.open(now, inPlaceOf: StageView.window) }
                }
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
                Button(now.isPlaying ? "Pause" : "Play") { now.togglePlayback() }.keyboardShortcut(.space, modifiers: [])
                Button("Next") { now.player.next() }.keyboardShortcut(.rightArrow, modifiers: [])
                Button("Previous") { now.player.previous() }.keyboardShortcut(.leftArrow, modifiers: [])
                Divider()
                Button("Volume Up") { now.setVolume(now.volume + 0.05) }.keyboardShortcut(.upArrow, modifiers: [])
                Button("Volume Down") { now.setVolume(now.volume - 0.05) }.keyboardShortcut(.downArrow, modifiers: [])
                Button(now.isShuffling ? "Turn Shuffle Off" : "Shuffle") { now.toggleShuffle() }.keyboardShortcut("s", modifiers: [])
                Divider()
                Button(look.showLyrics ? "Hide Lyrics" : "Show Lyrics") { look.showLyrics.toggle() }.keyboardShortcut("l", modifiers: [])
                Button(look.showCover ? "Hide Cover" : "Show Cover") { look.showCover.toggle() }.keyboardShortcut("c", modifiers: [])
                Button(now.showsSongs ? "Show the Cover" : "Show the Album's Songs") { now.showsSongs.toggle(); now.loadAlbum() }
                    .keyboardShortcut("a", modifiers: []).disabled(!look.showCover || now.song == nil)
                Button(SmallWindow.shared.isOpen ? "Big Window" : "Small Window") {
                    SmallWindow.shared.isOpen ? SmallWindow.shared.close() : SmallWindow.shared.open(now, inPlaceOf: StageView.window)
                }
                .keyboardShortcut("m", modifiers: [])
            }
        }
    }
}
