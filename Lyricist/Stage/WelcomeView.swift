import SwiftUI

/// First run. It opens on the name; Next scrolls a long way down, past lyrics, to the steps.
/// The last button scrolls on the same way, and the song lands (StageView).
/// The steps are sung like lyrics too: the next thing to do is the lit line.
struct WelcomeView: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: CGSize
    let colors: [Color]
    let onScroll: (Animation) -> Void
    let isLeaving: Bool  // the song is on its way up
    let onDone: () -> Void
    private let look = Look()

    @State private var hasLeft = false
    @State private var hasLanded = false
    @State private var hasArrived = false
    @State private var neededSpotify = false
    @State private var isPressed = false

    private enum Step: String { case spotify = "Open Spotify", connect = "Connect it", edges = "Light up the edges", play = "Press play" }
    private var step: Step {
        switch now.link {
        case .notInstalled, .notRunning: .spotify
        case .checking, .unasked, .denied: .connect
        case .ready: look.glowAsked ? .play : .edges
        }
    }
    /// Spotify is nearly always open already, and then it isn't a step.
    private var steps: [Step] { (step == .spotify || neededSpotify ? [.spotify] : []) + [.connect, .edges, .play] }

    /// The pressed button fades first. Starts slow, speeds up, then a long glide to a stop.
    static let scroll = Animation.timingCurve(0.74, 0, 0.12, 1, duration: 3.8).delay(0.7)
    private static let buttonFade = Animation.easeInOut(duration: 1.1)
    private static let lyricsFade = Animation.easeInOut(duration: 1)
    private static let passed = Demo.words + Demo.words

    private static func scale(in size: CGSize) -> CGFloat { min(1, max(0.55, size.width / 1470)) }
    /// How far one scroll goes: all the lyrics and a screen.
    static func travel(in size: CGSize) -> CGFloat { CGFloat(passed.count) * 124 * scale(in: size) + size.height }

    var body: some View {
        let scale = Self.scale(in: size)
        let row = 124 * scale
        let travel = reduceMotion ? 0 : Self.travel(in: size)
        ZStack {
            stepList(scale: scale, row: row, away: isLeaving ? -travel : hasLeft ? 0 : travel)
                .opacity(reduceMotion && (!hasLeft || isLeaving) ? 0 : 1)
            name.offset(y: hasLeft ? -travel : 0).opacity(reduceMotion && hasLeft ? 0 : 1).accessibilityHidden(hasLeft)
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
            ZStack {
                if !hasLeft { action("Next", next).transition(.opacity.animation(reduceMotion ? .easeOut(duration: 0.4) : Self.buttonFade)) }  // only the button fades, the name scrolls away
            }
            .frame(height: 44)
            .opacity(hasArrived ? 1 : 0)
            .animation(.easeOut(duration: 0.6).delay(0.8), value: hasArrived)
        }
        .font(.system(size: 15, weight: .semibold))
        .onAppear { hasArrived = true }
    }

    private func next() {
        guard !hasLeft else { return }
        onScroll(Self.scroll)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.4) : Self.scroll) { hasLeft = true }
        withAnimation(.easeOut(duration: 0.7).delay(reduceMotion ? 0 : 3.6)) { hasLanded = true }
    }

    private func stepList(scale: CGFloat, row: CGFloat, away: CGFloat) -> some View {
        let lit = steps.firstIndex(of: step) ?? 0
        return ZStack(alignment: .leading) {
            if !reduceMotion, !hasLanded { passing(scale: scale, row: row, from: -40 - CGFloat(Self.passed.count + lit) * row).transition(.opacity) }
            if !reduceMotion, hasLeft {  // there before the scroll starts, or it would not move with it
                passing(scale: scale, row: row, from: 36 + CGFloat(steps.count - lit) * row)
                    .animation(Self.lyricsFade) { $0.opacity(isLeaving ? 1 : 0) }
            }
            ForEach(Array(steps.enumerated()), id: \.element) { i, item in
                Text(item == .play && now.song != nil ? "Enjoy the music" : item.rawValue)
                    .font(.system(size: 64 * scale, weight: .bold))
                    .opacity(i == lit ? 1 : 0.3)
                    .blur(radius: CGFloat(abs(i - lit)) * 1.5)
                    // Lines after the lit one make room for its button.
                    .offset(y: CGFloat(i - lit) * row + (i > lit ? 76 : 0) - 40)
                    .accessibilityHidden(i != lit || !hasLeft)
            }
            buttons.offset(y: 44 * scale + 12).animation(Self.buttonFade) { $0.opacity(isLeaving ? 0 : 1) }.disabled(!hasLeft || isLeaving).accessibilityHidden(!hasLeft)
        }
        .animation(.spring(response: 0.7, dampingFraction: 0.86), value: step)  // below the scroll's offset: a step that changed on the way down threw everything to its end
        .offset(y: away)
        .frame(width: size.width * 0.56, height: size.height, alignment: .leading)
        .frame(width: size.width)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.05), .init(color: .black, location: 0.35),
                                     .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }

    /// The lyrics that fly by on the way down.
    private func passing(scale: CGFloat, row: CGFloat, from top: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            ForEach(Self.passed.indices, id: \.self) { i in
                Text(Self.passed[i]).font(.system(size: 64 * scale, weight: .bold)).lineLimit(1).fixedSize()
                    .offset(y: top + CGFloat(i) * row)
            }
        }
        .frame(width: 0, alignment: .leading)
        .blur(radius: 2)
        .opacity(0.3)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 18) {
            switch now.link {
            case .checking:
                EmptyView()
            case .notInstalled:
                action("Get Spotify") { NSWorkspace.shared.open(URL(string: "https://www.spotify.com/download/mac/")!) }
            case .notRunning:
                action("Open Spotify") { now.openSpotify() }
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
                Button { look.glowAsked = true } label: {
                    Text("Not now").padding(.horizontal, 20).frame(height: 44).quietFill(.capsule)
                }
                .buttonStyle(Press())
            case .ready:
                action(now.song == nil && !isPressed ? "Play" : "Start listening") {
                    isPressed = true
                    if now.song == nil { now.togglePlayback() }
                    onDone()
                }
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
        .buttonStyle(Press(lift: 1.04))
        .keyboardShortcut(.defaultAction)
    }
}

