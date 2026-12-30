import SwiftUI

struct CoverCard: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let side: CGFloat
    let mayHint: Bool
    var isLesson = false  // among the new features: shows how until it is turned
    private let look = Look()

    @State private var angle = 0.0
    @State private var hasTurned = false
    @State private var grabbed: Double?  // where the card rested when the swipe began
    @State private var swipe = SwipeReader()
    @State private var hint = SwipeHint.Stage.off
    @State private var hinting: Task<Void, Never>?

    private static let settle = Animation.spring(response: 0.7, dampingFraction: 0.8), calm = Animation.spring(response: 0.95, dampingFraction: 0.9)

    var body: some View {
        TurningCard(angle: angle, fades: reduceMotion, front: front, back: SongList(side: side) { keepOpen() })
            .frame(width: side, height: side)
            .modifier(Tilt(side: side, isList: now.showsSongs, isStill: hint != .off))
            .overlay { SwipeHint(stage: hint, side: side, hasWords: !isLesson) }
            .contentShape(.rect)
            .highPriorityGesture(drag)
            .onContinuousHover { phase in
                guard case .active = phase else { return swipe.isListening = false }
                swipe.isListening = true
                now.loadAlbum()
            }
            .onAppear {
                swipe.onMove = { follow($0 * 1.4) }
                swipe.onEnd = { release($0 * 1.4, speed: $1 * 1.4) }
                angle = now.showsSongs ? 180 : 0
                if isLesson || look.turnHints < SwipeHint.shows { now.loadAlbum() }
            }
            .onDisappear { swipe.isListening = false; stopHint() }
            .onChange(of: side) { swipe.onMove = { follow($0 * 1.4) }; swipe.onEnd = { release($0 * 1.4, speed: $1 * 1.4) } }
            .onChange(of: now.showsSongs) { rest() }
            .onChange(of: mayHint && now.album != nil && !now.showsSongs, initial: true) { _, may in may ? startHint() : stopHint() }
            .accessibilityAction(named: now.showsSongs ? "Show the cover" : "Show the album's songs") { now.showsSongs.toggle() }
    }

    private var front: some View {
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
                LoopingVideo(file: video, isPlaying: now.isPlaying && now.isSeen, isShown: look.coverMoves)
                    .frame(width: side, height: side)
                    .clipShape(.rect(cornerRadius: 12))
                    .id(video)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: now.artwork)
        .animation(.easeInOut(duration: 0.6), value: now.movingCover)
        .onTapGesture { now.player.open(now.song) }
        .tip("Open in Spotify", .inside, isOn: !now.showsSongs)  // it feels the pointer through the back too
        .accessibilityElement()
        .accessibilityLabel("Open in Spotify")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Turning

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { follow($0.translation.width) }
            .onEnded { release($0.translation.width, speed: $0.velocity.width) }
    }

    private func follow(_ distance: CGFloat) {
        if grabbed == nil {
            grabbed = (angle / 180).rounded() * 180
            stopHint(rests: false)
            now.loadAlbum()
        }
        guard !reduceMotion, let grabbed else { return }
        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.86)) { angle = grabbed + max(-1, min(1, distance / side)) * 180 }
    }

    private func release(_ distance: CGFloat, speed: CGFloat) {
        guard let from = grabbed else { return }
        grabbed = nil
        let reached = distance + speed * 0.18
        turn(to: abs(reached) > side * 0.35 ? from + (reached > 0 ? 180 : -180) : from)
        now.showsSongs = isTurned
        if angle != from { look.turnHints = SwipeHint.shows; hasTurned = true }
    }

    private var isTurned: Bool { Int((angle / 180).rounded()) % 2 != 0 }
    private func turn(to next: Double, _ motion: Animation = settle) { withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : motion) { angle = next } }

    private func rest() {
        guard grabbed == nil else { return }
        let near = (angle / 180).rounded() * 180
        turn(to: isTurned == now.showsSongs ? near : near + (now.showsSongs ? 180 : -180), Self.calm)
    }

    // MARK: Showing how

    private func startHint() {
        guard isLesson ? !hasTurned : look.turnHints < SwipeHint.shows, hinting == nil else { return }
        hinting = Task {
            do {
                try await Task.sleep(for: .seconds(1.4))
                if !isLesson { look.turnHints += 1 }
                withAnimation(.easeOut(duration: 0.5)) { hint = .waiting }
                try await Task.sleep(for: .seconds(1.1))
                repeat {
                    guard !reduceMotion else { break }
                    for way in [1.0, -1] {
                        hint = way > 0 ? .waiting : .waitingBack
                        withAnimation(.easeOut(duration: 0.25)) { hint = way > 0 ? .pressed : .pressedBack }
                        try await Task.sleep(for: .seconds(0.35))
                        withAnimation(SwipeHint.glide) { hint = way > 0 ? .across : .back; angle += 180 * way }
                        try await Task.sleep(for: .seconds(way > 0 ? 3 : 1.6))
                    }
                } while isLesson
                withAnimation(.easeOut(duration: 0.4)) { hint = .words }
                try await Task.sleep(for: .seconds(5))
                stopHint()
            } catch {}
        }
    }

    private func stopHint(rests: Bool = true) {
        guard hinting != nil else { return }
        hinting?.cancel()
        hinting = nil
        withAnimation(.easeOut(duration: 0.25)) { hint = .off }
        if rests { rest() }
    }

    private func keepOpen() {
        guard !now.showsSongs else { return }
        look.turnHints = SwipeHint.shows
        now.showsSongs = true
    }
}

