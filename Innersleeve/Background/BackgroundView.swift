//
//  BackgroundView.swift
//  Innersleeve (from Lyric Fever)
//
//  Created by Avi Wadhwa on 2025-07-19.
//
import SwiftUI

struct BackgroundView: View {
    let colors: [SwiftUI.Color]
    /// Seconds for one drift of the color spots; 0 = still.
    let duration: Double
    /// What was picked (album or a color). When this changes the fade is quick; a skipped song gets the slow blend.
    let pick: Int
    @Binding var points: ColorSpots  // positions only; the colors come from `fade`

    @State var bias: Float = 0.002
    @State var power: Float = 2.5
    @State var noise: Float = 2
    @State private var fade = ColorFade()
    @State private var fading = false

    private struct Look: Equatable { let colors: [Color], pick: Int }

    var body: some View {
        TimelineView(.animation(paused: !fading)) { _ in
            MulticolorGradient(points: points, colors: fade.value(at: .now), bias: bias, power: power, noise: noise)
        }
        .onAppear {
            points = (0..<ColorFade.spots).map { _ in .random(withColor: .black) }
            fade = ColorFade(to: colors)
        }
        // Skipped song: the original 5 s blend, spots gliding to new places. A pick in settings: 1 s, spots stay on their path.
        .onChange(of: Look(colors: colors, pick: pick)) { old, new in
            let quick = old.pick != new.pick
            fade = ColorFade(from: fade.value(at: .now), to: new.colors, seconds: quick ? 1 : 5, curve: quick ? .easeOut : .easeInOut)
            fading = true
            if !quick { move(over: 5) }
        }
        .task(id: fade.start) {
            if (try? await Task.sleep(for: .seconds(fade.seconds + 0.1))) != nil { fading = false }
        }
        .onChange(of: duration) { move(over: duration > 0 ? duration : 2) }
        .task(id: duration) {
            guard duration > 0 else { return }
            while (try? await Task.sleep(for: .seconds(duration))) != nil { move(over: duration) }
        }
    }

    private func move(over seconds: Double) {
        withAnimation(.easeInOut(duration: seconds)) {
            points = points.map { .random(withColor: $0.color) }
        }
    }
}

/// Blends the background colors, always from what is on screen now. Not withAnimation: SwiftUI adds overlapping
/// animations up, and a short one over a long one overshoots into neon.
struct ColorFade {
    static let spots = 8  // the shader's limit; always all of them, a changing count made spots pop in and out
    var from: [Color.Resolved] = [], to: [Color.Resolved] = []
    var start = Date.distantPast, seconds = 0.0, curve = UnitCurve.easeInOut

    init() {}
    init(from: [Color.Resolved] = [], to colors: [Color], seconds: Double = 0, curve: UnitCurve = .easeInOut) {
        let source = colors.isEmpty ? [.black] : colors
        to = (0..<Self.spots).map { source[$0 % source.count].resolve(in: .init()) }
        self.from = from.count == to.count ? from : to
        self.seconds = seconds
        self.curve = curve
        start = .now
    }

    func value(at date: Date) -> [Color.Resolved] {
        let t = seconds > 0 ? min(1, max(0, date.timeIntervalSince(start) / seconds)) : 1
        guard t < 1 else { return to }
        let p = curve.value(at: t)
        return zip(from, to).map { a, b in
            var step = b.animatableData - a.animatableData
            step.scale(by: p)
            var c = a
            c.animatableData = a.animatableData + step
            return c
        }
    }
}

/// Backgrounds to pick instead of the album's colors. Colors are stored as 0xRRGGBB.
enum BackgroundColor {
    static let album = -1
    static let presets: [(name: String, rgb: Int)] = [
        ("Midnight", 0x1B2A6B), ("Ocean", 0x0E6E8C), ("Forest", 0x1F6B45), ("Purple", 0x5B2A9D),
        ("Rose", 0xA83262), ("Ember", 0xB0481E), ("Graphite", 0x3A3A3E), ("Black", 0x000000),
    ]

    /// The edge glow's colors for a picked background: the same hue, lit up. Greys and black glow light grey.
    static func glow(of rgb: Int) -> GlowPalette {
        let base = NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        return GlowPalette(colors: [(0, 0.95), (0.05, 0.8), (-0.05, 0.9), (0.02, 0.55)].map { shift, vivid in
            let c = NSColor(colorSpace: .sRGB, hue: (base.hueComponent + shift + 1).truncatingRemainder(dividingBy: 1),
                            saturation: base.saturationComponent * vivid, brightness: 0.95, alpha: 1)
            return SIMD3(Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent))
        })
    }

    /// One color → five close shades, so the background still moves. Brightness is capped to keep white lyrics readable.
    static func shades(of rgb: Int) -> [Color] {
        let base = NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        let (h, s, b) = (base.hueComponent, base.saturationComponent, min(base.brightnessComponent, 0.7))
        return [(0, 1), (0.04, 0.75), (-0.04, 0.6), (0.02, 0.4), (-0.02, 1.25)].map { shift, light in
            Color(nsColor: NSColor(colorSpace: .sRGB, hue: (h + shift + 1).truncatingRemainder(dividingBy: 1),
                                   saturation: s, brightness: min(b * light, 0.75), alpha: 1))
        }
    }
}

/// The system color panel, reporting each change live. (SwiftUI's ColorPicker can't sit inside a context menu.)
@MainActor final class BackgroundColorPanel: NSObject {
    static let shared = BackgroundColorPanel()
    private var onPick: ((Int) -> Void)?

    func open(from rgb: Int, onPick: @escaping (Int) -> Void) {
        let panel = NSColorPanel.shared
        self.onPick = nil  // setting the start color below must not count as a pick
        panel.showsAlpha = false
        panel.collectionBehavior.insert(.fullScreenAuxiliary)  // shows over the full screen window
        if rgb >= 0 {
            panel.color = NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                                  blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        panel.setTarget(self)
        panel.setAction(#selector(changed))
        self.onPick = onPick
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func changed(_ panel: NSColorPanel) {
        guard let c = panel.color.usingColorSpace(.sRGB) else { return }
        let byte = { (v: CGFloat) in Int((max(0, min(1, v)) * 255).rounded()) }
        onPick?(byte(c.redComponent) << 16 | byte(c.greenComponent) << 8 | byte(c.blueComponent))
    }
}
