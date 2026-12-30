import SwiftUI

struct GrowingText: View, Animatable {  // one set of letters, drawn smaller: a new font size on every frame put each letter on a new pixel, and they trembled
    let text: String
    var size: Double
    let weight: Font.Weight
    private static let full = 76.0
    nonisolated var animatableData: Double {
        get { size }
        set { size = newValue }
    }

    private var tracking: Double {  // the air San Francisco has between letters at this size, next to what it has at 76
        size < 22 ? 0.0127 + (22 - size) * 0.0036 : 0.0127 * min(1, max(0, 76 - size) / 46)
    }

    var body: some View {
        let scale = size / Self.full
        Shrunk(scale: scale) {
            Text(verbatim: text).font(.system(size: Self.full, weight: weight)).tracking(tracking * Self.full).textRenderer(Drawn(scale: scale))
        }
    }

    private struct Drawn: TextRenderer {
        let scale: Double
        func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
            ctx.scaleBy(x: scale, y: scale)
            for line in layout { ctx.draw(line, options: .disablesSubpixelQuantization) }
        }
    }

    private struct Shrunk: Layout {
        let scale: Double
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews[0].sizeThatFits(.init(width: proposal.width.map { $0 / scale }, height: nil))
            return CGSize(width: size.width * scale, height: size.height * scale)
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: .init(width: bounds.width / scale + 1, height: nil))
        }
    }
}
