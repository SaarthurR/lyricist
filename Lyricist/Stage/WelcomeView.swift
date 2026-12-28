import SwiftUI

/// First run, and any time there is nothing to show. It opens on the name; Next scrolls a long way down, past lyrics, to the steps.
/// The steps are sung like lyrics too: the next thing to do is the lit line.
struct WelcomeView: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: CGSize
    let colors: [Color]
    let onScroll: (Animation) -> Void
    let onDone: (() -> Void)?  // first run only
    private let look = Look()

    @State private var hasLeft = Look().glowAsked  // the name is for the first run only
    @State private var hasLanded = Look().glowAsked
    @State private var hasArrived = false
    @State private var neededSpotify = false

    private enum Step: String { case spotify = "Open Spotify", connect = "Connect it", edges = "Light up the edges", play = "Press play" }
    private var step: Step {
        switch now.link {
        case .notInstalled, .notRunning: .spotify
        case .unasked, .denied: .connect
        case .ready: look.glowAsked ? .play : .edges
        }
    }
    /// Spotify is nearly always open already, and then it isn't a step.
    private var steps: [Step] { (step == .spotify || neededSpotify ? [.spotify] : []) + [.connect, .edges, .play] }

    /// Starts slow, speeds up, then a long glide to a stop.
    private static let scroll = Animation.timingCurve(0.74, 0, 0.12, 1, duration: 3.8)
    private static let passed = Demo.words + Demo.words

    var body: some View {
        let scale = min(1, max(0.55, size.width / 1470))
        let row = 124 * scale
        let travel = reduceMotion ? 0 : CGFloat(Self.passed.count) * row + size.height
        ZStack {
            stepList(scale: scale, row: row, away: hasLeft ? 0 : travel)
                .opacity(reduceMotion && !hasLeft ? 0 : 1)
            name
                .offset(y: hasLeft ? -travel : 0)
                .opacity(reduceMotion && hasLeft ? 0 : 1)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .onChange(of: step, initial: true) { if step == .spotify { neededSpotify = true } }
    }

    private var name: some View {
        VStack(spacing: size.height * 0.09) {
            Wordmark(width: min(size.width * 0.72, size.height * 1.5))
                .scaleEffect(hasArrived || reduceMotion ? 1 : 0.96)
                .blur(radius: hasArrived || reduceMotion ? 0 : 14)
                .opacity(hasArrived ? 1 : 0)
                .animation(.easeOut(duration: 1.1), value: hasArrived)
            action("Next", next)
                .disabled(hasLeft)
                .opacity(hasArrived ? 1 : 0)
                .animation(.easeOut(duration: 0.6).delay(0.8), value: hasArrived)
        }
        .font(.system(size: 15, weight: .semibold))
        .onAppear { hasArrived = true }
    }

    private func next() {
        onScroll(Self.scroll)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.4) : Self.scroll) { hasLeft = true }
        withAnimation(.easeOut(duration: 0.7).delay(reduceMotion ? 0 : 2.9)) { hasLanded = true }
    }

    private func stepList(scale: CGFloat, row: CGFloat, away: CGFloat) -> some View {
        let lit = steps.firstIndex(of: step) ?? 0
        return ZStack(alignment: .leading) {
            if !reduceMotion, !hasLanded { passing(scale: scale, row: row, above: lit).opacity(0.3).transition(.opacity) }
            ForEach(Array(steps.enumerated()), id: \.element) { i, item in
                Text(item == .play && now.song != nil ? "Enjoy the music" : item.rawValue)
                    .font(.system(size: 64 * scale, weight: .bold))
                    .opacity(i == lit ? 1 : 0.3)
                    .blur(radius: CGFloat(abs(i - lit)) * 1.5)
                    // Lines after the lit one make room for its button.
                    .offset(y: CGFloat(i - lit) * row + (i > lit ? 76 : 0) - 40)
                    .accessibilityHidden(i != lit || !hasLeft)
            }
            buttons.offset(y: 44 * scale + 12).disabled(!hasLeft).accessibilityHidden(!hasLeft)
        }
        .offset(y: away)
        .frame(width: size.width * 0.56, height: size.height, alignment: .leading)
        .frame(width: size.width)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.05), .init(color: .black, location: 0.35),
                                     .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        .animation(.spring(response: 0.7, dampingFraction: 0.86), value: step)
    }

    /// The lyrics that fly by on the way down. They end right above the first step.
    private func passing(scale: CGFloat, row: CGFloat, above: Int) -> some View {
        ZStack(alignment: .leading) {
            ForEach(Self.passed.indices, id: \.self) { i in
                Text(Self.passed[i]).font(.system(size: 64 * scale, weight: .bold)).lineLimit(1).fixedSize()
                    .offset(y: CGFloat(i - Self.passed.count - above) * row - 40)
            }
        }
        .frame(width: 0, alignment: .leading)
        .blur(radius: 2)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 18) {
            switch now.link {
            case .notInstalled:
                action("Get Spotify") { NSWorkspace.shared.open(URL(string: "https://www.spotify.com/download/mac/")!) }
            case .notRunning:
                action("Open Spotify") { SpotifyPlayer.launch() }
            case .unasked:
                action("Allow access") { now.connect() }
            case .denied:
                action("Turn on in System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                }
            case .ready where !look.glowAsked:
                action("Let the glow hear the music") {
                    if !now.isPlaying, Demo.coverPath == nil { AudioCapture.askPermission() }  // playing: the glow asks as it starts
                    look.glowOn = true; look.glowAsked = true
                }
                Button("Not now") { look.glowAsked = true }.buttonStyle(.plain).opacity(0.7)
            case .ready where now.song != nil:
                if let onDone { action("Start listening", onDone) }
            case .ready:
                action("Play") { now.togglePlayback(); onDone?() }
            }
        }
        .font(.system(size: 15, weight: .semibold))
        .id(step)
        .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.12))))
    }

    private func action(_ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(name).foregroundStyle(.black).padding(.horizontal, 20).frame(height: 44).background(.white, in: .capsule)
        }
        .buttonStyle(Press())
        .keyboardShortcut(.defaultAction)
    }
}
