import SwiftUI

enum NewFeature: CaseIterable {
    case turningCover, playlists, settings

    var build: Int {
        switch self {
        case .turningCover: 27
        case .playlists: 38
        case .settings: 0  // not new, so only the first run shows them (newsSeen is -1 then)
        }
    }
    var title: String {
        switch self {
        case .turningCover: "The cover has a back"
        case .playlists: "Bring your playlists"
        case .settings: "Make it yours"
        }
    }
    var line: Text {
        switch self {
        case .turningCover: Text("Swipe it to see the album. Click a song to play it.")
        case .playlists: Text("Paste a Spotify playlist link into search, then find it at the top left.")
        case .settings: Text("Settings are at the top right.")
        }
    }

    static var latest: Int { allCases.map(\.build).max() ?? 0 }
    static func since(_ build: Int) -> [NewFeature] { allCases.filter { $0.build > build } }
}

struct WhatsNewView: View {
    let features: [NewFeature], size: CGSize, playlistsAt: CGPoint, onSettings, onPlaylists, onAddPlaylist, onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    private var isLast: Bool { page == features.count - 1 }

    var body: some View {
        let feature = features[page], adds = isLast && feature == .playlists, side = max(200, min(400, size.height * 0.46, size.width * 0.5))
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                VStack(spacing: 0) {
                    Group {
                        switch feature {
                        case .turningCover: CoverCard(side: side, mayHint: true, isLesson: true)
                        case .playlists, .settings: Color.clear
                        }
                    }
                    .frame(height: side)
                    Text(feature.title).font(.system(size: 30, weight: .bold)).lineLimit(1).frame(height: 36).padding(.top, 44)
                    feature.line.font(.system(size: 16, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).frame(height: 20).opacity(0.7).padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .id(page)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(x: 70), removal: .offset(x: -70)).combined(with: AnyTransition(.blurReplace)))
            }
            VStack(spacing: 8) {  // two fixed places: the words change, the buttons never move
                Button { if adds { onAddPlaylist() } else { next() } } label: {
                    word(adds ? "Add a playlist" : isLast ? "Back to the music" : "Next")
                        .foregroundStyle(.black).frame(width: 184, height: 44).background(.white, in: .capsule)
                }
                .buttonStyle(Press(lift: 1.04))
                .keyboardShortcut(.defaultAction)
                Button(action: next) {
                    word(adds ? "Back to the music" : "Skip").font(.system(size: 13, weight: .medium)).frame(width: 184, height: 36).contentShape(.rect)
                }
                .buttonStyle(Press(rest: 0.6))
                .opacity(isLast && !adds ? 0 : 1).disabled(isLast && !adds).accessibilityHidden(isLast && !adds)
            }
            .font(.system(size: 15, weight: .semibold))
            .animation(.easeInOut(duration: 0.3), value: page)
            .padding(.top, 40)
            Spacer()
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        .overlay { if feature == .settings { WayToSettings(size: size, onOpen: onSettings).transition(AnyTransition(.blurReplace)) } }
        .overlay { if feature == .playlists { PlaylistLesson(size: size, side: side, corner: playlistsAt, onOpen: onPlaylists).transition(AnyTransition(.blurReplace)) } }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.88), value: page)
        .background { Button("Close", action: onDone).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }

    private func next() { if isLast { onDone() } else { page += 1 } }
    private func word(_ text: String) -> some View { ZStack { Text(text).fixedSize().id(text).transition(.opacity) } }
}

private struct PlaylistLesson: View {  // the real search card and the real flight, played with the song's own cover
    let size: CGSize, side: CGFloat, corner: CGPoint, onOpen: () -> Void
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum Step: Int { case empty, pasted, found, added, landed }
    @State private var step = Step.empty
    @State private var flight: CoverFlight?
    @State private var cover = CGRect.zero
    @State private var rings = 0
    private static let link = "open.spotify.com/playlist/late-drives"
    private var list: Album { Album(id: "lesson", title: "Late drives", songs: (0..<24).map { .init(id: "\($0)", title: "", durationMS: 0, isPlayable: true) }, source: .playlist) }

