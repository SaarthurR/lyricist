import SwiftUI

struct PlayPauseIcon: View, Animatable {  // sources in licenses/README.md; `pour` in docs/live.js is its copy
    var play: Double  // 0 = pause, 1 = play
    let size: CGFloat
    var color = Color.white

    nonisolated var animatableData: Double {
        get { play }
        set { play = newValue }
    }

    var body: some View {
        let wet = max(0, sin(.pi * play)), blur = 1.3 * wet * size / 24
        let icon = Halves(play: play, wet: wet).fill(color).stroke(color, style: StrokeStyle(lineWidth: size / 12, lineJoin: .round)).frame(width: size, height: size).padding(size / 4)
        ZStack {
            if blur > 0.05 {
                icon.blur(radius: blur).colorEffect(ShaderLibrary.hardEdge(.float(max(1, blur * 9))))
            } else {
                icon
            }
        }
        .padding(-size / 4)
        .compositingGroup()  // fill and outline fade as one
    }

    private struct Halves: Shape {
        let play, wet: Double

        func path(in rect: CGRect) -> Path {
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
            func between(_ pause: Double, _ triangle: Double) -> Double { pause + (triangle - pause) * play }
            let left = between(10, 13), right = between(14, 13), top = between(5, 8.25), tip = max(0, 7 * (1 - play)), bulge = 3 * wet
            var path = Path()
            path.move(to: point(7, between(5, 4.5)))
            path.addLine(to: point(left, top))
            path.addQuadCurve(to: point(left, 24 - top), control: point(left + bulge, 12))
            path.addLine(to: point(7, between(19, 19.5)))
            path.closeSubpath()
            path.move(to: point(right, top))
            path.addLine(to: point(between(17, 19), 12 - tip))
            path.addLine(to: point(between(17, 19), 12 + tip))
            path.addLine(to: point(right, 24 - top))
            path.addQuadCurve(to: point(right, top), control: point(right - bulge, 12))
            path.closeSubpath()
            return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
        }
    }
}
