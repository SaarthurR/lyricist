import SwiftUI

struct PanelSize: Equatable {
    static let base: CGFloat = 332
    var scale: CGFloat = 1, air: CGFloat = 0

    init() {}
    init(window: CGSize) {
        let spare = max(0, window.height - 923)  // a 13 inch Mac in full screen: up to there nothing grows
        scale = 1 + max(0, min(spare / 1000, (window.width - 1470) / 2800, 0.35))
        air = max(0, min(spare, window.height - 32 - 768 * scale)) / 21  // 768: the panel with every slider out; 21: its gaps, those between sections count twice
    }

    var width: CGFloat { Self.base * scale }
    var controls: ControlSize { scale > 1.1 ? .regular : .small }
    func callAsFunction(_ points: CGFloat) -> CGFloat { points * scale }
    func gap(_ points: CGFloat, parts: CGFloat = 1) -> CGFloat { points * scale + air * parts }
}

extension EnvironmentValues { @Entry var panelSize = PanelSize() }

/// Sits beside the song, so every change shows on the real thing at once.
struct SettingsPanel: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.panelSize) private var size
    let albumColors: [Color]
    let close: () -> Void
    private let look = Look()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var undoShown = Look.offersUndo ? 1.0 : 0
    @State private var playing: WordStyle?  // the tile under the pointer
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: size(10)), count: 3) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: size.gap(12, parts: 2)) {
                    HStack {
                        Text("Settings").font(.system(size: size(20), weight: .bold))
                        Spacer(minLength: 0)
                        Button {
                            Look.offersUndo ? Look.undoReset() : Look.reset()
                        } label: {
                            MorphingButtonText(long: "Reset to defaults", short: "Undo", progress: undoShown)
                            .font(.system(size: size(12), weight: .medium)).padding(.horizontal, size(12)).frame(height: size(28))
                            .quietFill(.capsule).clipShape(.capsule)
                        }
                        .buttonStyle(Press())
                        Button(action: close) {
                            Image(systemName: "xmark").font(.system(size: size(12), weight: .bold)).frame(width: size(28), height: size(28))
                                .quietFill(.circle)
                        }
                        .buttonStyle(Press()).keyboardShortcut(.cancelAction).accessibilityLabel("Close settings").tip("Close")
                    }
                    .onChange(of: Look.offersUndo) { _, offers in
                        afterMenu { withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.55)) { undoShown = offers ? 1 : 0 } }  // a turn later: in the same one as the settings it jumped
                    }
                    background
                    glow
                    lyrics
                        .allowsHitTesting(!now.lacksLyrics).disabled(now.lacksLyrics).opacity(now.lacksLyrics ? 0.35 : 1)
                        .overlay { if now.lacksLyrics { Color.clear.contentShape(.rect).tip("No lyrics for this song", .beside) } }
                        .animation(.easeInOut(duration: 0.3), value: now.lacksLyrics)
                    header("Live covers", isOn: look.$coverMoves, tip: "Some albums have a cover that moves")
                }
                .padding(.horizontal, size(20)).padding(.top, size(14)).padding(.bottom, size(12))
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .modifier(SteadyScroll())
            footer
        }
        .tint(.white)
        .clipShape(.rect(cornerRadius: 22))
        .glass(in: .rect(cornerRadius: 22), shade: 0.34)
        .shadow(color: .black.opacity(0.25), radius: 30, y: 12)
    }

    private var lyrics: some View {
        section("Lyrics", isOn: look.$showLyrics) {
            LazyVGrid(columns: columns, spacing: size(10)) {
                ForEach(WordStyle.allCases, id: \.self) { style in
                    Tile(name: style.name, isPicked: look.wordStyle == style) { look.wordStyle = style } picture: {
                        WordStylePicture(style: style, isPlaying: playing == style)
                    }
                    .opacity(playing == nil || playing == style ? 1 : 0.4)
                    .onHover { inside in if inside { playing = style } else if playing == style { playing = nil } }
                }
            }
            .animation(.easeOut(duration: 0.2), value: playing)
            .modifier(PickRing(pick: look.wordStyle))
            choice("Size", look.$lyricSize, [("Small", 0.8), ("Medium", 1), ("Large", 1.25)], tip: "How big the words are")
        }
    }

    private var background: some View {
        section("Background") {
            choice("Motion", look.$drift, [("Still", 0), ("Slow", 40), ("Medium", 20), ("Fast", 8)], tip: "How fast the colors drift")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: size.gap(6)) {
                swatch("Album colors", BackgroundColor.album, albumColors)
                ForEach(BackgroundColor.presets, id: \.rgb) { swatch($0.name, $0.rgb, BackgroundColor.shades(of: $0.rgb)) }
                customSwatch
            }
        }
    }

    private var glow: some View {
        section("Edge glow", isOn: look.$glowOn) {
            group("Reaction") {
                HStack(spacing: size(6)) {
                    ForEach(GlowMove.allCases, id: \.self) { move in
                        Tile(name: move.name, isPicked: look.glowMove == move, isNamedInside: true) { look.glowMove = move } picture: { glowPicture(look.glowStyle, move) }
                            .tip(move.tip)
                    }
                }
                .modifier(PickRing(pick: look.glowMove))
            }
            group("Shape") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: size(6)), count: 3), spacing: size.gap(6)) {
                    ForEach(GlowStyle.edges, id: \.self) { style in
                        Tile(name: style.name, isPicked: look.glowStyle == style, isNamedInside: true) { look.glowStyle = style } picture: { glowPicture(style, look.glowMove) }
                    }
                }
                .modifier(PickRing(pick: look.glowStyle))
            }
            slider("Brightness", look.$glowAmount, 0.05...1, tip: "How strong it shines")
            slider("Depth", look.$glowReach, 0.1...1, tip: "How far it reaches in")
            slider("Speed", look.glowAmbient ? look.$glowDrift : look.$glowSpeed, 0...2.4, tip: "How fast the shape itself moves, with or without a beat")
            VStack(spacing: 0) {
                slider("Sensitivity", look.$glowReaction, 0...1, tip: "How much it reacts to the music")
                slider("Snap back", look.$glowSnap, 0...1, tip: "How fast it settles after a beat").padding(.top, size.gap(9))
                    .modifier(Fold(isFolded: look.glowFollows != .beat))
            }
            .modifier(Fold(isFolded: look.glowAmbient))
        }
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.9), value: look.glowMove)
    }

    private func glowPicture(_ style: GlowStyle, _ move: GlowMove) -> some View {
        MusicGlowView(isSeen: look.glowOn, style: style, ambientSpeed: move == .ambient ? (reduceMotion ? 0 : look.glowDrift) : nil, follows: move, amount: 0.75, reach: 0.7, reaction: 1, speed: reduceMotion ? 0 : look.glowSpeed, isPreview: true, previewColors: glowColors)
            .background(LinearGradient(colors: Array(pictureColors.prefix(3)), startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.55))
            .background(.black)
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

    private func header(_ name: String, isOn: Binding<Bool>?, tip: String? = nil) -> some View {
        HStack {
            let title = Text(name).font(.system(size: size(14), weight: .semibold))
            if let tip { title.contentShape(.rect).tip(tip, .beside) } else { title }
            Spacer()
            if let isOn {
                Toggle(name, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(size.controls).tint(.green)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: size(8)) {
            OutsideButton(name: "Coffee", symbol: "cup.and.saucer", tip: "Buy me a coffee", place: .coffee)
            OutsideButton(name: "Star", symbol: "star", tip: "Star on GitHub", place: .star)
            OutsideButton(name: "Issue", symbol: "exclamationmark.bubble", tip: "Report an issue", place: .issue)
        }
        .padding(.horizontal, size(16)).padding(.bottom, size(16))
    }

    private func section(_ name: String, isOn: Binding<Bool>? = nil, @ViewBuilder content: () -> some View) -> some View {
        let isOff = isOn?.wrappedValue == false
        return VStack(alignment: .leading, spacing: 0) {
            header(name, isOn: isOn)
            VStack(alignment: .leading, spacing: size.gap(9)) { content() }
                .padding(.top, size.gap(10))
                .modifier(Fold(isFolded: isOff))
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.45), value: isOff)
    }

    private func group(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: size(4)) {
            Text(name).font(.system(size: size(13))).opacity(0.75)
            content()
        }
    }

    private func choice(_ name: String, _ value: Binding<Double>, _ options: [(String, Double)], tip: String) -> some View {
        HStack {
            label(name, tip)
            Segments(name: name, pick: value, options: options)
        }
    }

    private func slider(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, tip: String) -> some View {
        HStack {
            label(name, tip)
            GlidingSlider(shown: value.wrappedValue, value: value, range: range).controlSize(size.controls).accessibilityLabel(name)
                .animation(reduceMotion ? nil : .smooth(duration: 0.7), value: look.resets)
        }
    }

    private func label(_ name: String, _ tip: String) -> some View {
        Text(name).font(.system(size: size(13))).opacity(0.75).contentShape(.rect).tip(tip, .beside).frame(width: size(76), alignment: .leading)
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
                Image(systemName: "plus").font(.system(size: size(13), weight: .semibold))
            }
        }
    }

    private func dot(_ name: String, isPicked: Bool, pick: @escaping () -> Void, @ViewBuilder fill: () -> some View) -> some View {
        Button(action: pick) {
            fill().frame(width: size(32), height: size(32)).clipShape(.circle)
                .overlay { Circle().strokeBorder(.white.opacity(0.16)) }
                .padding(size(4))
                .overlay { Circle().strokeBorder(.white, lineWidth: 2).opacity(isPicked ? 1 : 0) }
                .contentShape(.circle)
        }
        .buttonStyle(Press(lift: 1.14))
        .tip(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

private struct GlidingSlider: View, Animatable {  // the system's slider jumps to a new value
    var shown: Double
    @Binding var value: Double
    let range: ClosedRange<Double>
    nonisolated var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }
    var body: some View { Slider(value: Binding { shown } set: { value = $0 }, in: range) }
}

private struct OutsideButton: View {
    let name, symbol, tip: String, place: Outside
    @Environment(\.panelSize) private var size
    @State private var isOver = false

    var body: some View {
        Button(action: place.open) {
            HStack(spacing: size(6)) {
                Image(systemName: isOver ? symbol + ".fill" : symbol).contentTransition(.symbolEffect(.replace)).font(.system(size: size(12), weight: .semibold)).frame(width: size(18))
                Text(name).font(.system(size: size(12), weight: .medium))
            }
            .opacity(isOver ? 1 : 0.8)
            .frame(maxWidth: .infinity).frame(height: size(32))
            .quietFill(.capsule)
        }
        .buttonStyle(Press(lift: 1.03))
        .onHover { over in withAnimation(.easeOut(duration: 0.25)) { isOver = over } }
        .tip(tip)
        .accessibilityLabel(tip)
        .accessibilityAddTraits(.isLink)
    }
}

/// Takes a part away without removing it.
struct Fold: ViewModifier {
    let isFolded: Bool
    func body(content: Content) -> some View {
        Folding(open: isFolded ? 0 : 1) { content }
            .clipped()
            .opacity(isFolded ? 0 : 1)
            .disabled(isFolded).accessibilityHidden(isFolded)
    }

    private struct Folding: Layout {  // a real height on every frame, so what is below moves along; a frame's nil and 0 have nothing in between, and it jumped
        var open: Double
        var animatableData: Double {
            get { open }
            set { open = newValue }
        }
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let full = subviews[0].sizeThatFits(.init(width: proposal.width, height: nil))
            return CGSize(width: full.width, height: full.height * max(0, open))
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: .init(width: bounds.width, height: nil))
        }
    }
}