    var body: some View {
        let isFound = step.rawValue >= Step.found.rawValue
        ZStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .semibold))
                    ZStack(alignment: .leading) {
                        Text("Song or Spotify playlist link").opacity(step == .empty ? 0.5 : 0)
                        Text(verbatim: Self.link).opacity(step == .empty ? 0 : 1).blur(radius: step == .empty ? 6 : 0)
                    }
                    .font(.system(size: 15, weight: .medium)).lineLimit(1)
                }
                .frame(height: 24)
                if isFound {
                    FoundPlaylist(list: list, isAdded: step.rawValue >= Step.added.rawValue, artwork: now.artwork) { _ in }
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { cover = CGRect(x: $0.minX, y: $0.minY, width: 92, height: 92) }
                        .transition(AnyTransition(.blurReplace))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .frame(width: 370, alignment: .topLeading)
            .clipShape(.rect(cornerRadius: 22))
            .background { Color.clear.glass(in: .rect(cornerRadius: 22), shade: 0.42).shadow(color: .black.opacity(0.25), radius: 30, y: 12) }
            .offset(y: Flight.start)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            Button(action: onOpen) {
                Image(systemName: "music.note.list").font(.system(size: 15, weight: .semibold)).frame(width: 40, height: 40)
                    .background { Circle().fill(.white.opacity(rings > 0 ? 0.16 : 0)).animation(.easeOut(duration: 0.5), value: rings) }
                    .background { Ripple(trigger: rings) }
                    .contentShape(.circle)
            }
            .buttonStyle(Press())
            .accessibilityLabel("Playlists")
            .position(corner)
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        .overlay { if let flight { FlyingCover(flight: flight, artwork: now.artwork) { self.flight = nil; step = .landed } } }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.9), value: step)
        .task {
            do {
                repeat {
                    try await Task.sleep(for: .seconds(1.3))
                    step = .pasted
                    try await Task.sleep(for: .seconds(1.1))
                    step = .found
                    try await Task.sleep(for: .seconds(1.5))
                    step = .added
                    if reduceMotion { step = .landed } else {
                        flight = CoverFlight(list: list, from: cover, to: CGRect(x: corner.x - 8, y: corner.y - 8, width: 16, height: 16), vanishes: true)
                    }
                    try await Task.sleep(for: .seconds(6))
                    if !reduceMotion { step = .empty }
                } while !reduceMotion
            } catch {}
        }
        .task(id: step == .landed) {
            while step == .landed {
                rings += 1
                guard (try? await Task.sleep(for: .seconds(2.6))) != nil else { return }
            }
        }
    }
}

private struct WayToSettings: View {
    let size: CGSize, onOpen: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isThere = false
    @State private var rings = 0

    var body: some View {
        ZStack {
            Image(systemName: "slider.horizontal.3").font(.system(size: 110, weight: .semibold)).opacity(isThere ? 0.3 : 0).offset(y: Flight.start)
                .accessibilityHidden(true)
            Button(action: onOpen) {
                Color.clear.frame(width: 40, height: 40)
                    .background { Circle().fill(.white.opacity(rings > 0 ? 0.16 : 0)).animation(.easeOut(duration: 0.5), value: rings) }
                    .background { Ripple(trigger: rings) }
                    .contentShape(.circle)
            }
            .buttonStyle(Press())
            .allowsHitTesting(rings > 0)
            .accessibilityLabel("Settings")
            .offset(x: size.width / 2 - 34, y: 34 - size.height / 2)
            Image(systemName: "slider.horizontal.3").modifier(Flight(way: isThere ? 1 : 0, size: size)).allowsHitTesting(false).accessibilityHidden(true)
        }
        .task {
            do {
                if !reduceMotion { try await Task.sleep(for: .seconds(1.2)) }
                withAnimation(reduceMotion ? nil : .timingCurve(0.6, 0, 0.15, 1, duration: 1.4)) { isThere = true }
                try await Task.sleep(for: .seconds(1.4))
                while true {
                    rings += 1
                    try await Task.sleep(for: .seconds(2.6))
                }
            } catch {}
        }
    }
}

private struct Flight: ViewModifier, Animatable {  // from the middle of the picture to the settings button, in an arc
    static let start: CGFloat = -97
    var way: Double
    let size: CGSize
    nonisolated var animatableData: Double {
        get { way }
        set { way = newValue }
    }

    func body(content: Content) -> some View {
        content.font(.system(size: 110 - 95 * way, weight: .semibold))
            .offset(x: (size.width / 2 - 34) * way, y: Self.start + (34 - size.height / 2 - Self.start) * way * way)
    }
}
