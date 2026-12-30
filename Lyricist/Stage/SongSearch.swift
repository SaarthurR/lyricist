import SwiftUI

struct SearchButton: View {
    @Environment(NowPlaying.self) private var now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let activity: () -> Void, onAdd: (Album, CGRect) -> Void
    @State private var height: CGFloat = 52
    @State private var playlist: Album?

    var body: some View {
        let open = now.searching
        Bubble(open: open ? 1 : 0, height: height) {
            if open {
                SongSearch(playlist: $playlist, activity: activity, onAdd: onAdd)
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height = $0 }
                    .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.18))))
            }
        } glyph: {
            Button { if open { playlist = nil } else { now.searching = true } } label: {
                Image(systemName: open && playlist != nil ? "chevron.left" : "magnifyingglass").font(.system(size: 15, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(.white).frame(width: 40, height: 40).contentShape(.circle)
            }
            .buttonStyle(Press(lift: 1.08, rest: 0.8))
            .tip("Search (⌘F)", isOn: !open)
            .allowsHitTesting(!open || playlist != nil).accessibilityHidden(open && playlist == nil)
            .accessibilityLabel(open ? "Back to search" : "Search")
        }
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.95), value: height)
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: open)
        .animation(.easeInOut(duration: 0.25), value: playlist?.id)
        .onChange(of: open) { if !open { (height, playlist) = (52, nil) } }
    }
}

private struct Bubble<Field: View, Glyph: View>: View, Animatable {  // one number moves the glass, its edges and the magnifying glass, so the icon can never leave the bubble
    var open: Double, height: Double
    @ViewBuilder let field: Field
    @ViewBuilder let glyph: Glyph
    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { .init(open, height) }
        set { (open, height) = (newValue.first, newValue.second) }
    }

    var body: some View {
        let p = max(0, open), shape = RoundedRectangle(cornerRadius: 20 + 2 * p)
        Color.clear
            .frame(width: 40 + 330 * p, height: max(40, 40 + (height - 40) * p))
            .overlay(alignment: .topLeading) { field.opacity(min(1, max(0, (p - 0.4) / 0.5))) }
            .clipShape(shape)
            .background {
                Color.clear.glass(in: shape, shade: 0.42)
                    .shadow(color: .black.opacity(0.25), radius: 30, y: 12)
                    .opacity(min(1, p * 5))
            }
            .overlay(alignment: .topLeading) { glyph.offset(x: 6 * p, y: 6 * p) }
            .padding(.top, 14 - 6 * p).padding(.trailing, 146 - 130 * p)
    }
}

private struct SongSearch: View {
    @Binding var playlist: Album?
    let activity: () -> Void, onAdd: (Album, CGRect) -> Void
    @Environment(NowPlaying.self) private var now
    @FocusState private var focused: Bool
    @State private var text = ""
    @State private var result: Album?
    @State private var message = ""
    @State private var loading = false
    @State private var displayed = ""
    private var query: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Color.clear.frame(width: 16, height: 16)
                TextField(playlist == nil ? "Song or Spotify playlist link" : "Search this playlist", text: $text)
                    .textFieldStyle(.plain).font(.system(size: 15, weight: .medium))
                    .focused($focused).onSubmit { if displayed == query, let first = result?.songs.first(where: \.isPlayable) { play(first) } }
                if loading {
                    ProgressView().controlSize(.small).frame(width: 16, height: 16).transition(.opacity)
                }
                Button { now.searching = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 17)).frame(width: 24, height: 24)
                }
                .buttonStyle(Press(lift: 1.08, rest: 0.65)).keyboardShortcut(.cancelAction).accessibilityLabel("Close search")
            }
            if let playlist {
                FoundPlaylist(list: playlist, isAdded: now.playlists.has(playlist)) { onAdd(playlist, $0) }
                    .padding(.top, 4).padding(.bottom, 2)
                    .transition(AnyTransition(.blurReplace))
            }
            if let result, !result.songs.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(result.songs.enumerated()), id: \.offset) { _, song in SmallSongRow(song: song) { play(song) } }
                    }
                }
                .scrollIndicators(.never).frame(height: CGFloat(min(playlist == nil ? 6 : 5, result.songs.count)) * 50).id(displayed)
                .modifier(SteadyScroll())
                .disabled(displayed != query).opacity(displayed == query ? 1 : 0.55)
                .transition(.opacity)
            } else if !message.isEmpty {
                Text(message).font(.system(size: 13)).opacity(0.75).fixedSize(horizontal: false, vertical: true).padding(.vertical, 6)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14).frame(width: 370)
        .foregroundStyle(.white)
        .animation(.easeInOut(duration: 0.22), value: loading)
        .animation(.easeInOut(duration: 0.25), value: message)
        .animation(.easeInOut(duration: 0.25), value: displayed)
        .animation(.easeInOut(duration: 0.3), value: playlist?.id)
        .animation(.easeInOut(duration: 0.24), value: result?.songs.count)
        .onChange(of: text) { activity() }
        .onChange(of: playlist == nil) { if playlist == nil { (result, text, focused) = (nil, "", true) } }
        .onAppear { focused = true }
        .task(id: query) { await search() }
    }

    private func play(_ song: Album.Entry) {
        guard let result else { return }
        now.play(song, in: playlist ?? result)
        now.showsSongs = false
    }

    private func search() async {
        loading = false
        message = ""
        if let playlist {
            result = query.isEmpty ? playlist : Album(id: playlist.id, title: playlist.title, songs: playlist.songs.filter {
                $0.title.localizedStandardContains(query) || $0.artist.localizedStandardContains(query)
            }, source: .playlist)
        } else {
            guard !query.isEmpty else { result = nil; displayed = ""; return }
            do {
                if !SongCatalog.isLink(query) { try await Task.sleep(for: .milliseconds(320)) }
                loading = true
                let found = try await SongCatalog.find(query)
                if found.source == .playlist { _ = await CoverStore.load(found.cover) }
                try Task.checkCancellation()
                if found.source == .playlist {
                    playlist = found
                    text = ""
                }
                result = found
            } catch {
                guard !Task.isCancelled else { return }
                loading = false
                result = nil
                activity()
                message = switch (error as? URLError)?.code {
                case .badURL: "Only playlist links work here."
                case .cannotParseResponse: "This playlist is private or gone. Make it public in Spotify, then paste the link again."
                default: "Can’t search right now. Try again later."
                }
                return
            }
        }
        loading = false
        displayed = query
        activity()
        message = result?.songs.isEmpty == true ? "No matching songs" : ""
    }
}

