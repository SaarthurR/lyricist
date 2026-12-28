import SwiftUI

/// Song timeline: elapsed · thin bar · remaining. Drag or click the bar to seek.
struct TimelineBar: View {
    @Environment(NowPlaying.self) private var now
    @State private var dragFraction: Double?
    @State private var hovering = false
    // The player is asked twice a second; between answers the bar runs on the clock, so it glides instead of stepping.
    @State private var readMS = 0.0
    @State private var readAt = Date()
    @State private var durationMS = 0.0

    private struct Playback: Equatable { let song: String?, playing: Bool }

    private func read() {
        durationMS = now.player.durationMS
        readMS = now.player.positionMS ?? 0
        readAt = .now
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !now.isPlaying)) { _ in
            let elapsedMS = readMS + (now.isPlaying ? max(0, Date.now.timeIntervalSince(readAt)) * 1000 : 0)
            let fraction = dragFraction ?? (durationMS > 0 ? min(1, elapsedMS / durationMS) : 0)
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(.white.opacity(0.6)).frame(width: geo.size.width * fraction)
                        // Knob: small dot at the playhead, grows while hovered/dragged.
                        let knob: CGFloat = hovering || dragFraction != nil ? 12 : 8
                        Circle().fill(.white.opacity(0.9))
                            .frame(width: knob, height: knob)
                            .shadow(color: .black.opacity(0.25), radius: 2)
                            .offset(x: geo.size.width * fraction - knob / 2)
                    }
                    .frame(height: hovering || dragFraction != nil ? 6 : 4)
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { dragFraction = max(0, min(1, $0.location.x / geo.size.width)) }
                            .onEnded { _ in
                                if let f = dragFraction, durationMS > 0 {
                                    now.seek(toMS: f * durationMS)
                                    readMS = f * durationMS
                                    readAt = .now
                                }
                                // keep the dragged spot a moment so the bar doesn't jump back before the player reports it
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dragFraction = nil }
                            }
                    )
                    .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
                }
                .frame(height: 14)
                HStack {
                    Text(Self.format(fraction * durationMS))
                    Spacer()
                    Text("−" + Self.format(durationMS - fraction * durationMS))
                }
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .opacity(0.6)
            }
            .accessibilityElement()
            .accessibilityLabel("Position")
            .accessibilityValue(Self.format(fraction * durationMS))
            .accessibilityAdjustableAction { now.seek(toMS: elapsedMS + ($0 == .increment ? 10_000 : -10_000)) }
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