/// One pill of glass that slides to the pick. The system's segmented control jumps.
struct Segments<Value: Hashable>: View {
    let name: String
    @Binding var pick: Value
    let options: [(String, Value)]
    @Environment(\.panelSize) private var size
    @State private var hovered: Value?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.1) { title, value in
                Button { pick = value } label: {
                    Text(title).font(.system(size: size(12), weight: pick == value ? .semibold : .regular)).lineLimit(1).fixedSize()
                        .frame(maxWidth: .infinity).frame(height: size(20)).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .opacity(pick == value || hovered == value ? 1 : 0.7)
                .onHover { inside in if inside { hovered = value } else if hovered == value { hovered = nil } }
                .accessibilityAddTraits(pick == value ? .isSelected : [])
            }
        }
        .animation(.easeOut(duration: 0.15), value: hovered)
        .background {
            GeometryReader { geo in
                if let i = options.firstIndex(where: { $0.1 == pick }) {
                    let width = geo.size.width / Double(options.count)
                    RoundedRectangle(cornerRadius: size(6))
                        .fill(LinearGradient(colors: [.white.opacity(0.3), .white.opacity(0.18)], startPoint: .top, endPoint: .bottom))
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 0.5)
                        .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                        .frame(width: width).offset(x: width * Double(i))
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: pick)
        }
        .padding(2)
        .background(.white.opacity(0.1), in: .rect(cornerRadius: size(8)))
        .accessibilityElement(children: .contain).accessibilityLabel(name)
    }
}