struct FoundPlaylist: View {
    let list: Album, isAdded: Bool
    var artwork: NSImage?
    let add: (CGRect) -> Void
    @State private var frame = CGRect.zero

    var body: some View {
        HStack(spacing: 14) {
            PlaylistCover(list: list, artwork: artwork).frame(width: 92, height: 92).clipShape(.rect(cornerRadius: 9))
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame = $0 }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: list.title).font(.system(size: 17, weight: .bold)).lineLimit(2)
                Text(list.count).font(.system(size: 12, weight: .medium)).opacity(0.6)
                Spacer(minLength: 0)
                AddButton(isAdded: isAdded) { add(frame) }
            }
            .frame(height: 92)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
    }
}

private struct AddButton: View {
    let isAdded: Bool, action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) { Face(done: isAdded ? 1 : 0) }
            .buttonStyle(Press(lift: isAdded ? 1 : 1.04))
            .allowsHitTesting(!isAdded)
            .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.86), value: isAdded)
            .accessibilityLabel(isAdded ? "Added" : "Add to Lyricist")
    }

    private struct Face: View, Animatable {  // bubble, color and both texts on one number, never a hard swap
        var done: Double
        nonisolated var animatableData: Double {
            get { done }
            set { done = newValue }
        }

        var body: some View {
            let p = min(1, max(0, done))
            ZStack {
                Text("Add to Lyricist").fixedSize().foregroundStyle(.black).blur(radius: 3 * p).opacity(max(0, 1 - p / 0.45))
                HStack(spacing: 5) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)); Text("Added") }
                    .fixedSize().foregroundStyle(.white).blur(radius: 3 * (1 - p)).opacity(max(0, (p - 0.45) / 0.55))
            }
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 128 - 42 * done, height: 30)
            .background(.white.opacity(1 - 0.86 * p), in: .capsule)
            .contentShape(.capsule)
        }
    }
}

struct SmallSongRow: View {
    let song: Album.Entry
    var isCurrent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: song.title).font(.system(size: 15, weight: isCurrent ? .bold : .semibold))
                    if !song.artist.isEmpty { Text(verbatim: song.artist).font(.system(size: 12)).opacity(0.68) }
                }.lineLimit(1)
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 11, weight: .semibold)).accessibilityHidden(true).transition(.opacity)
                } else if song.durationMS > 0 {
                    Text(verbatim: Duration.milliseconds(song.durationMS).formatted(.time(pattern: .minuteSecond)))
                        .font(.system(size: 12)).monospacedDigit().opacity(0.6)
                }
            }.padding(.horizontal, 4).frame(height: 50).contentShape(.rect)
        }
        .buttonStyle(Press(lift: 1.015, rest: isCurrent ? 1 : 0.8))
        .disabled(!song.isPlayable).opacity(song.isPlayable ? 1 : 0.4)
        .tip("Unavailable on Spotify", isOn: !song.isPlayable)
        .animation(.easeOut(duration: 0.3), value: isCurrent)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