struct NothingPlaying: View {  // after the first run: one line, one button, and the song comes back by itself
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: CGSize

    private var page: (title: String, button: String?, action: () -> Void) {
        if now.isOpening { return ("Opening Spotify", nil, {}) }
        switch now.link {
        case .notInstalled: return ("Spotify isn’t installed", "Get Spotify", { NSWorkspace.shared.open(URL(string: "https://www.spotify.com/download/mac/")!) })
        case .checking, .notRunning: return ("Spotify is closed", "Open Spotify", now.openSpotify)
        case .unasked: return ("Connect to Spotify", "Allow access", now.connect)
        case .denied: return ("Connect to Spotify", "Turn on in System Settings", { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!) })
        case .ready where now.isStarting: return ("Starting the music", nil, {})
        case .ready where now.needsPick: return ("Pick a song in Spotify", "Open Spotify", now.pickInSpotify)
        case .ready: return ("Nothing is playing", "Play", now.togglePlayback)
        }
    }

    var body: some View {
        let page = page
        VStack(spacing: 28) {
            Text(page.title).font(.system(size: min(48, max(30, size.width * 0.034)), weight: .bold))
                .phaseAnimator(page.button == nil && !reduceMotion ? [1, 0.45] : [1]) { text, light in text.opacity(light) } animation: { _ in .easeInOut(duration: 1.1) }
            Button(action: page.action) {
                Text(page.button ?? "Open Spotify").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                    .padding(.horizontal, 20).frame(height: 44).background(.white, in: .capsule)
            }
            .buttonStyle(Press(lift: 1.04))
            .keyboardShortcut(.defaultAction)
            .opacity(page.button == nil ? 0 : 1).disabled(page.button == nil).accessibilityHidden(page.button == nil)
        }
        .id(page.title)
        .transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        .animation(.easeInOut(duration: 0.5), value: page.title)
    }
}
