//  MulticolorGradient.swift
//  from RandomPathAnimation (Alexey Vorobyov), via Lyric Fever (Avi Wadhwa)
import SwiftUI

struct Spots: VectorArithmetic {  // where the 8 colors are, as x and y after each other, 0...1
    var xy = SIMD16<Double>.zero

    static func random() -> Spots { Spots(xy: .random(in: 0..<1)) }
    static var zero: Spots { Spots() }
    static func + (a: Spots, b: Spots) -> Spots { Spots(xy: a.xy + b.xy) }
    static func - (a: Spots, b: Spots) -> Spots { Spots(xy: a.xy - b.xy) }
    mutating func scale(by k: Double) { xy *= k }
    var magnitudeSquared: Double { (xy * xy).sum() }
}

@MainActor
struct MulticolorGradient: View, @MainActor Animatable {
    var spots: Spots
    var colors: [Color.Resolved]  // one per spot; not animated by SwiftUI, see ColorFade

    var animatableData: Spots {
        get { spots }
        set { spots = newValue }
    }

    var body: some View {
        var numbers = (0..<16).map { Float(spots.xy[$0]) }  // like Spots in the shader: 8 places, then 8 colors
        for c in colors { numbers += [c.red, c.green, c.blue, 0].map { max(0, min(1, $0)) } }
        return Rectangle().colorEffect(ShaderLibrary.gradient(.boundingRect, .data(numbers.withUnsafeBytes { Data($0) })))
    }
}