private struct TurningCard<Front: View, Back: View>: View, Animatable {
    var angle: Double
    let fades: Bool  // Reduce Motion
    let front: Front, back: Back
    @Environment(\.listLean) private var lean
    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let turn = angle.remainder(dividingBy: 360), away = abs(turn)
        ZStack {
            face(front, turn: turn, shows: fades ? 1 - away / 180 : away <= 90 ? 1 : 0)
            face(back, turn: (angle - 180).remainder(dividingBy: 360), shows: fades ? away / 180 : away > 90 ? 1 : 0)
        }
        .scaleEffect(fades ? 1 : 1 - 0.1 * sin(away * .pi / 180))
    }

    private func face(_ side: some View, turn: Double, shows: Double) -> some View {
        let turn = abs(turn) < 0.5 ? 0 : turn  // the last bit can't be seen, and until it is over macOS only takes clicks on the left of the list
        let edge = fades ? 0 : sin(abs(turn) * .pi / 180)
        return side
            .background { RoundedRectangle(cornerRadius: 12).fill(.black).shadow(color: .black.opacity(0.35), radius: 24, y: 12).modifier(Slant(lean: lean)) }  // of a plain shape: the list's own would be redrawn with every scroll
            .overlay {
                RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.5 * edge)).allowsHitTesting(false)
            }
            .overlay {
                LinearGradient(colors: [.clear, .white.opacity(0.35), .clear],
                               startPoint: .init(x: turn / 90 - 0.3, y: 0), endPoint: .init(x: turn / 90 + 1.3, y: 1))
                    .opacity(edge)
                    .blendMode(.plusLighter)
                    .clipShape(.rect(cornerRadius: 12))
                    .allowsHitTesting(false)
            }
            .rotation3DEffect(.degrees(fades ? 0 : turn), axis: (x: 0, y: 1, z: 0), perspective: 0.32)
            .opacity(shows)
            .allowsHitTesting(shows > 0.5)
            .accessibilityHidden(shows <= 0.5)
    }
}

