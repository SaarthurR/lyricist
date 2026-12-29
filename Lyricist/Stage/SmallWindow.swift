import SwiftUI

@MainActor @Observable final class SmallWindow {
    static let shared = SmallWindow()
    static let size = NSSize(width: 400, height: 88)
    private(set) var isOpen = false
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var big: NSWindow?
    @ObservationIgnored private var wasFullScreen = false
    @ObservationIgnored private var leaving: Any?

    private final class Host<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    func open(_ now: NowPlaying, inPlaceOf window: NSWindow?) {
        guard !isOpen else { return }
        isOpen = true
        big = window
        let panel = panel ?? make(now, near: window)
        self.panel = panel
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        fade(panel, to: 1)
        wasFullScreen = window?.styleMask.contains(.fullScreen) == true
        guard wasFullScreen, let window else { window?.orderOut(nil); return }
        leaving = NotificationCenter.default.addObserver(forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.forgetLeaving()
                if self?.isOpen == true { self?.big?.orderOut(nil) }
            }
        }
        window.toggleFullScreen(nil)
    }

    func close() {
        guard isOpen, let panel else { return }
        isOpen = false
        forgetLeaving()
        fade(panel, to: 0) { [weak self] in if self?.isOpen == false { panel.orderOut(nil) } }
        NSApp.activate()
        big?.makeKeyAndOrderFront(nil)
        if wasFullScreen, big?.styleMask.contains(.fullScreen) == false { big?.toggleFullScreen(nil) }
    }

    private func forgetLeaving() {
        leaving.map(NotificationCenter.default.removeObserver)
        leaving = nil
    }

    private func fade(_ panel: NSPanel, to alpha: Double, then: @escaping @MainActor () -> Void = {}) {
        NSAnimationContext.runAnimationGroup { $0.duration = 0.3; panel.animator().alphaValue = alpha } completionHandler: { MainActor.assumeIsolated(then) }
    }

    private func make(_ now: NowPlaying, near window: NSWindow?) -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = Host(rootView: SmallView().environment(now))
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        (panel.isOpaque, panel.backgroundColor, panel.hasShadow) = (false, .clear, true)
        panel.appearance = NSAppearance(named: .darkAqua)
        let name = "small"
        let isPlaced = panel.setFrameUsingName(name) && NSScreen.screens.contains { $0.visibleFrame.intersects(panel.frame) }
        if !isPlaced, let room = (window?.screen ?? .main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: room.maxX - Self.size.width - 20, y: room.maxY - Self.size.height - 20))
        }
        panel.setFrameAutosaveName(name)
        return panel
    }
}

struct SmallView: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spots: ColorSpots = []
    @State private var isOver = false
    private let look = Look()

    var body: some View {
        HStack(spacing: 14) {
            cover
            ZStack {
                words
                    .opacity(isOver ? 0 : 1)
                    .blur(radius: isOver && !reduceMotion ? 6 : 0)
                    .accessibilityHidden(isOver)
                HStack(spacing: 10) {
                    IconButton("Previous", symbol: "backward.fill", size: 17, slide: -9) { now.player.previous() }
                    PlayButton(isPlaying: now.isPlaying) { now.togglePlayback() }
                    IconButton("Next", symbol: "forward.fill", size: 17, slide: 9) { now.player.next() }
                }
                .padding(.trailing, 32)  // the middle of the window, not of the room beside the cover
                .opacity(isOver ? 1 : 0)
                .allowsHitTesting(isOver)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(12)
        .foregroundStyle(.white)
        .frame(width: SmallWindow.size.width, height: SmallWindow.size.height)
        .background {
            BackgroundView(colors: look.background == BackgroundColor.album ? now.albumColors : BackgroundColor.shades(of: look.background),
                           duration: reduceMotion ? 0 : look.drift, pick: look.background, points: $spots)
        }
        .clipShape(.rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14)).allowsHitTesting(false) }
        .contentShape(.rect(cornerRadius: 22))
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
        .background { PointerWatch { isOver = $0 } }
        .animation(.easeOut(duration: 0.25), value: isOver)
        .preferredColorScheme(.dark)
        .contextMenu {  // afterMenu
            Button("Open Lyricist") { afterMenu { SmallWindow.shared.close() } }
            Button("Quit Lyricist") { afterMenu { NSApp.terminate(nil) } }
        }
    }

    private var cover: some View {
        Button { SmallWindow.shared.close() } label: {
            ZStack {
                if let artwork = now.artwork {
                    Image(nsImage: artwork).resizable().id(artwork).transition(.opacity)
                } else {
                    Color.white.opacity(0.08)
                }
                Color.black.opacity(isOver ? 0.45 : 0)
                Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 16, weight: .semibold)).opacity(isOver ? 1 : 0)
            }
            .animation(.easeInOut(duration: 0.6), value: now.artwork)
            .frame(width: 64, height: 64)
            .clipShape(.rect(cornerRadius: 11))
        }
        .buttonStyle(Press(lift: 1.03))
        .accessibilityLabel("Open Lyricist")
    }

    private struct Shown: Hashable { let song: String?, line: Int? }

    private var words: some View {
        let index = now.lineIndex.flatMap { now.lines.indices.contains($0) && !now.lines[$0].words.isEmpty ? $0 : nil }
        return ZStack(alignment: .leading) {
            Group {
                if let index {
                    SungLine(line: now.lines[index], nextStartMS: index + 1 < now.lines.count ? now.lines[index + 1].startTimeMS : nil)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: now.song?.title ?? "Nothing playing").font(.system(size: 17, weight: .bold))
                        if let artist = now.song?.artist { Text(verbatim: artist).font(.system(size: 13, weight: .medium)).opacity(0.7) }
                    }
                    .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .id(Shown(song: now.song?.id, line: index))
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: 22).combined(with: .opacity), removal: .offset(y: -22).combined(with: .opacity)))
        }
        .padding(.trailing, 8)
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: Shown(song: now.song?.id, line: index))
    }
}

private struct SungLine: View {
    @Environment(NowPlaying.self) private var now
    let line: LyricLine, nextStartMS: Double?
    private let look = Look()

    init(line: LyricLine, nextStartMS: Double?) { (self.line, self.nextStartMS) = (line, nextStartMS) }

    var body: some View {
        let fill = LineFill(text: line.words, line: line, nextStartMS: nextStartMS, wordAtATime: look.wordStyle == .word)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !now.isPlaying || look.wordStyle == .line)) { _ in
            Text(look.wordStyle == .line ? AttributedString(line.words) : lit(fill))
                .font(.system(size: 18, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .accessibilityLabel(line.words)
    }

    private func lit(_ fill: LineFill) -> AttributedString {
        zip(line.words, fill.lit(at: now.lyricTimeMS(), count: line.words.count)).reduce(into: AttributedString()) { text, letter in
            var next = AttributedString(String(letter.0))
            next.foregroundColor = .white.opacity(0.4 + 0.6 * Double(letter.1) / 255)
            text += next
        }
    }
}

private struct PointerWatch: NSViewRepresentable {
    let onChange: (Bool) -> Void
    func makeNSView(context: Context) -> Watch { Watch() }
    func updateNSView(_ view: Watch, context: Context) { view.onChange = onChange }

    final class Watch: NSView {
        var onChange: (Bool) -> Void = { _ in }
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        }
        override func mouseEntered(with event: NSEvent) { onChange(true) }
        override func mouseExited(with event: NSEvent) { onChange(false) }
    }
}
