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
}
