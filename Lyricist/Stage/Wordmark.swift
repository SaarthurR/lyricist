import SwiftUI

/// The name, as big as the web page has it. The two dots are drops of liquid metal.
struct Wordmark: View {
    let width: CGFloat
    @State private var startedAt = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let scale = width / Self.shape.box.width
        ZStack(alignment: .topLeading) {
            Letters().fill(.white)
            ForEach(Self.shape.dots.indices, id: \.self) { i in
                let dot = Self.shape.dots[i], side = max(dot.width, dot.height) * 1.12 * scale
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { context in
                    let time = 1.2 + Double(i) * 2.6 + context.date.timeIntervalSince(startedAt) * 0.45
                    Rectangle().colorEffect(ShaderLibrary.liquidMetal(.boundingRect, .float(time)))
                }
                .frame(width: side, height: side)
                .offset(x: dot.midX * scale - side / 2, y: dot.midY * scale - side / 2)
            }
        }
        .frame(width: width, height: Self.shape.box.height * scale, alignment: .topLeading)
        .accessibilityElement()
        .accessibilityLabel("Lyricist")
        .accessibilityAddTraits(.isHeader)
    }

    private struct Letters: Shape {
        func path(in rect: CGRect) -> Path {
            let scale = rect.width / Wordmark.shape.box.width
            return Path(Wordmark.shape.letters).applying(.init(scaleX: scale, y: scale))
        }
    }

    /// The word in the system font, y down, with its dots taken off and measured.
    private static let shape: (letters: CGPath, dots: [CGRect], box: CGRect) = {
        let font = NSFont.systemFont(ofSize: 400, weight: .bold), letters = CGMutablePath()
        var dots: [CGRect] = [], x: CGFloat = 0
        for character in "Lyricist".utf16 {
            var unit = character, glyph = CGGlyph(), step = CGSize.zero
            CTFontGetGlyphsForCharacters(font, &unit, &glyph, 1)
            CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &step, 1)
            var place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: x, ty: 0)
            if let outline = CTFontCreatePathForGlyph(font, glyph, &place) {
                var parts = outline.componentsSeparated()
                if parts.count == 2, let dot = parts.min(by: { $0.boundingBoxOfPath.minY < $1.boundingBoxOfPath.minY }) {
                    dots.append(dot.boundingBoxOfPath)
                    parts.removeAll { $0 == dot }
                }
                parts.forEach { letters.addPath($0) }
            }
            x += step.width - 400 * 0.05  // as tight as the web page
        }
        let box = dots.reduce(letters.boundingBoxOfPath) { $0.union($1) }
        var home = CGAffineTransform(translationX: -box.minX, y: -box.minY)
        return (letters.copy(using: &home) ?? letters, dots.map { $0.applying(home) }, box)
    }()
}
