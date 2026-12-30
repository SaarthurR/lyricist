import SwiftUI

struct PlaylistCover: View {
    let list: Album
    var artwork: NSImage?
    @State private var loaded: NSImage?

    var body: some View {
        let shown = artwork ?? loaded ?? CoverStore.known(list.cover)
        Rectangle().fill(.white.opacity(0.1))
            .overlay {
                if let shown { Image(nsImage: shown).resizable().scaledToFill().transition(.opacity) }
                else { Image(systemName: "music.note.list").font(.system(size: 24, weight: .semibold)).opacity(0.35) }
            }
            .clipped()
            .animation(.easeOut(duration: 0.3), value: shown)
            .task(id: list.cover) { if artwork == nil { loaded = await CoverStore.load(list.cover) } }
            .accessibilityHidden(true)
    }
}

struct PlaylistsButton: View {
    static func center(isFullScreen: Bool) -> CGPoint { CGPoint(x: isFullScreen ? 34 : 100, y: 34) }  // beside the traffic lights, in full screen where they were
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let landed: Int

    var body: some View {
        IconButton("Playlists", symbol: "music.note.list", size: 15) { now.showsPlaylists = true }
            .background { Ripple(trigger: landed) }
            .keyframeAnimator(initialValue: 1.0, trigger: landed) { icon, size in icon.scaleEffect(size) } keyframes: { _ in
                CubicKeyframe(reduceMotion ? 1 : 1.22, duration: 0.14)
                SpringKeyframe(1, duration: 0.5, spring: .init(response: 0.35, dampingRatio: 0.6))
            }
    }
}

