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

    var body: some View {
        let column = layout == .both ? size.width / 2 : size.width
        let side = max(160, min(layout == .both ? 550 : 700, column * 0.78, size.height - 330))
        let bar = layout.hasCover ? side : Self.bar(in: size)
        VStack(spacing: 0) {
            Spacer()
            if layout.hasCover {
                CoverCard(side: side, mayHint: mayHint)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

            if layout == .name { Color.clear.frame(height: SongName.height(in: size)) }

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

    private static func big(in size: CGSize) -> Double { min(76, max(34, size.width * 0.055)) }
    static func height(in size: CGSize) -> Double { big(in: size) * 1.68 + 6 }

    var body: some View {
        let isBig = layout == .name, title = isBig ? Self.big(in: size) : min(30, max(18, size.width * 0.016))
        let beside = (size.width - CoverView.bar(in: size)) / 2 - Self.edge - 24, isAbove = layout == .lyrics && beside < 160  // a narrow window: over the controls, not beside them
        let room = isBig ? size.width * 0.8 : layout == .lyrics && !isAbove ? beside : size.width / 2 - Self.edge
        ZStack(alignment: isBig ? .center : .leading) {
            VStack(alignment: isBig ? .center : .leading, spacing: isBig ? 6 : 3) {
                ScrollingTitle(text: now.song?.title ?? "", size: title).geometryGroup()  // or its soft edges stay behind on the way to the middle and cut the letters off
                GrowingText(text: now.song?.artist ?? "", size: max(14, title * (isBig ? 0.4 : 0.7)), weight: .medium)
                    .opacity(0.75)
            }
            .lineLimit(1)
            .id(now.song?.id)
            .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.35), value: now.song)
        .frame(maxWidth: room, alignment: isBig ? .center : .leading)
        .opacity(layout != .lyrics || controlsVisible ? 1 : 0)
        .offset(y: isBig && controlsVisible ? -64 : 0)  // half of the controls under it
        .padding(isBig ? 0 : Self.edge).padding(.bottom, isBig ? 0 : isAbove ? 84 : -12)
        .frame(width: size.width, height: size.height, alignment: isBig ? .center : .bottomLeading)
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
