import SwiftUI

/// Sits beside the song, so every change shows on the real thing at once.
struct SettingsPanel: View {
    let albumColors: [Color]
    let close: () -> Void
    private let look = Look()
    @State private var playing: WordStyle?  // the tile under the pointer
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Settings").font(.system(size: 20, weight: .bold))
                    Spacer()
                    Button { look.reset() } label: {
                        Text("Reset to defaults").font(.system(size: 12, weight: .medium)).padding(.horizontal, 12).frame(height: 28)
                            .background(.white.opacity(0.12), in: .capsule).contentShape(.capsule)
                    }
                    .buttonStyle(Press())
                    Button(action: close) {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).frame(width: 28, height: 28)
                            .background(.white.opacity(0.12), in: .circle).contentShape(.circle)
                    }
                    .buttonStyle(Press()).keyboardShortcut(.cancelAction).accessibilityLabel("Close settings")
                }
                lyrics
                background
                glow
            }
            .padding(20)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .tint(.white)
        .background(.black.opacity(0.28), in: .rect(cornerRadius: 22))
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.1)) }
        .clipShape(.rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.25), radius: 30, y: 12)
    }

    private var lyrics: some View {
        section("Lyrics", isOn: look.$showLyrics) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(WordStyle.allCases, id: \.self) { style in
                    Tile(name: style.name, isPicked: look.wordStyle == style) { look.wordStyle = style } picture: {
                        WordStylePicture(style: style, isPlaying: playing == style)
                    }
                    .opacity(playing == nil || playing == style ? 1 : 0.4)
                    .onHover { inside in if inside { playing = style } else if playing == style { playing = nil } }
                }
            }
            .animation(.easeOut(duration: 0.2), value: playing)
            choice("Size", look.$lyricSize, [("Small", 0.8), ("Medium", 1), ("Large", 1.25)])
        }
    }

    private var background: some View {
        section("Background") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 12) {
                swatch("Album colors", BackgroundColor.album, albumColors)
                ForEach(BackgroundColor.presets, id: \.rgb) { swatch($0.name, $0.rgb, BackgroundColor.shades(of: $0.rgb)) }
                customSwatch
            }
            choice("Movement", look.$drift, [("Still", 0), ("Slow", 40), ("Medium", 20), ("Fast", 8)])
        }
    }

    private var glow: some View {
        section("Glow", isOn: look.$glowOn, beside: {
            Picker("Glow", selection: look.$glowAmbient) { Text("Edge").tag(false); Text("Ambient").tag(true) }
                .pickerStyle(.segmented).labelsHidden().fixedSize().padding(.trailing, 8)
        }) {
            if !look.glowAmbient {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(GlowStyle.edges, id: \.self) { style in
                        Tile(name: style.name, isPicked: look.glowStyle == style) { look.glowStyle = style } picture: {
                            MusicGlowView(style: style, amount: 1, reach: 1, reaction: 0.4, isPreview: true, previewColors: glowColors)
                                .background(LinearGradient(colors: Array(pictureColors.prefix(3)), startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.55))
                                .background(.black)
                        }
                    }
                }
            }
            slider("Brightness", look.$glowAmount, 0.05...1)
            slider("Depth", look.$glowReach, 0.1...1)
            slider("Beat", look.$glowReaction, 0...1)
            slider("Snap back", look.$glowSnap, 0...1)
        }
    }

    private var pictureColors: [Color] { look.background == BackgroundColor.album ? albumColors : BackgroundColor.shades(of: look.background) }
    private var glowColors: GlowPalette {
        if look.background != BackgroundColor.album { return BackgroundColor.glow(of: look.background) }
        let lit = albumColors.prefix(4).map { color -> SIMD3<Float> in
            let c = color.resolve(in: .init()), top = max(c.red, c.green, c.blue, 0.05)
            return SIMD3(c.red, c.green, c.blue) / top
        }
        return GlowPalette(colors: (0..<4).map { lit.isEmpty ? .one : lit[$0 % lit.count] })
    }

    // MARK: Parts

    private func section(_ name: String, isOn: Binding<Bool>? = nil, @ViewBuilder beside: () -> some View = { EmptyView() },
                         @ViewBuilder content: () -> some View) -> some View {
        let isOff = isOn?.wrappedValue == false
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(name).font(.system(size: 14, weight: .semibold))
                Spacer()
                beside().opacity(isOff ? 0.35 : 1).disabled(isOff)
                if let isOn {
                    Toggle(name, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(.green)
                }
            }
            VStack(alignment: .leading, spacing: 14) { content() }
                .opacity(isOff ? 0.35 : 1)
                .disabled(isOff)
        }
    }

    private func choice(_ name: String, _ value: Binding<Double>, _ options: [(String, Double)]) -> some View {
        HStack {
            label(name)
            Picker(name, selection: value) { ForEach(options, id: \.1) { Text($0.0).tag($0.1) } }
                .pickerStyle(.segmented).labelsHidden()
        }
    }

    private func slider(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack { label(name); Slider(value: value, in: range).controlSize(.small).accessibilityLabel(name) }
    }

    private func label(_ name: String) -> some View {
        Text(name).font(.system(size: 13)).opacity(0.75).frame(width: 76, alignment: .leading)
    }

    private func swatch(_ name: String, _ rgb: Int, _ colors: [Color]) -> some View {
        dot(name, isPicked: look.background == rgb) { look.background = rgb } fill: {
            LinearGradient(colors: Array(colors.prefix(3)), startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var customSwatch: some View {
        let isCustom = look.background != BackgroundColor.album && !BackgroundColor.presets.contains { $0.rgb == look.background }
        return dot("Your own color", isPicked: isCustom) {
            BackgroundColorPanel.shared.open(from: look.background) { look.background = $0 }
        } fill: {
            ZStack {
                if isCustom { Color(rgb: look.background) } else { Color.white.opacity(0.12) }
                Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
            }
        }
    }

    private func dot(_ name: String, isPicked: Bool, pick: @escaping () -> Void, @ViewBuilder fill: () -> some View) -> some View {
        Button(action: pick) {
            fill().frame(width: 32, height: 32).clipShape(.circle)
                .overlay { Circle().strokeBorder(.white.opacity(0.16)) }
                .padding(4)
                .overlay { Circle().strokeBorder(.white, lineWidth: 2).opacity(isPicked ? 1 : 0) }
                .contentShape(.circle)
        }
        .buttonStyle(Press())
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// A picture of what the choice looks like, with its name under it.
struct Tile<Picture: View>: View {
    let name: String
    let isPicked: Bool
    let pick: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 7) {
                picture
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .clipShape(.rect(cornerRadius: 9))
                    .padding(3)
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white, lineWidth: 2).opacity(isPicked ? 1 : 0) }
                Text(name).font(.system(size: 12, weight: isPicked ? .semibold : .regular)).opacity(isPicked ? 1 : 0.7)
            }
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// Two lines, both lit until the pointer is on them. Then they are sung in a loop, lit by the same code as the real lyrics.
struct WordStylePicture: View {
    let style: WordStyle
    let isPlaying: Bool
    @State private var startedAt = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let lines = ["Sing it to", "me again"]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isPlaying || reduceMotion)) { context in
            let t = reduceMotion ? 700 : (max(0, context.date.timeIntervalSince(startedAt)) * 1000).truncatingRemainder(dividingBy: 3600)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(0..<2) { i in Text(text(i, at: t)) }
            }
            .font(.system(size: 14, weight: .bold))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.black.opacity(0.35))
        .onChange(of: isPlaying) { startedAt = .now }
    }

    private func text(_ i: Int, at t: Double) -> AttributedString {
        let start = Double(i) * 1800, words = Self.lines[i], isCurrent = t >= start && t < start + 1800
        var out = AttributedString(words)
        guard isPlaying else { out.foregroundColor = .white; return out }
        guard isCurrent, style != .line else {
            out.foregroundColor = .white.opacity(isCurrent ? 1 : 0.32)
            return out
        }
        let pieces = words.split(separator: " ").enumerated().map { LyricWord(text: String($1), startTimeMS: start + 150 + Double($0) * 450, durationMS: 420) }
        let fill = LineFill(text: words, line: LyricLine(startTime: start, words: words, wordTimings: pieces), nextStartMS: start + 1800, wordAtATime: style == .word)
        for (offset, light) in fill.lit(at: t, count: words.count).enumerated() {
            let from = out.index(out.startIndex, offsetByCharacters: offset)
            out[from..<out.index(from, offsetByCharacters: 1)].foregroundColor = .white.opacity(0.32 + 0.68 * Double(light) / 255)
        }
        return out
    }
}