struct Ripple: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle().strokeBorder(.white, lineWidth: 1.5)
            .keyframeAnimator(initialValue: 1.0, trigger: trigger) { ring, spread in
                ring.scaleEffect(1 + spread * 1.1).opacity(0.7 * (1 - spread))
            } keyframes: { _ in
                MoveKeyframe(reduceMotion ? 1 : 0)
                CubicKeyframe(1, duration: 1.4)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct CoverFlight: Identifiable {
    let id = UUID()
    let list: Album, from: CGRect, to: CGRect
}

struct FlyingCover: View {  // from the search into the button that opens the shelf
    let flight: CoverFlight
    var artwork: NSImage?
    let onLand: () -> Void
    @State private var way = 0.0

    var body: some View {
        PlaylistCover(list: flight.list, artwork: artwork)
            .modifier(Arc(way: way, flight: flight))
            .allowsHitTesting(false)
            .onAppear { withAnimation(.timingCurve(0.55, 0, 0.2, 1, duration: 0.95)) { way = 1 } completion: { onLand() } }
    }

    private struct Arc: ViewModifier, Animatable {
        var way: Double
        let flight: CoverFlight
        nonisolated var animatableData: Double {
            get { way }
            set { way = newValue }
        }

        func body(content: Content) -> some View {
            let (a, b) = (flight.from, flight.to), side = a.width + (b.width - a.width) * way, lift = sin(way * .pi)
            content
                .frame(width: max(1, side), height: max(1, side))
                .clipShape(.rect(cornerRadius: min(9, side * 0.2)))
                .shadow(color: .black.opacity(0.35), radius: 6 + 14 * lift, y: 4 + 8 * lift)
                .opacity(min(1, (1 - way) / 0.12))
                .position(x: a.midX + (b.midX - a.midX) * way, y: a.midY + (b.midY - a.midY) * way + 70 * lift)
        }
    }
}

struct PlaylistShelf: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let panel: PanelSize, tallest: CGFloat
    let onAdd: () -> Void
    @State private var opened: String?
    @State private var content: CGFloat = 200
    @Namespace private var covers

    private var side: CGFloat { (panel.width - 2 * panel(20) - panel(12)) / 2 }
    private var list: Album? { now.playlists.all.first { $0.id == opened } }

    var body: some View {
        let head = panel(28) + panel(14) + panel(12)
        VStack(spacing: 0) {
            header.padding(.horizontal, panel(20)).padding(.top, panel(14)).padding(.bottom, panel(12))
            ZStack(alignment: .top) {
                if let list { songs(of: list).transition(.opacity) } else { grid.transition(.opacity) }
            }
        }
        .frame(width: panel.width, height: list == nil ? min(tallest, head + content) : tallest, alignment: .top)
        .foregroundStyle(.white)
        .clipShape(.rect(cornerRadius: 22))
        .background { Color.clear.glass(in: .rect(cornerRadius: 22), shade: 0.34).shadow(color: .black.opacity(0.25), radius: 30, y: 12) }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.9), value: opened)
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: now.playlists.all.map(\.id))
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: content)
        .onDisappear { now.playlists.forgetRemoved() }
        .onChange(of: opened) { now.searching = false }
        .onAppear { now.readSettings() }
        .task { await now.playlists.refresh() }
    }

    private var header: some View {
        HStack(spacing: panel(8)) {
            ZStack(alignment: .leading) {
                if let list {
                    round("chevron.left", "All playlists") { opened = nil }
                        .accessibilityValue(list.title).transition(AnyTransition(.blurReplace))
                } else {
                    Text("Playlists").font(.system(size: panel(20), weight: .bold)).transition(AnyTransition(.blurReplace))
                }
            }
            Spacer(minLength: 0)
            if let list {
                round("trash", "Remove from Lyricist") { opened = nil; now.playlists.remove(list) }.transition(AnyTransition(.blurReplace))
            } else if let removed = now.playlists.removed {
                Button { now.playlists.undoRemove() } label: {
                    Text("Undo").font(.system(size: panel(12), weight: .medium)).padding(.horizontal, panel(12)).frame(height: panel(28)).quietFill(.capsule)
                }
                .buttonStyle(Press()).tip("Bring back \(removed.list.title)").transition(AnyTransition(.blurReplace))
            }
            round("xmark", "Close") { now.showsPlaylists = false }.keyboardShortcut(.cancelAction)
        }
        .frame(height: panel(28))
        .animation(.easeInOut(duration: 0.25), value: now.playlists.removed?.list.id)
    }

    private func round(_ symbol: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: panel(12), weight: .bold)).frame(width: panel(28), height: panel(28)).quietFill(.circle)
        }
        .buttonStyle(Press()).accessibilityLabel(name).tip(name)
    }

    // MARK: All of them

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: panel(12)), count: 2), alignment: .leading, spacing: panel(14)) {
                ForEach(now.playlists.all) { tile($0) }
                addTile
            }
            .padding(.horizontal, panel(20)).padding(.top, panel(2)).padding(.bottom, panel(20))
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { content = $0 }
        }
        .scrollIndicators(.never)
        .modifier(SteadyScroll())
    }

    private func tile(_ list: Album) -> some View {
        PlaylistTile(list: list, side: side, panel: panel, isCurrent: now.isFrom(list), isPlaying: now.isFrom(list) && now.isPlaying) {
            PlaylistCover(list: list).matchedGeometryEffect(id: list.id, in: covers).frame(width: side, height: side)
        } open: { opened = list.id } play: { now.playOrPause(list) }
            .contextMenu {  // afterMenu
                Button(now.isFrom(list) && now.isPlaying ? "Pause" : "Play") { afterMenu { now.playOrPause(list) } }
                Button(now.isFrom(list) && now.isShuffling ? "Turn Shuffle Off" : "Shuffle") { afterMenu { now.shuffle(list) } }
                Divider()
                Button("Remove from Lyricist") { afterMenu { now.playlists.remove(list) } }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
    }

    private var addTile: some View {
        Button(action: onAdd) {
            VStack(alignment: .leading, spacing: panel(7)) {
                Image(systemName: "plus").font(.system(size: panel(22), weight: .semibold))
                    .frame(width: side, height: side).quietFill(.rect(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Add a playlist").font(.system(size: panel(13), weight: .semibold))
                    Text("Paste its link").font(.system(size: panel(11), weight: .medium)).opacity(0.6)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(Press(rest: 0.85))
    }

    // MARK: One of them

    private func songs(of list: Album) -> some View {
        let isCurrent = now.isFrom(list), isPlaying = isCurrent && now.isPlaying, isShuffling = isCurrent && now.isShuffling, current = isCurrent ? now.song.flatMap(list.entry) : nil
        return ScrollView {
            LazyVStack(spacing: 0) {
                PlaylistCover(list: list).matchedGeometryEffect(id: list.id, in: covers)
                    .frame(width: panel(160), height: panel(160)).clipShape(.rect(cornerRadius: 9))
                    .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
                Text(verbatim: list.title).font(.system(size: panel(20), weight: .bold)).lineLimit(2).multilineTextAlignment(.center).padding(.top, panel(16))
                Text(list.count).font(.system(size: panel(12), weight: .medium)).opacity(0.6).padding(.top, 3)
                HStack(spacing: panel(10)) {
                    Button { now.playOrPause(list) } label: {
                        HStack(spacing: 6) { PlayPauseIcon(play: isPlaying ? 0 : 1, size: panel(16), color: .black); Text(isPlaying ? "Pause" : "Play").contentTransition(.opacity) }
                            .foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: panel(34)).background(.white, in: .capsule)
                    }
                    .buttonStyle(Press(lift: 1.03))
                    .animation(reduceMotion ? nil : .spring(response: 0.57, dampingFraction: 0.75), value: isPlaying)
                    Button { now.shuffle(list) } label: {
                        Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity).frame(height: panel(34))
                            .background(.white.opacity(isShuffling ? 0.28 : 0), in: .capsule).quietFill(.capsule)
                    }
                    .buttonStyle(Press(lift: 1.03))
                    .animation(.easeOut(duration: 0.2), value: isShuffling)
                    .tip(isShuffling ? "Shuffle is on" : isCurrent ? "Shuffle" : "Play in random order")
                    .accessibilityAddTraits(isShuffling ? .isSelected : [])
                }
                .font(.system(size: panel(13), weight: .semibold))
                .padding(.vertical, panel(16))
                ForEach(Array(list.songs.enumerated()), id: \.offset) { _, song in
                    SmallSongRow(song: song, isCurrent: current?.id == song.id) { now.play(song, in: list) }
                }
            }
            .padding(.horizontal, panel(20)).padding(.top, panel(8)).padding(.bottom, panel(24))
        }
        .scrollIndicators(.never)
        .modifier(SteadyScroll())
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.012), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
        }
    }
}

