import ColorKit
import SwiftUI

/// The whole window: background, cover and controls on the left, lyrics on the right, glow on top.
struct StageView: View {
    @Environment(NowPlaying.self) private var now
    @Environment(Updater.self) private var updater
    @Binding var settingsOpen: Bool
    private let look = Look()

    @State private var spots = Spots()
    @State private var controlsVisible = true
    @State private var panelActivity = Date.distantPast
    @State private var flight: CoverFlight?
    @State private var landed = 0
    @State private var centered: [LyricLine] = []  // stays the last song's while its lyrics fade out
    @State private var isFullScreen = false
    @State private var settingsBuilt = false
    @State private var settingsIn = false  // built unseen first: building takes 0.1 s, which ate the start of the slide
    /// First run: the welcome screen's steps, then its last button was pressed, then the song scrolls in.
    @State private var news: [NewFeature] = []
    @State private var asking: Ask?
    private enum FirstRun { case steps, pressed, landing, over }
    @State private var firstRun = Look().glowAsked ? FirstRun.over : .steps
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Dusk: shown until the first cover loads.
    static let restingColors = [0x20304F, 0x8E3B2E, 0xC77B3B, 0x2B1B33, 0x3C5C86].map(Color.init(rgb:))

    private var colors: [Color] { look.background == BackgroundColor.album ? now.albumColors : BackgroundColor.shades(of: look.background) }
    private var isReady: Bool { now.link == .ready && look.glowAsked && now.song != nil }
    /// The first moment after opening: no welcome screen for someone whose song is about to show.
    private var isChecking: Bool { now.link == .checking && firstRun == .over }
    private var isWelcoming: Bool { !isReady || firstRun == .steps || firstRun == .pressed }

    private var isCovered: Bool { !news.isEmpty || asking != nil }
    private var mayRest: Bool { !settingsOpen && !isWelcoming && !isCovered }
    private var isFree: Bool { isReady && mayShelve }  // only the song is there, so search and playlists may open
    private var mayShelve: Bool { now.link == .ready && look.glowAsked && !settingsOpen && !isCovered && firstRun == .over }  // also without a song: Spotify can have none for a moment between two

