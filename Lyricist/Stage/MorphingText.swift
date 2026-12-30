import SwiftUI

struct MorphingButtonText: View, Animatable {  // one number moves the bubble and both texts, so nothing can come early or late
    let long, short: String
    var isShort: Bool { progress > 0.5 }
    var progress: Double
    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let p = min(1, max(0, progress))
        Between(progress: p) {
            Text(long).fixedSize().scaleEffect(1 - 0.6 * p).blur(radius: 3 * p).opacity(max(0, 1 - p / 0.5))
            Text(short).underline(pattern: .solid, color: .white.opacity(0.45)).fixedSize()
                .scaleEffect(1.5 - 0.5 * p).blur(radius: 3 * (1 - p)).opacity(max(0, (p - 0.42) / 0.58))
        }
        .accessibilityElement().accessibilityLabel(isShort ? short : long)
    }

}

private struct Between: Layout {
    var progress: Double
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let a = subviews[0].sizeThatFits(.unspecified), b = subviews[1].sizeThatFits(.unspecified)
        return CGSize(width: a.width + (b.width - a.width) * progress, height: a.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews { view.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified) }
    }
}

struct PlayPauseLabel: View, Animatable {  // the icon melts, the word changes with it and the pair stays in the middle
    var pause: Double
    let size: CGFloat
    nonisolated var animatableData: Double {
        get { pause }
        set { pause = newValue }
    }

    var body: some View {
        let p = min(1, max(0, pause))
        HStack(spacing: 6) {
            PlayPauseIcon(play: 1 - pause, size: size, color: .black)
            Between(progress: pause) {
                Text("Play").fixedSize().scaleEffect(1 - 0.15 * p).blur(radius: 3 * p).opacity(max(0, 1 - p / 0.6))
                Text("Pause").fixedSize().scaleEffect(0.85 + 0.15 * p).blur(radius: 3 * (1 - p)).opacity(max(0, (p - 0.4) / 0.6))
            }
        }
        .foregroundStyle(.black)
        .accessibilityElement().accessibilityLabel(pause > 0.5 ? "Pause" : "Play")
    }
}

struct PouredLabel: View, Animatable {  // white spreads from the icon over the whole button, and the words turn dark just where it is
    let name, symbol: String, height: CGFloat
    var full: Double
    nonisolated var animatableData: Double {
        get { full }
        set { full = newValue }
    }

    var body: some View {
        let label = Label(name, systemImage: symbol).frame(maxWidth: .infinity).frame(height: height)
        label
            .overlay {
                label.foregroundStyle(.black).background(.white)
                    .mask { GeometryReader { geo in
                        let start = geo.size.width * 0.31, wide = 2 * max(0, full) * hypot(geo.size.width - start, geo.size.height)
                        Circle().frame(width: wide, height: wide).position(x: start, y: geo.size.height / 2)
                    } }
                    .opacity(min(1, max(0, full / 0.12)))  // a last speck would only smudge the icon
                    .accessibilityHidden(true)
            }
            .clipShape(.capsule)
    }
}