struct PickRing<Pick: Equatable>: ViewModifier {
    let pick: Pick
    @Environment(\.panelSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(PickRingKey.self) { picked in
            GeometryReader { geo in
                if let picked {
                    let tile = geo[picked]
                    RoundedRectangle(cornerRadius: size(12)).strokeBorder(.white, lineWidth: 2)
                        .frame(width: tile.width, height: tile.height).offset(x: tile.minX, y: tile.minY)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: pick)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

struct PickRingKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// A picture of what the choice looks like, with its name under it, or in its dark middle.
struct Tile<Picture: View>: View {
    let name: String
    let isPicked: Bool
    var isNamedInside = false
    let pick: () -> Void
    @ViewBuilder let picture: Picture
    @Environment(\.panelSize) private var size
    @State private var isHovering = false

    var body: some View {
        Button(action: pick) {
            VStack(spacing: size(7)) {
                picture
                    .frame(maxWidth: .infinity).frame(height: size(isNamedInside ? 32 : 46))
                    .overlay { if isNamedInside { label.shadow(color: .black.opacity(0.8), radius: 2.5) } }
                    .clipShape(.rect(cornerRadius: size(9)))
                    .padding(size(3))
                    .overlay { RoundedRectangle(cornerRadius: size(12)).strokeBorder(.white, lineWidth: 2).opacity(isHovering && !isPicked ? 0.35 : 0) }
                    .anchorPreference(key: PickRingKey.self, value: .bounds) { isPicked ? $0 : nil }
                if !isNamedInside { label.opacity(isPicked || isHovering ? 1 : 0.7) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private var label: some View { Text(name).font(.system(size: size(12), weight: isPicked ? .semibold : .regular)) }
}

/// Two lines, both lit until the pointer is on them. Then they are sung in a loop, lit by the same code as the real lyrics.
struct WordStylePicture: View {
    let style: WordStyle
    let isPlaying: Bool
    @Environment(\.panelSize) private var size
    @State private var startedAt = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let lines = ["Sing it to", "me again"]

    var body: some View {
        TimelineView(.animation(paused: !isPlaying || reduceMotion)) { context in
            let t = reduceMotion ? 700 : (max(0, context.date.timeIntervalSince(startedAt)) * 1000).truncatingRemainder(dividingBy: 3600)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(0..<2) { i in Text(text(i, at: t)) }
            }
            .font(.system(size: size(14), weight: .bold))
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