private struct SongList: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.listLean) private var lean
    let side: CGFloat
    let onPlay: () -> Void
    @State private var isBrowsing = false
    @State private var isScrolling = false
    @State private var wheel = Wheel()
    private var k: CGFloat { max(0.6, min(1.15, side / 550)) }

    var body: some View {
        ZStack {
            if let album = now.album { list(album).id(album.id).transition(.opacity) }
        }
        .frame(width: side, height: side)
        .animation(.easeOut(duration: 0.35), value: now.album)
        .foregroundStyle(.white)
        .background {
            ZStack {
                Color(white: 0.16)
                if let artwork = now.artwork {
                    SoftCover(artwork: artwork)
                        .id(now.artwork).transition(.opacity)
                }
                LinearGradient(colors: [.black.opacity(0.3), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            }
            .animation(.easeInOut(duration: 0.6), value: now.artwork)
            .clipShape(.rect(cornerRadius: 12))
            .modifier(Slant(lean: lean))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .modifier(Slant(lean: lean))
                .allowsHitTesting(false)
        }
    }

    private func list(_ album: Album) -> some View {
        let current = album.songs.firstIndex { $0.id == now.song?.id }
        return ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Button { now.player.open(album) } label: {
                        VStack(alignment: .leading, spacing: 6 * k) {
                            Text(verbatim: album.title).font(.system(size: 38 * k, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                            Text("^[\(album.songs.count) song](inflect: true), \(Int(album.songs.map(\.durationMS).reduce(0, +) / 60_000)) min")
                                .font(.system(size: 14 * k, weight: .medium)).opacity(0.6)
                        }
                        .tip("Open in Spotify")
                        .padding(.top, 34 * k).padding(.bottom, 24 * k)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(Press())
                    ForEach(Array(album.songs.enumerated()), id: \.element.id) { i, song in
                        SongRow(song: song, far: current.map { min(1, Double(abs(i - $0)) / 6) } ?? 0, isCurrent: i == current, isBrowsing: isBrowsing, isScrolling: isScrolling, k: k) {
                            onPlay(); now.play(song, in: album)
                        }
                    }
                }
                .padding(.horizontal, 32 * k).padding(.bottom, 70 * k)
                .modifier(Slant(lean: lean, side: side))
            }
            .scrollIndicators(.never)
            .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
            .onAppear { wheel.onRun = { isScrolling = $0 } }
            .onChange(of: isBrowsing) { wheel.isListening = isBrowsing }
            .onDisappear { wheel.isListening = false }
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.07), .init(color: .black, location: 0.78), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .contentShape(.rect)
            .onContinuousHover { phase in if case .active = phase { isBrowsing = true } else { isBrowsing = false } }
            .onAppear { reader.scrollTo(now.song?.id ?? "", anchor: .center) }
            .onChange(of: now.song?.id) { center(reader) }
            .task(id: isBrowsing) {
                guard !isBrowsing, (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
                center(reader)
            }
        }
    }

    private func center(_ reader: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.9)) { reader.scrollTo(now.song?.id ?? "", anchor: .center) }
    }
}

@MainActor private final class Wheel: NSObject {  // a mouse wheel jumps a few lines at a time; a trackpad is smooth already
    var onRun: (Bool) -> Void = { _ in }
    private var monitor: Any?
    private var link: CADisplayLink?
    private weak var list: NSScrollView?
    private var at = 0.0, goal = 0.0, speed = 0.0

    var isListening = false {
        didSet {
            guard isListening != oldValue else { return }
            monitor.map(NSEvent.removeMonitor)
            monitor = !isListening ? nil : NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                MainActor.assumeIsolated { self?.takes(event) == true } ? nil : event
            }
            if !isListening { stop() }
        }
    }

    private func takes(_ event: NSEvent) -> Bool {
        guard event.phase.isEmpty, event.momentumPhase.isEmpty else { stop(); return false }
        guard abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX), !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let window = event.window, let list = window.contentView?.hitTest(window.mouseLocationOutsideOfEventStream)?.enclosingScrollView, let content = list.documentView else { return false }
        if link == nil {
            (self.list, at, goal, speed) = (list, list.contentView.bounds.minY, list.contentView.bounds.minY, 0)
            link = (window.screen ?? .main)?.displayLink(target: self, selector: #selector(step))
            link?.add(to: .main, forMode: .common)
            onRun(true)
        }
        let end = max(0, content.frame.height - list.contentView.bounds.height)
        goal = min(end, max(0, goal - event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 30)))
        return true
    }

    @objc private func step(_ link: CADisplayLink) {
        guard let list else { return stop() }
        let t = min(0.05, link.targetTimestamp - link.timestamp), pull = 13.0, gap = at - goal, push = speed + pull * gap, left = exp(-pull * t)
        at = goal + (gap + push * t) * left
        speed = (speed - pull * push * t) * left
        let isDone = abs(at - goal) < 0.3 && abs(speed) < 8
        list.contentView.scroll(to: NSPoint(x: 0, y: isDone ? goal : at))
        list.reflectScrolledClipView(list.contentView)
        if isDone { stop() }
    }

    private func stop() {
        guard link != nil else { return }
        link?.invalidate()
        link = nil
        onRun(false)
    }
}

private struct SoftCover: View {  // blurred once: a live blur would be worked out again for every frame of a scroll
    let artwork: NSImage
    private static let context = CIContext()