    var body: some View {
        withSearch
        .onChange(of: now.searching || now.showsPlaylists) { if $1, isFree { panelActivity = .now } else if $1 { (now.searching, now.showsPlaylists) = (false, false) } }  // P also works while the settings are open
        .onChange(of: now.showsSongs) { now.searching = false }
        .onChange(of: now.lines, initial: true) { if !now.lines.isEmpty { centered = now.lines } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { note in
            if let window = Self.window, note.object as? NSWindow === window { now.searching = false }
        }
        .onChange(of: isFree) { if !isFree { now.searching = false } }
        .onChange(of: mayShelve) { if !mayShelve { now.showsPlaylists = false } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willEnterFullScreenNotification)) { _ in withAnimation { isFullScreen = true } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willExitFullScreenNotification)) { _ in withAnimation { isFullScreen = false } }
        .onAppear { isFullScreen = Self.window?.styleMask.contains(.fullScreen) == true }
        .modifier(TipLayer())
        .background { BackgroundView(colors: colors, duration: reduceMotion ? 0 : look.drift, pick: look.background, isMoving: now.isSeen && (now.isPlaying || now.song == nil), spots: $spots) }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
            if let window = Self.window, note.object as? NSWindow === window { now.isSeen = window.occlusionState.contains(.visible) }
        }
        .task(id: mayRest) { await hideControlsWhenIdle(mayRest: mayRest) }
        .task(id: now.artwork) { await readColors() }
    }

    private var pages: some View {
        GeometryReader { geo in
            let docked = settingsIn && geo.size.width > 980
            let panel = PanelSize(window: geo.size).width + 16, shelved = mayShelve && now.showsPlaylists && geo.size.width > 980
            let size = CGSize(width: geo.size.width - (docked ? panel : 0) - (shelved ? panel : 0), height: geo.size.height)
            ZStack {
                if firstRun != .over { welcome(in: size).transition(.opacity) } else if isWelcoming && !isChecking { NothingPlaying(size: size).transition(.opacity) }
                if !isWelcoming {
                    song(in: size)
                        .opacity(isCovered ? 0 : 1)
                        .blur(radius: isCovered && !reduceMotion ? 20 : 0)
                        .allowsHitTesting(!isCovered).accessibilityHidden(isCovered)
                        .transition(landing(in: size))
                }
            }
            .frame(width: size.width, height: size.height)
            .overlay(alignment: .topTrailing) { corner }
            .offset(x: shelved ? panel : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: shelved)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .overlay {  // over the whole window, not the part a panel leaves: these pages stand still while one slides
                if !isWelcoming {
                    if !news.isEmpty { WhatsNewView(features: news, size: geo.size, playlistsAt: PlaylistsButton.center(isFullScreen: isFullScreen), onSettings: { closeNews(); settingsOpen = true },
                                                      onPlaylists: { closeNews(); now.showsPlaylists = true }, onAddPlaylist: { closeNews(); now.searching = true }, onDone: closeNews)
                            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: news.contains(.settings) ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))) }
                    if let asking { AskPage(ask: asking, size: geo.size) { self.asking = nil }.transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96))) }
                }
            }
            .animation(.easeInOut(duration: 0.8), value: news)
            .animation(.easeInOut(duration: 0.8), value: asking)
            .animation(firstRun == .landing ? scroll : .easeInOut(duration: 1), value: isWelcoming)
        }
    }

    private var withHandlers: some View {
        pages
        .onChange(of: firstRun == .pressed && isReady) { _, starts in if starts { land() } }
        .task(id: isReady && firstRun == .over && !settingsOpen) {
            guard isReady, firstRun == .over, !settingsOpen, (try? await Task.sleep(for: .seconds(look.newsSeen < 0 ? 3.5 : 1.5))) != nil else { return }
            openNews(since: look.newsSeen)
        }
        .onChange(of: now.wantsNews) { if now.wantsNews { openNews(since: 0); now.wantsNews = false } }
        .contentShape(.rect)
        .simultaneousGesture(TapGesture().onEnded { (settingsOpen, now.searching) = (false, false) }, isEnabled: settingsOpen || now.searching)  // a click beside a panel closes it and still does what it was for
        .gesture(TapGesture().onEnded { now.showsPlaylists = false }, isEnabled: now.showsPlaylists)  // the playlists only on an empty place: a button, a lyric or the cover takes the click itself
        .contextMenu {  // afterMenu
            LyricsMenuItem(now: now)
            Button(look.showCover ? "Hide Cover" : "Show Cover") { afterMenu { look.showCover.toggle() } }
            Button("Settings…") { afterMenu { settingsOpen = true } }
        }
    }

    private var withSettings: some View {
        withHandlers
        .overlay {
            if look.glowOn {
                MusicGlowView(bundleID: now.isPlaying && !look.glowAmbient ? SpotifyPlayer.bundleID : nil, hasSong: now.song != nil, isSeen: now.isSeen, artwork: now.artwork, style: look.glowStyle,
                              ambientSpeed: look.glowAmbient ? (reduceMotion ? 0 : look.glowDrift) : nil, follows: look.glowFollows,
                              amount: look.glowAmount, reach: look.glowReach, reaction: look.glowReaction, snap: look.glowSnap,
                              background: look.background, volume: now.volume, speed: reduceMotion ? 0 : look.glowSpeed)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: look.glowOn)
        .background { if firstRun == .over { AskClock(mayAsk: isFree && !now.searching && !now.showsPlaylists && !now.showsSongs) { asking = $0 } } }
        .onChange(of: look.coverMoves) { Task { await now.updateMovingCover() } }
        .overlay {  // above the glow, so a bright one can't wash out the settings
            GeometryReader { geo in
                let panel = PanelSize(window: geo.size)
                if settingsBuilt {
                    SettingsPanel(albumColors: now.albumColors) { settingsOpen = false }
                        .frame(width: panel.width)
                        .environment(\.panelSize, panel).environment(\.tipsFollow, true)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .opacity(settingsIn ? 1 : 0).offset(x: settingsIn ? 0 : 24)
                        .allowsHitTesting(settingsIn).accessibilityHidden(!settingsIn)
                        .onAppear { afterMenu { afterMenu { slideSettings(in: settingsOpen) } } }  // two turns of the run loop: drawn once by then
                }
            }
        }
        .onChange(of: settingsOpen, initial: true) {
            if settingsOpen, !settingsBuilt { settingsBuilt = true } else { slideSettings(in: settingsOpen) }
        }
    }

    private var withSearch: some View {
        withSettings
        .background {
            if isFree {
                Button("Search") { now.searching = true }.keyboardShortcut("f").opacity(0).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .overlay {
            GeometryReader { geo in
                let isOpen = mayShelve && now.showsPlaylists
                ZStack(alignment: .topLeading) {
                    if isOpen {
                        PlaylistShelf(panel: PanelSize(window: geo.size), tallest: geo.size.height - 32) { (now.showsPlaylists, now.searching) = (false, true) }
                        .padding(16)
                        .geometryGroup()  // or the X, still in its press's 0.12 s, leaves before the panel
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(x: -24)))
                    } else if isFree && controlsVisible {
                        let at = PlaylistsButton.center(isFullScreen: isFullScreen)
                        PlaylistsButton(landed: landed).padding(.leading, at.x - 20).padding(.top, at.y - 20).transition(.opacity)
                    }
                }
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.9), value: isOpen)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isFree {
                SearchButton(activity: { panelActivity = .now }, onAdd: add)
                    .opacity(controlsVisible || now.searching ? 1 : 0)
                    .allowsHitTesting(controlsVisible || now.searching)
                    .accessibilityHidden(!controlsVisible && !now.searching)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: now.searching)
        .overlay { if let flight { FlyingCover(flight: flight) { land(flight) }.id(flight.id) } }
    }

    private func welcome(in size: CGSize) -> some View {
        WelcomeView(size: size, colors: colors, onScroll: moveBackground, isLeaving: firstRun == .landing,
                    onDone: { if firstRun == .steps { firstRun = .pressed } })
    }

    /// The background moves on with a scroll.
    private func moveBackground(_ scroll: Animation) {
        withAnimation(scroll) { spots = .random() }
    }

    private var scroll: Animation { reduceMotion ? .easeInOut(duration: 1) : WelcomeView.scroll }

    private func openNews(since build: Int) {
        let found = NewFeature.since(build)
        guard isReady, firstRun == .over, news.isEmpty, !found.isEmpty else { return }
        (settingsOpen, news, asking) = (false, found, nil)
    }

    private func add(_ list: Album, from: CGRect) {
        panelActivity = .now
        let at = PlaylistsButton.center(isFullScreen: isFullScreen)
        if !reduceMotion {
            flight = CoverFlight(list: list, from: from, to: CGRect(x: at.x - 8, y: at.y - 8, width: 16, height: 16))
        }
        now.playlists.add(list)
    }

    private func land(_ arrived: CoverFlight) {
        guard flight?.id == arrived.id else { return }
        flight = nil
        landed += 1
    }

    private func slideSettings(in isIn: Bool) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9)) { settingsIn = isIn } completion: {
            if !settingsOpen { settingsBuilt = false }
        }
    }

    private func closeNews() {
        news = []
        now.showsSongs = false
        (look.newsSeen, look.turnHints) = (NewFeature.latest, SwipeHint.shows)
    }

    private func land() {
        look.newsSeen = -1  // the tour also shows where the settings are, now or the next time it opens
        now.loadAlbum()
        if !reduceMotion { moveBackground(scroll) }
        withAnimation(scroll) { firstRun = .landing } completion: {
            withAnimation(.easeOut(duration: 0.7)) { firstRun = .over }  // brings the corner buttons
        }
    }

    /// The song rises the last part of the scroll and fades in as it settles.
    private func landing(in size: CGSize) -> AnyTransition {
        guard firstRun == .landing, !reduceMotion else { return .opacity }
        return .asymmetric(insertion: .offset(y: WelcomeView.travel(in: size)).combined(with: .opacity.animation(.easeOut(duration: 1.3).delay(2.75))), removal: .opacity)
    }

    private func song(in size: CGSize) -> some View {
        let layout = StageLayout(cover: look.showCover, lyrics: look.showLyrics && now.hasLyrics)
        return ZStack {
            if layout.hasLyrics {
                lyrics(in: size, clearsControls: layout == .lyrics && controlsVisible)
                    .frame(width: size.width / 2)  // always, so no line wraps anew on the way
                    .offset(x: layout == .both ? size.width / 4 : LyricsView.centering(centered, scale: lyricScale(in: size), width: size.width / 2))
                    .transition(.opacity)
            }
            CoverView(size: size, layout: layout, controlsVisible: controlsVisible,
                      mayHint: firstRun == .over && !settingsOpen && !isCovered && NewFeature.since(look.newsSeen).isEmpty)
                .frame(width: layout == .both ? size.width / 2 : size.width)
                .offset(x: layout == .both ? -size.width / 4 : 0)
            SongName(size: size, layout: layout, controlsVisible: controlsVisible)
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.85), value: layout)
    }

    private func lyricScale(in size: CGSize) -> CGFloat { min(1, max(0.5, size.width / 1470)) * look.lyricSize }

    private func lyrics(in size: CGSize, clearsControls: Bool) -> some View {
        LyricsView(lyrics: now.lines, currentIndex: now.lineIndex, padding: size.height / 2,
                   scale: lyricScale(in: size),
                   wordFill: look.wordStyle != .line, wordAtATime: look.wordStyle == .word,
                   songTimeMS: { now.lyricTimeMS() }, onSeek: now.seek(toLine:))
            .opacity(now.lines.isEmpty ? 0 : 1)  // the last song's lyrics fade out before the next ones come in
            .allowsHitTesting(!now.lines.isEmpty)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: clearsControls ? 0.42 : 0.5),
                                         .init(color: .clear, location: clearsControls ? 1 - 190 / size.height : 1), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .animation(.easeInOut(duration: NowPlaying.lyricsFade), value: now.lines.isEmpty)
    }

    @ViewBuilder private var corner: some View {
        if controlsVisible, !settingsOpen, !isCovered, firstRun == .over {
            HStack(spacing: 4) {
                if let restart = updater.restart {
                    Button(action: restart) {
                        Text("Update").font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).frame(height: 28).quietFill(.capsule)
                    }
                    .buttonStyle(Press()).tip("Restart into the new version")
                }
                if isReady { Color.clear.frame(width: 40, height: 40) }
                LayoutButton()
                IconButton("Full Screen", symbol: "arrow.up.left.and.arrow.down.right", size: 14) { Self.window?.toggleFullScreen(nil) }
                IconButton("Settings", symbol: "slider.horizontal.3", size: 15) { settingsOpen = true }
            }
            .padding(14)
            .opacity(now.searching ? 0 : 1)
            .transition(.opacity)
        }
    }

    private static var window: NSWindow? { NSApp.windows.first { ($0.identifier?.rawValue ?? "").hasPrefix("stage") } }

    /// Two seconds without the pointer, playing or paused, and the controls, the traffic lights and the cursor go.
    /// Polled, because the cover and the lyrics each eat their own hover events.
    private func hideControlsWhenIdle(mayRest: Bool) async {  // handed in: in the released app a task keeps reading the saved settings it started with, so after the first run nothing ever hid
        var last = NSEvent.mouseLocation, movedAt = Date.now, wasPlaying = now.isPlaying
        while (try? await Task.sleep(for: .milliseconds(250))) != nil {
            guard let window = Self.window else { continue }
            let pointer = NSEvent.mouseLocation
            let isOver = window.isKeyWindow && window.frame.contains(pointer)  // working on another screen doesn't count
            let scrolls = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .scrollWheel) < 0.3
            let moved = hypot(pointer.x - last.x, pointer.y - last.y) > 3  // a mouse on a desk trembles
            if ((moved || scrolls) && isOver) || firstRun != .over { (last, movedAt) = (pointer, .now) }
            if now.isPlaying != wasPlaying { (wasPlaying, movedAt) = (now.isPlaying, .now) }  // play and pause show them again
            let idle = Date.now.timeIntervalSince(max(movedAt, panelActivity)) > (now.searching || now.showsPlaylists ? 8 : 2)  // time to read what was found
            let rests = mayRest && (idle || !window.isKeyWindow)  // a pointer left lying on the shelf counts as idle too, or nothing ever hid
            if rests { now.searching = false }
            guard rests == controlsVisible else { continue }
            withAnimation(rests ? .easeInOut(duration: 0.9) : .spring(response: 0.55, dampingFraction: 0.9)) { controlsVisible = !rests }
            if rests { now.showsSongs = false }
            if !window.styleMask.contains(.fullScreen) {
                window.standardWindowButton(.closeButton)?.superview?.animator().alphaValue = rests ? 0 : 1
            }
            if rests, isOver { NSCursor.setHiddenUntilMouseMoves(true) }
        }
    }

    private func readColors() async {
        guard let artwork = now.artwork else { return }
        let found = await Task.detached(priority: .userInitiated) {  // off the main thread: 80 to 220 ms, a visible hitch on every skip
            try? artwork.dominantColors(with: .best, algorithm: .kMeansClustering)
        }.value
        if let found, !found.isEmpty, !Task.isCancelled { now.albumColors = found.map(Self.deepened) }
    }

    /// Cover colors, darker and richer, so white lyrics stay readable on them.
    private static func deepened(_ color: NSColor) -> Color {
        guard let c = color.usingColorSpace(.sRGB) else { return .black }
        let s = c.saturationComponent
        return Color(nsColor: NSColor(hue: c.hueComponent, saturation: s < 0.9 ? min(1, max(0.1, s * 3)) : s,
                                      brightness: max(c.brightnessComponent - 0.2, 0.1), alpha: 1))
    }
}

