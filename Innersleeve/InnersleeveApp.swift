import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct InnersleeveApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var now = Demo.coverPath == nil ? NowPlaying() : NowPlaying(player: Demo(), isDemo: true)
    @State private var settingsOpen = CommandLine.arguments.contains("--settings")
    private let look = Look()

    var body: some Scene {
        Window("Innersleeve", id: "stage") {
            StageView(settingsOpen: $settingsOpen)
                .environment(now)
                .frame(minWidth: 720, minHeight: 520)
                .task { now.refresh() }
        }
        .defaultSize(width: 1280, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { settingsOpen.toggle() }.keyboardShortcut(",")
            }
            CommandMenu("Playback") {
                Button(now.isPlaying ? "Pause" : "Play") { now.togglePlayback() }.keyboardShortcut(.space, modifiers: [])
                Button("Next") { now.player.next() }.keyboardShortcut(.rightArrow, modifiers: [])
                Button("Previous") { now.player.previous() }.keyboardShortcut(.leftArrow, modifiers: [])
                Divider()
                Button(look.showLyrics ? "Hide Lyrics" : "Show Lyrics") { look.showLyrics.toggle() }.keyboardShortcut("l", modifiers: [])
            }
        }
    }
}
