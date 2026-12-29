import AppKit
import SwiftUI

@MainActor @Observable final class Box { var open = true }
struct Root: View {
    @Bindable var box: Box
    let now: NowPlaying, updater: Updater
    var body: some View { StageView(settingsOpen: $box.open).environment(now).environment(updater).task { now.refresh() } }
}
extension NSView { @objc func always(_ event: NSEvent?) -> Bool { true } }
final class Host<Content: View>: NSHostingView<Content> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }
final class Offscreen: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
    override func constrainFrameRect(_ rect: NSRect, to screen: NSScreen?) -> NSRect { rect }
}

@main struct ClickOut {
    /// The real stage in a window outside every screen, clicked with made-up events. Run with -demo cover.png -glowAsked YES -glowOn NO.
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        // The window is never in front, and SwiftUI drops a first click in a window behind.
        method_exchangeImplementations(class_getInstanceMethod(NSView.self, #selector(NSView.acceptsFirstMouse(for:)))!,
                                       class_getInstanceMethod(NSView.self, #selector(NSView.always(_:)))!)
        let box = Box(), demo = Demo(), size = NSSize(width: 1280, height: 800)
        let window = Offscreen(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = Host(rootView: Root(box: box, now: NowPlaying(player: demo, isDemo: true), updater: Updater()).frame(width: size.width, height: size.height))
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
        saved.set(0.77, forKey: "glowAmount"); saved.set("word", forKey: "wordStyle"); saved.set(false, forKey: "showCover")
        Look().reset(); Look().reset(); settle(1)
        guard Look().glowAmount == 0.34, Look().showCover else { print("FAILED: reset"); exit(1) }
        saved.set(0.5, forKey: "glowAmount")
        Look().undoReset(); settle(1)
        guard Look().glowAmount == 0.77, Look().wordStyle == .word, !Look().showCover, !Look().canUndoReset else { print("FAILED: undo brings the old settings back"); exit(1) }
        Look().reset()
        settle(3)
        click(950, 44, leavesOpen: true, "a click on the settings keeps them open")
        click(20, 400, draggedBy: 150, leavesOpen: true, "a drag beside the settings keeps them open")
        click(20, 400, leavesOpen: false, "a click beside the song closes the settings")
        click(233, 300, leavesOpen: false, "a click on the cover closes the settings")
        click(900, 60, leavesOpen: false, "a click between the lyrics closes the settings")
        demo.togglePlayback()
        settle(1)
        func cells(in view: NSView) -> [LyricCellView] { (view as? LyricCellView).map { [$0] } ?? view.subviews.flatMap(cells) }
        box.open = true
        settle(1)
        let words = cells(in: window.contentView!).map { $0.convert($0.textRect, to: nil) }.filter { $0.midY > 100 && $0.midY < 350 }
        guard let line = words.first, let before = demo.positionMS else { print("FAILED: no lyrics to click"); exit(1) }
        click(line.midX, size.height - line.midY, leavesOpen: false, "a click on a lyric closes the settings")
        guard demo.positionMS != before else { print("FAILED: that click still jumps to the line"); exit(1) }
        print("ok")
    }
}