extension Color {
    init(rgb: Int) {
        self.init(.sRGB, red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct IconButton: View {
    let name: String, symbol: String, size: CGFloat, slide: Double, spin: Double, action: () -> Void
    @State private var clicks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ name: String, symbol: String, size: CGFloat, slide: Double = 0, spin: Double = 0, action: @escaping () -> Void) {
        (self.name, self.symbol, self.size, self.slide, self.spin, self.action) = (name, symbol, size, slide, spin, action)
    }

    var body: some View {
        Button { clicks += 1; action() } label: {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .keyframeAnimator(initialValue: 0.0, trigger: clicks) { icon, push in
                    icon.offset(x: push * slide)
                } keyframes: { _ in
                    CubicKeyframe(reduceMotion ? 0 : 1, duration: 0.26)
                    CubicKeyframe(0, duration: 0.46)
                }
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(clicks) * spin), anchor: .init(x: 0.5, y: 0.54))
                .animation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.5), value: clicks)
                .overlay { if spin != 0 { Text(verbatim: "15").font(.system(size: size * 0.4, weight: .bold)).offset(x: size * -0.006, y: size * 0.0613) } }
                .offset(y: spin != 0 ? -size * 0.051 : 0)  // the ring's middle, not the arrow's, lines up with the other buttons
                .frame(width: 40, height: 40)
                .contentShape(.circle)
        }
        .buttonStyle(Press(lift: 1.08, rest: 0.8))
        .tip(name)
        .accessibilityLabel(name)
    }
}

struct PlayButton: View {
    let isPlaying: Bool, action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            PlayPauseIcon(play: isPlaying ? 0 : 1, size: 33)
                .animation(reduceMotion ? nil : .spring(response: 0.57, dampingFraction: 0.75), value: isPlaying)
                .frame(width: 40, height: 40)
                .contentShape(.circle)
        }
        .buttonStyle(Press(lift: 1.08, rest: 0.8, press: 1))
        .tip(isPlaying ? "Pause" : "Play")
        .accessibilityLabel(isPlaying ? "Pause" : "Play")
    }
}
