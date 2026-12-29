import SwiftUI

/// The cover, the title and the controls. The controls leave when idle and the cover glides to the middle.
struct CoverView: View {
    @Environment(NowPlaying.self) private var now
    let size: CGSize
    let sharesRoom: Bool
    let controlsVisible: Bool
    @State private var volumeOpen = false

    var body: some View {
        let column = sharesRoom ? size.width / 2 : size.width
        let side = max(160, min(sharesRoom ? 550 : 700, column * 0.78, size.height - 330))
        let k = side / 550
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Group {
                    if let artwork = now.artwork {
                        Image(nsImage: artwork).resizable()
                    } else {
                        Rectangle().fill(.white.opacity(0.08))
                            .overlay { Image(systemName: "music.note").font(.system(size: side * 0.28)).opacity(0.35) }
                    }
                }
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: 12))
                .id(now.artwork)  // a new cover is a new view, so it crossfades
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
                if let video = now.movingCover {
                    LoopingVideo(file: video, isPlaying: now.isPlaying)
                        .frame(width: side, height: side)
                        .clipShape(.rect(cornerRadius: 12))
                        .id(video)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.6), value: now.artwork)
            .animation(.easeInOut(duration: 0.6), value: now.movingCover)
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
            .modifier(Tilt(side: side))
            .onTapGesture { now.player.open(now.song) }
            .tip("Open in Spotify", .inside)
            .accessibilityElement()
            .accessibilityLabel("Open in Spotify")
            .accessibilityAddTraits(.isButton)

            VStack(spacing: 6) {
                ScrollingTitle(text: now.song?.title ?? "")
                    .font(.system(size: max(18, 30 * k), weight: .bold))
                Text(verbatim: now.song?.artist ?? "")
                    .font(.system(size: max(14, 21 * k), weight: .medium))
                    .opacity(0.75)
            }
            .lineLimit(1)
            .frame(maxWidth: side)
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: 0.35), value: now.song)
            .padding(.top, 36 * k)

            if controlsVisible {
                VStack(spacing: 14) {
                    TimelineBar(hidesRemaining: volumeOpen).frame(width: side)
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
                    .frame(width: max(side, 330))
                }
                .onAppear { now.readSettings() }
                .padding(.top, 20)
                .transition(.opacity.combined(with: .offset(y: 12)))
            }
            Spacer()
        }
    }
}

/// Leans away from the pointer. Math from vanilla-tilt.js (MIT, Șandor Sergiu), at most 7°.
struct Tilt: ViewModifier {
    let side: CGFloat
    @State private var lean = CGPoint.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(-lean.y * 7), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            .rotation3DEffect(.degrees(lean.x * 7), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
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
