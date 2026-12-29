import SwiftUI

/// The cover, the title and the controls. The controls leave when idle and the cover glides to the middle.
struct CoverView: View {
    @Environment(NowPlaying.self) private var now
    let size: CGSize
    let layout: StageLayout
    let controlsVisible: Bool
    let mayHint: Bool
    @State private var volumeOpen = false

    var body: some View {
        let column = layout == .both ? size.width / 2 : size.width
        let side = max(160, min(layout == .both ? 550 : 700, column * 0.78, size.height - 330))
        let bar = layout.hasCover ? side : min(470, size.width * 0.6)
        let k = side / 550
        VStack(spacing: 0) {
            Spacer()
            if layout.hasCover {
                CoverCard(side: side, mayHint: mayHint)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

            if layout != .lyrics || controlsVisible {
                ZStack {
                    VStack(spacing: 6) {
                        ScrollingTitle(text: now.song?.title ?? "")
                            .modifier(GrowingFont(size: titleSize(k), weight: .bold))
                        Text(verbatim: now.song?.artist ?? "")
                            .modifier(GrowingFont(size: max(14, titleSize(k) * (layout == .name ? 0.4 : 0.7)), weight: .medium))
                            .opacity(0.75)
                    }
                    .lineLimit(1)
                    .id(now.song?.id)
                    .transition(.opacity)
                }
                .frame(maxWidth: layout == .name ? size.width * 0.8 : bar)
                .contentTransition(.identity)
                .animation(.easeInOut(duration: 0.35), value: now.song)
                .padding(.top, layout.hasCover ? 36 * k : 0)
                .transition(.opacity.combined(with: .offset(y: 12)))
            }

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

    private func titleSize(_ k: Double) -> Double {
        switch layout {
        case .both, .cover: max(18, 30 * k)
        case .lyrics: 18
        case .name: min(76, max(34, size.width * 0.055))
        }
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

private struct GrowingFont: ViewModifier, Animatable {  // SwiftUI alone fades between two sizes
    var size: Double
    let weight: Font.Weight
    nonisolated var animatableData: Double {
        get { size }
        set { size = newValue }
    }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight)) }
}
