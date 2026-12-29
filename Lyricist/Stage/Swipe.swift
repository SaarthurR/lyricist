import AppKit

@MainActor final class SwipeReader {
    var onMove: (CGFloat) -> Void = { _ in }
    var onEnd: (_ distance: CGFloat, _ speed: CGFloat) -> Void = { _, _ in }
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
        guard event.momentumPhase.isEmpty else { return isMine != false }
        guard !event.phase.isEmpty else { return false }
        if event.phase.contains(.began) { (x, y, speed, at, isMine) = (0, 0, 0, event.timestamp, nil) }
        let step = event.scrollingDeltaX * (event.isDirectionInvertedFromDevice ? 1 : -1)  // the way the fingers go
        x += step
        y += event.scrollingDeltaY
        if event.timestamp > at { speed = speed * 0.6 + step / (event.timestamp - at) * 0.4; at = event.timestamp }
        if isMine == nil, abs(x) + abs(y) > 5 { isMine = abs(x) > abs(y) }
        guard isMine == true else { return false }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) { finish() } else { onMove(x) }
        return true
    }

    private func finish() {
        onEnd(x, speed)
        (x, y, speed) = (0, 0, 0)
        isMine = isListening ? isMine : nil
    }
}
