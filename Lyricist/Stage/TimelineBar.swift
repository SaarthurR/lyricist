import SwiftUI

struct TimelineBar: View {
    var hidesRemaining = false
    @Environment(NowPlaying.self) private var now
    @State private var dragFraction: Double?
    @State private var hoverX: CGFloat?
    private var hovering: Bool { hoverX != nil }
    @State private var jump: (from: Double, at: Date)?  // the dot is on its way from here
    @State private var dropped = 0  // the leap of a dropped dot, which is there already
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let jumpSeconds = 0.45

    /// Where the song is, or where the pointer holds the bar.
    private var fraction: Double { dragFraction ?? now.fraction }
    /// Where the dot is drawn: it glides to a new spot, the music is already there.
    private var shownFraction: Double {
        guard let jump else { return fraction }
        let left = max(0, 1 - Date.now.timeIntervalSince(jump.at) / Self.jumpSeconds)
        return fraction + (jump.from - fraction) * left * left * left
    }
    private func jump(from shown: Double) { if !reduceMotion { jump = (shown, .now) } }

    var body: some View {
        let durationMS = now.durationMS
        TimelineView(.animation(minimumInterval: jump == nil ? 1.0 / 60 : nil, paused: !now.isPlaying && jump == nil)) { _ in
            let shown = shownFraction
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Track(shown: shown, grown: hovering || dragFraction != nil ? 1 : 0).padding(.horizontal, -Track.air)
                    }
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
                                    dropped = now.leaps
                                }
                                dragFraction = nil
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
            .accessibilityAdjustableAction { now.skip(seconds: $0 == .increment ? 10 : -10) }
        }
        .onChange(of: now.leaps) { if now.leaps != dropped { jump(from: now.leapFrom) } }  // a clicked lyric, a new song, a seek in Spotify
        .task(id: jump?.at) {
            if jump != nil, (try? await Task.sleep(for: .seconds(Self.jumpSeconds))) != nil { jump = nil }
        }
    }

    static func format(_ ms: Double) -> String {
        let s = max(0, Int(ms / 1000))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

private struct Track: View, Animatable {  // drawn, not laid out: layout moves in whole pixels, and at 3 points a second each one shows as a step
    let shown: Double
    var grown: Double
    static let air = 10.0
    nonisolated var animatableData: Double {
        get { grown }
        set { grown = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let width = size.width - 2 * Self.air, height = 4 + 2 * grown, x = Self.air + width * shown, knob = 8 + 4 * grown
            func bar(to end: Double) -> Path { Path(roundedRect: CGRect(x: Self.air, y: (size.height - height) / 2, width: end, height: height), cornerRadius: height / 2) }
            context.fill(bar(to: width), with: .color(.white.opacity(0.2)))
            context.fill(bar(to: width * shown), with: .color(.white.opacity(0.6)))
            context.addFilter(.shadow(color: .black.opacity(0.25), radius: 2))
            context.fill(Path(ellipseIn: CGRect(x: x - knob / 2, y: (size.height - knob) / 2, width: knob, height: knob)), with: .color(.white.opacity(0.9)))
        }
        .frame(height: 20)
        .allowsHitTesting(false)
    }
}
