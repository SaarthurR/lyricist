import SwiftUI

@MainActor final class SwipeReader {
    var onMove: (CGFloat) -> Void = { _ in }
    var onEnd: (_ distance: CGFloat, _ speed: CGFloat) -> Void = { _, _ in }
    var onScroll: (NSEvent) -> Bool = { _ in false }  // everything that isn't a swipe
    private var monitor: Any?
    private var x = 0.0, y = 0.0, speed = 0.0, at = 0.0
    private var isMine: Bool?

    var isListening = false {
        didSet {
            guard isListening != oldValue else { return }
            if isListening {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    MainActor.assumeIsolated { self?.takes(event) == true } ? nil : event
                }
            } else {
                monitor.map(NSEvent.removeMonitor)
                monitor = nil
                if isMine == true { finish() }
            }
        }
    }

    private func takes(_ event: NSEvent) -> Bool {
        guard event.momentumPhase.isEmpty else { return isMine == false ? onScroll(event) : true }
        guard !event.phase.isEmpty else { return onScroll(event) }
        if event.phase.contains(.began) { (x, y, speed, at, isMine) = (0, 0, 0, event.timestamp, nil) }
        let step = event.scrollingDeltaX * (event.isDirectionInvertedFromDevice ? 1 : -1)  // the way the fingers go
        x += step
        y += event.scrollingDeltaY
        if event.timestamp > at { speed = speed * 0.6 + step / (event.timestamp - at) * 0.4; at = event.timestamp }
        if isMine == nil, abs(x) + abs(y) > 5 { isMine = abs(x) > abs(y) }
        guard isMine == true else { return onScroll(event) }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) { finish() } else { onMove(x) }
        return true
    }

    private func finish() {
        onEnd(x, speed)
        (x, y, speed) = (0, 0, 0)
        isMine = isListening ? isMine : nil
    }
}

@MainActor final class Wheel: NSObject {  // moves a list itself: macOS's own stretch at the ends has to be scrolled back first when the fingers turn around
    var onRun: (Bool) -> Void = { _ in }
    private var link: CADisplayLink?
    var isResting: Bool { link == nil }
    private weak var list: NSScrollView?
    private var at = 0.0, goal = 0.0, speed = 0.0
    private var give = 0.0, giveSpeed = 0.0  // the stretch past an end, apart from the place, so turning around costs nothing
    private var isHeld = false, last = 0.0

    func takes(_ event: NSEvent) -> Bool {
        let phase = event.phase.union(event.momentumPhase), isTouch = !phase.isEmpty, isCalm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard !phase.contains(.mayBegin), isTouch || !isCalm && abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX), let window = event.window else { return false }
        if link == nil || phase.contains(.began) && event.momentumPhase.isEmpty {
            guard let list = window.contentView?.hitTest(window.mouseLocationOutsideOfEventStream)?.enclosingScrollView, end(of: list) > 0 else { return false }
            if link == nil || list !== self.list { start(list, in: window) }
        }
        guard let list else { return false }
        last = event.timestamp
        isHeld = isTouch && phase.isDisjoint(with: [.ended, .cancelled])
        guard isTouch else {
            goal = min(end(of: list), max(0, goal - event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 30)))
            return true
        }
        let step = -event.scrollingDeltaY, want = at + step
        at = min(end(of: list), max(0, want))
        (goal, speed) = (at, 0)
        if step * giveSpeed < 0 { giveSpeed = 0 }
        if !isCalm { giveSpeed += (want - at) * 4 / (1 + abs(give) / 20) }
        draw()
        return true
    }

    func letGo() { isHeld = false }

    func stop() {
        guard link != nil else { return }
        link?.invalidate()
        link = nil
        isHeld = false
        onRun(false)
    }

    private func start(_ list: NSScrollView, in window: NSWindow) {
        stop()
        self.list = list
        at = list.contentView.bounds.minY
        (goal, speed, give, giveSpeed) = (at, 0, 0, 0)
        link = (window.screen ?? .main)?.displayLink(target: self, selector: #selector(step))
        link?.add(to: .main, forMode: .common)
        onRun(true)
    }

    @objc private func step(_ link: CADisplayLink) {
        guard list != nil else { return stop() }
        let t = min(0.05, link.targetTimestamp - link.timestamp)
        pull(&at, to: goal, &speed, t)
        pull(&give, to: 0, &giveSpeed, t)
        let isDone = !isHeld && ProcessInfo.processInfo.systemUptime - last > 0.1 && abs(at - goal) < 0.3 && abs(speed) < 8 && abs(give) < 0.3 && abs(giveSpeed) < 8
        if isDone { (at, give) = (goal, 0) }
        draw()
        if isDone { stop() }
    }

    private func pull(_ x: inout Double, to goal: Double, _ speed: inout Double, _ t: Double) {
        let pull = 13.0, gap = x - goal, push = speed + pull * gap, left = exp(-pull * t)
        x = goal + (gap + push * t) * left
        speed = (speed - pull * push * t) * left
    }

    private func end(of list: NSScrollView) -> Double { max(0, (list.documentView?.frame.height ?? 0) - list.contentView.bounds.height) }

    private func draw() {
        guard let list else { return }
        list.contentView.scroll(to: NSPoint(x: 0, y: at + give))
        list.reflectScrolledClipView(list.contentView)
    }
}

struct SteadyScroll: ViewModifier {
    @State private var reader = SwipeReader()
    @State private var wheel = Wheel()

    func body(content: Content) -> some View {
        content
            .onContinuousHover { phase in if case .active = phase { reader.isListening = true } else { reader.isListening = false; wheel.letGo() } }
            .onAppear { reader.onScroll = wheel.takes }
            .onDisappear { reader.isListening = false; wheel.stop() }
    }
}
