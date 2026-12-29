import SwiftUI

/// Song timeline: elapsed · thin bar · remaining. Drag or click the bar to seek.
struct TimelineBar: View {
    var hidesRemaining = false  // the volume slider stands there
    @Environment(NowPlaying.self) private var now
    @State private var dragFraction: Double?
    @State private var hoverX: CGFloat?
    private var hovering: Bool { hoverX != nil }
    // The player is asked twice a second; between answers the bar runs on the clock, so it glides instead of stepping.
    @State private var readMS = 0.0
    @State private var readAt = Date()
    @State private var durationMS = 0.0
    @State private var jump: (from: Double, at: Date)?  // the dot is on its way from here
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let jumpSeconds = 0.45

    private struct Playback: Equatable { let song: String?, playing: Bool }

    private func read() {
        let shown = shownFraction, expected = fraction
        durationMS = now.player.durationMS
        readMS = now.player.positionMS ?? 0
        readAt = .now
        if abs(fraction - expected) > 0.004 { jump(from: shown) }  // a clicked lyric, a new song, a seek in Spotify
    }

    private var elapsedMS: Double { readMS + (now.isPlaying ? max(0, Date.now.timeIntervalSince(readAt)) * 1000 : 0) }
    /// Where the song is, or where the pointer holds the bar.
    private var fraction: Double { dragFraction ?? (durationMS > 0 ? min(1, elapsedMS / durationMS) : 0) }
    /// Where the dot is drawn: it glides to a new spot, the music is already there.
    private var shownFraction: Double {
        guard let jump else { return fraction }
        let left = max(0, 1 - Date.now.timeIntervalSince(jump.at) / Self.jumpSeconds)
        return fraction + (jump.from - fraction) * left * left * left
    }
    private func jump(from shown: Double) { if !reduceMotion { jump = (shown, .now) } }

    var body: some View {
        TimelineView(.animation(minimumInterval: jump == nil ? 1.0 / 30 : nil, paused: !now.isPlaying && jump == nil)) { _ in
            let shown = shownFraction
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(.white.opacity(0.6)).frame(width: geo.size.width * shown)
                        // Knob: small dot at the playhead, grows while hovered/dragged.
                        let knob: CGFloat = hovering || dragFraction != nil ? 12 : 8
                        Circle().fill(.white.opacity(0.9))
                            .frame(width: knob, height: knob)
                            .shadow(color: .black.opacity(0.25), radius: 2)
                            .offset(x: geo.size.width * shown - knob / 2)
                    }
                    .frame(height: hovering || dragFraction != nil ? 6 : 4)
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged {
                                if dragFraction == nil { jump(from: shownFraction) }
                                dragFraction = max(0, min(1, $0.location.x / geo.size.width))
                            }
                            .onEnded { _ in
                                if let f = dragFraction, durationMS > 0 {
                                    now.seek(toMS: f * durationMS)
                                    readMS = f * durationMS
                                    readAt = .now
                                }
                                // keep the dragged spot a moment so the bar doesn't jump back before the player reports it
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                    let shown = shownFraction
                                    dragFraction = nil
                                    jump(from: shown)
                                }
                            }
                    )
                    .onContinuousHover { phase in
                        if case .active(let p) = phase { hoverX = max(0, min(geo.size.width, p.x)) } else { hoverX = nil }
                    }
                    .animation(.easeOut(duration: 0.15), value: hovering)
                    .overlay {
                        if let x = hoverX, dragFraction == nil, durationMS > 0 {  // the time a click would go to
                            TipLabel(text: Self.format(x / geo.size.width * durationMS)).position(x: x, y: -16).transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.12), value: hovering)
                }
                .frame(height: 14)
                HStack {
                    Text(Self.format(fraction * durationMS))
                    Spacer()
                    Text("−" + Self.format(durationMS - fraction * durationMS))
                        .opacity(hidesRemaining ? 0 : 1).animation(.easeOut(duration: 0.15), value: hidesRemaining)
                }
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .opacity(0.6)
            }
            .accessibilityElement()
            .accessibilityLabel("Position")
            .accessibilityValue(Self.format(fraction * durationMS))
            .accessibilityAdjustableAction { now.seek(toMS: elapsedMS + ($0 == .increment ? 10_000 : -10_000)) }
        }
        .onChange(of: now.lineIndex) { read() }
        .task(id: jump?.at) {
            if jump != nil, (try? await Task.sleep(for: .seconds(Self.jumpSeconds))) != nil { jump = nil }
        }
        .task(id: Playback(song: now.song?.id, playing: now.isPlaying)) {
            while !Task.isCancelled {
                read()
                try? await Task.sleep(for: .seconds(now.isPlaying ? 0.5 : 1.5))  // slower while paused; still catches seeks
            }
        }
    }

    static func format(_ ms: Double) -> String {
        let s = max(0, Int(ms / 1000))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