private struct PlaylistTile<Cover: View>: View {
    let list: Album, side: CGFloat, panel: PanelSize, isCurrent: Bool, isPlaying: Bool
    @ViewBuilder let cover: Cover
    let open: () -> Void, play: () -> Void
    @State private var isOver = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: panel(7)) {
                cover.clipShape(.rect(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(verbatim: list.title).font(.system(size: panel(13), weight: .semibold)).lineLimit(1)
                        if isPlaying { Image(systemName: "speaker.wave.2.fill").font(.system(size: panel(9), weight: .semibold)).transition(.opacity) }
                    }
                    Text(list.count).font(.system(size: panel(11), weight: .medium)).opacity(0.6)
                }
                .frame(width: side, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(Press(press: 0.97))
        .accessibilityLabel(list.title).accessibilityValue(list.count)
        .overlay(alignment: .topTrailing) {
            Button(action: play) {
                PlayPauseIcon(play: isPlaying ? 0 : 1, size: panel(18))
                    .animation(reduceMotion ? nil : .spring(response: 0.57, dampingFraction: 0.75), value: isPlaying)
                    .frame(width: panel(34), height: panel(34)).glass(in: .circle, shade: 0.4).contentShape(.circle)
            }
            .buttonStyle(Press(lift: 1.08))
            .accessibilityLabel("\(isPlaying ? "Pause" : "Play") \(list.title)")
            .opacity(isOver || isCurrent ? 1 : 0).scaleEffect(isOver || isCurrent ? 1 : 0.85)
            .padding(.trailing, 8).padding(.top, side - panel(34) - 8)
        }
        .onHover { isOver = $0 }
        .animation(.easeOut(duration: 0.18), value: isOver)
        .animation(.easeOut(duration: 0.25), value: isPlaying)
        .animation(.easeOut(duration: 0.25), value: isCurrent)
    }
}
