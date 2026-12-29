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

    private static let settle = Animation.spring(response: 0.7, dampingFraction: 0.8)

    var body: some View {
        TurningCard(angle: angle, fades: reduceMotion, front: front, back: SongList(side: side) { keepOpen() })
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
            .modifier(Tilt(side: side, isStill: now.showsSongs || hint != .off))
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
                LoopingVideo(file: video, isPlaying: now.isPlaying)
                    .frame(width: side, height: side)
                    .clipShape(.rect(cornerRadius: 12))
                    .id(video)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: now.artwork)
        .animation(.easeInOut(duration: 0.6), value: now.movingCover)
        .onTapGesture { now.player.open(now.song) }
        .tip("Open in Spotify", .inside)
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
    private func turn(to next: Double) { withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : Self.settle) { angle = next } }

    private func rest() {
        guard grabbed == nil else { return }
        let near = (angle / 180).rounded() * 180
        turn(to: isTurned == now.showsSongs ? near : near + (now.showsSongs ? 180 : -180))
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
        let edge = fades ? 0 : sin(abs(turn) * .pi / 180)
        return side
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
    let side: CGFloat
    let onPlay: () -> Void

    var body: some View {
        let k = max(0.72, min(1.1, side / 550)), edge = 30 * k
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4 * k) {
                Text(verbatim: now.album?.title ?? now.song?.album ?? "").font(.system(size: 24 * k, weight: .bold))
                Text(verbatim: now.song?.artist ?? "").font(.system(size: 15 * k, weight: .medium)).opacity(0.65)
            }
            .lineLimit(1)
            .padding(.horizontal, edge)
            .padding(.top, edge)
            .padding(.bottom, 10 * k)
            ZStack {
                if let album = now.album { list(album, k: k, edge: edge).id(album.id).transition(.opacity) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeOut(duration: 0.35), value: now.album)
        }
        .foregroundStyle(.white)
        .frame(width: side, height: side)
        .background {
            ZStack {
                Color(white: 0.16)
                if let artwork = now.artwork {
                    Image(nsImage: artwork).resizable().blur(radius: side * 0.14, opaque: true).saturation(1.3).scaleEffect(1.25)
                        .id(now.artwork).transition(.opacity)
                }
                Color.black.opacity(0.5)
            }
            .animation(.easeInOut(duration: 0.6), value: now.artwork)
        }
        .clipShape(.rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.1)) }
    }

    private func list(_ album: Album, k: CGFloat, edge: CGFloat) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(album.songs.enumerated()), id: \.element.id) { i, song in
                        SongRow(number: i + 1, song: song, isCurrent: song.id == now.song?.id, k: k) { onPlay(); now.play(song, in: album) }
                    }
                }
                .padding(.horizontal, edge)
                .padding(.vertical, 10 * k)
            }
            .scrollIndicators(.never)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14 * k)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 40 * k)
                }
            }
            .onAppear { reader.scrollTo(now.song?.id, anchor: .center) }
            .onChange(of: now.song?.id) { _, id in withAnimation(.easeInOut(duration: 0.5)) { reader.scrollTo(id, anchor: .center) } }
        }
    }
}

private struct SongRow: View {
    let number: Int, song: Album.Entry, isCurrent: Bool, k: CGFloat, action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14 * k) {
                Text(verbatim: "\(number)").opacity(0.6).frame(width: 20 * k, alignment: .leading)
                Text(verbatim: song.title).font(.system(size: 15 * k, weight: isCurrent ? .bold : .medium)).lineLimit(1)
                Spacer(minLength: 8)
                Text(verbatim: Duration.milliseconds(song.durationMS).formatted(.time(pattern: .minuteSecond))).opacity(0.6)
            }
            .font(.system(size: 12.5 * k, weight: .medium)).monospacedDigit()
            .frame(height: 36 * k)
            .contentShape(.rect)
        }
        .buttonStyle(Press(rest: isCurrent ? 1 : 0.6))
        .disabled(!song.isPlayable)
        .opacity(song.isPlayable ? 1 : 0.4)
        .animation(.easeOut(duration: 0.3), value: isCurrent)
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