    var body: some View {
        if let soft { Image(decorative: soft, scale: 1).resizable().interpolation(.high) }
    }

    private var soft: CGImage? {
        guard let cg = artwork.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let size = CGRect(x: 0, y: 0, width: 96, height: 96)
        let image = CIImage(cgImage: cg).transformed(by: .init(scaleX: 125 / CGFloat(cg.width), y: 125 / CGFloat(cg.height)))
            .clampedToExtent().applyingGaussianBlur(sigma: 20).applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.35])
        return Self.context.createCGImage(image, from: size.offsetBy(dx: 14.5, dy: 14.5))
    }
}

private struct SongRow: View {
    let song: Album.Entry, far: Double, isCurrent, isBrowsing, isScrolling: Bool, k: CGFloat, action: () -> Void
    @State private var isPointed = false
    private var isOver: Bool { isPointed && !isScrolling }

    var body: some View {
        let cut = song.title.dropFirst().firstRange(of: /\s+[(\[]|\s+-\s+/)?.lowerBound ?? song.title.endIndex
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8 * k) {
                Text(verbatim: String(song.title[..<cut])).font(.system(size: 23 * k, weight: .bold)).layoutPriority(1)
                Text(verbatim: song.title[cut...].trimmingCharacters(in: .whitespaces)).font(.system(size: 13 * k, weight: .medium)).opacity(0.7)
                Spacer(minLength: 0)
                Text(verbatim: Duration.milliseconds(song.durationMS).formatted(.time(pattern: .minuteSecond)))
                    .font(.system(size: 13 * k, weight: .medium)).monospacedDigit().fixedSize()
                    .opacity(isOver ? 0.8 : 0).offset(x: isOver ? 0 : 6)
            }
            .lineLimit(1)
            .frame(height: 43 * k)
            .contentShape(.rect)
        }
        .buttonStyle(Press())
        .onHover { isPointed = $0 && song.isPlayable }
        .disabled(!song.isPlayable)
        .opacity(isCurrent ? 1 : !song.isPlayable ? 0.2 : isOver ? 0.9 : isBrowsing ? 0.6 : 0.55 - 0.3 * far)
        .blur(radius: isBrowsing || isCurrent ? 0 : 3 * far)
        .animation(.easeOut(duration: 0.35), value: isBrowsing)
        .animation(.easeOut(duration: 0.2), value: isOver)
        .animation(.easeOut(duration: 0.4), value: isCurrent)
        .accessibilityLabel(song.title)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

struct SwipeHint: View {
    enum Stage { case off, waiting, pressed, across, waitingBack, pressedBack, back, words }
    static let shows = 3
    static let glide = Animation.timingCurve(0.6, 0, 0.15, 1, duration: 1.3)
    let stage: Stage, side: CGFloat
    var hasWords = true

    private var isRight: Bool { [.across, .waitingBack, .pressedBack].contains(stage) }
    private var showsDot: Bool { [.waiting, .pressed, .pressedBack].contains(stage) }
    private var showsWords: Bool { hasWords && [.waiting, .pressed, .back, .words].contains(stage) }

    var body: some View {
        let reach = side * 0.3
        ZStack {
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Circle().fill(.white.opacity(i == 0 ? 0.55 : 0.16))
                        .overlay { if i == 0 { Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5) } }
                        .frame(width: 46 - Double(i) * 6, height: 46 - Double(i) * 6)
                        .offset(x: isRight ? reach : -reach)
                        .animation(Self.glide.delay(Double(i) * 0.035), value: isRight)
                        .zIndex(-Double(i))
                }
            }
            .shadow(color: .black.opacity(0.3), radius: 10, y: 3)
            .scaleEffect(stage == .waiting ? 1.2 : 1, anchor: .init(x: isRight ? 0.8 : 0.2, y: 0.5))
            .opacity(showsDot ? 1 : 0)
            .animation(showsDot ? .easeOut(duration: 0.3) : .easeOut(duration: 0.45).delay(0.75), value: showsDot)
            Text("Swipe to see the album")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 16).frame(height: 36)
                .glass(in: .capsule, shade: 0.4)
                .offset(y: showsWords ? 0 : 6)
                .opacity(showsWords ? 1 : 0)
                .animation(.easeOut(duration: 0.4), value: showsWords)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, side * 0.07)
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
