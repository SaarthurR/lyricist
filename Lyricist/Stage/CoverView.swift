import SwiftUI

/// The cover and the controls. The controls leave when idle and the cover glides to the middle.
struct CoverView: View {
    @Environment(NowPlaying.self) private var now
    let size: CGSize
    let layout: StageLayout
    let controlsVisible: Bool
    let mayHint: Bool
    @State private var volumeOpen = false

    static func bar(in size: CGSize) -> Double { min(470, size.width * 0.6) }

    static func side(in size: CGSize, _ layout: StageLayout) -> Double {
        max(160, min(layout == .both ? 550 : 700, size.width * (layout == .both ? 0.39 : 0.78), size.height - 330))
    }

    var body: some View {
        let side = Self.side(in: size, layout)
        let bar = layout.hasCover ? side : Self.bar(in: size)
        VStack(spacing: 0) {
            Spacer()
            if layout.hasCover {
                CoverCard(side: side, mayHint: mayHint)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

            if layout == .name || layout == .both { Color.clear.frame(height: SongName.height(in: size, layout)) }

            if controlsVisible {
                VStack(spacing: 14) {
                    TimelineBar(hidesRemaining: volumeOpen).frame(width: bar)
                    ZStack {
                        HStack(spacing: 8) {
                            IconButton("Previous", symbol: "backward.fill", size: 18, slide: -9) { now.player.previous() }
                            IconButton("Back 15 seconds", symbol: "gobackward", size: 20, spin: -360) { now.skip(seconds: -15) }
                            PlayButton(isPlaying: now.isPlaying) { now.togglePlayback() }
                            IconButton("Forward 15 seconds", symbol: "goforward", size: 20, spin: 360) { now.skip(seconds: 15) }
                            IconButton("Next", symbol: "forward.fill", size: 18, slide: 9) { now.player.next() }
                        }
                        HStack { ShuffleButton(); Spacer(); VolumeButton(isOpen: $volumeOpen) }.padding(.leading, -11).padding(.trailing, -9)  // the icons, not their hit areas, end with the bar
                    }
                    .frame(width: max(bar, 330))
                }
                .onAppear { now.readSettings() }
                .padding(.top, layout == .name ? 40 : layout == .lyrics ? 12 : 20)
                .transition(.opacity.combined(with: .offset(y: 12)))
            }
            if layout == .lyrics { Color.clear.frame(height: 24) } else { Spacer() }
        }
    }
}

struct SongName: View {
    @Environment(NowPlaying.self) private var now
    let size: CGSize
    let layout: StageLayout
    let controlsVisible: Bool
    static let edge = 44.0

    private static func title(in size: CGSize, _ layout: StageLayout) -> Double {
        switch layout {
        case .name: min(76, max(34, size.width * 0.055))
        case .both: max(18, 30 * CoverView.side(in: size, layout) / 550)
        case .lyrics, .cover: min(30, max(18, size.width * 0.016))
        }
    }
    private static func artist(in size: CGSize, _ layout: StageLayout) -> Double { max(14, title(in: size, layout) * (layout == .name ? 0.4 : 0.7)) }
    private static func air(in size: CGSize, _ layout: StageLayout) -> Double { layout == .both ? 36 * CoverView.side(in: size, layout) / 550 : 0 }  // between the cover and the title
    static func height(in size: CGSize, _ layout: StageLayout) -> Double { air(in: size, layout) + (title(in: size, layout) + artist(in: size, layout)) * 1.193 + 6 }

    var body: some View {
        let isCentered = layout == .name, isCorner = layout == .cover || layout == .lyrics, side = CoverView.side(in: size, layout)
        let beside = (size.width - CoverView.bar(in: size)) / 2 - Self.edge - 24, isAbove = layout == .lyrics && beside < 160  // a narrow window: over the controls, not beside them
        let room = switch layout {
        case .name: size.width * 0.8
        case .both: side
        case .lyrics where !isAbove: beside
        case .lyrics, .cover: size.width / 2 - Self.edge
        }
        let controls = !controlsVisible ? 0 : layout == .name ? 129.0 : 109  // what CoverView puts under the title
        let middle = CGSize(width: layout == .both ? -size.width / 4 : 0, height: ((layout == .both ? side + Self.air(in: size, layout) : 0) - controls) / 2)
        ZStack(alignment: isCentered ? .center : .leading) {
            VStack(alignment: isCentered ? .center : .leading, spacing: isCorner ? 3 : 6) {
                ScrollingTitle(text: now.song?.title ?? "", size: Self.title(in: size, layout)).geometryGroup()  // or its soft edges stay behind on the way to the middle and cut the letters off
                GrowingText(text: now.song?.artist ?? "", size: Self.artist(in: size, layout), weight: .medium)
                    .opacity(0.75)
            }
            .lineLimit(1)
            .id(now.song?.id)
            .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.35), value: now.song)
        .frame(maxWidth: room, alignment: isCentered ? .center : .leading)
        .opacity(layout != .lyrics || controlsVisible ? 1 : 0)
        .offset(isCorner ? .zero : middle)
        .padding(isCorner ? Self.edge : 0).padding(.bottom, !isCorner ? 0 : isAbove ? 84 : -12)
        .frame(width: size.width, height: size.height, alignment: isCorner ? .bottomLeading : .center)
        .allowsHitTesting(false)
    }
}

/// Leans away from the pointer. Math from vanilla-tilt.js (MIT, Șandor Sergiu), at most 7°, less where there is something to click.
struct Tilt: ViewModifier {
    let side: CGFloat
    var isList = false, isStill = false  // the list leans by itself, from inside: Slant
    @State private var lean = CGPoint.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .environment(\.listLean, isList && !isStill ? lean * 1.5 : .zero)
            .modifier(Slant(lean: isList || isStill ? .zero : lean * 7))
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isStill)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isList)
            .onContinuousHover { phase in
                guard !reduceMotion else { return }
                switch phase {
                case .active(let p):
                    withAnimation(.interactiveSpring(response: 0.35, dampingFraction: 0.8)) {
                        lean = CGPoint(x: max(-1, min(1, p.x / side * 2 - 1)), y: max(-1, min(1, p.y / side * 2 - 1)))
                    }
                case .ended:
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { lean = .zero }
                }
            }
    }
}

private func * (p: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: p.x * k, y: p.y * k) }

extension EnvironmentValues { @Entry var listLean = CGPoint.zero }

struct Slant: ViewModifier, Animatable {  // never around a ScrollView: macOS then looks for it in the window's corner, and clicks, hover and the wheel miss it
    var lean: CGPoint
    var side: CGFloat?  // set inside a ScrollView: what scrolls turns around the middle of the card, not its own
    nonisolated var animatableData: CGPoint.AnimatableData {
        get { lean.animatableData }
        set { lean.animatableData = newValue }
    }

    func body(content: Content) -> some View {
        let lean = max(abs(lean.x), abs(lean.y)) < 0.1 ? .zero : lean  // a spring's last bit can't be seen
        content.visualEffect { [side] view, geo in
            let f = geo.frame(in: .scrollView), middle = side.map { UnitPoint(x: ($0 / 2 - f.minX) / f.width, y: ($0 / 2 - f.minY) / f.height) } ?? .center
            let perspective = 0.5 * (side.map { max(f.width, f.height) / $0 } ?? 1)
            return view.rotation3DEffect(.degrees(-lean.y), axis: (x: 1, y: 0, z: 0), anchor: middle, perspective: perspective)
                .rotation3DEffect(.degrees(lean.x), axis: (x: 0, y: 1, z: 0), anchor: middle, perspective: perspective)
        }
    }
}
