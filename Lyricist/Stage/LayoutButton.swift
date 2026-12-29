import SwiftUI

enum StageLayout: CaseIterable {
    case both, lyrics, cover, name

    init(cover: Bool, lyrics: Bool) { self = cover ? (lyrics ? .both : .cover) : lyrics ? .lyrics : .name }
    var hasCover: Bool { self == .both || self == .cover }
    var hasLyrics: Bool { self == .both || self == .lyrics }
    var title: String {
        switch self {
        case .both: "Cover and lyrics"
        case .lyrics: "Only lyrics"
        case .cover: "Only the cover"
        case .name: "Only the name"
        }
    }
}

/// A menu holds up the screen while it closes, and an animation started then is over before it is seen. This waits for the menu to be gone.
func afterMenu(_ action: @escaping @MainActor () -> Void) { RunLoop.main.perform(inModes: [.default]) { MainActor.assumeIsolated(action) } }

struct LyricsMenuItem: View {
    let now: NowPlaying
    private let look = Look()
    var body: some View {
        Button(now.lacksLyrics ? "No Lyrics for This Song" : look.showLyrics ? "Hide Lyrics" : "Show Lyrics") { afterMenu { look.showLyrics.toggle() } }
            .disabled(now.lacksLyrics)
    }
}

struct LayoutButton: View {
    @Environment(NowPlaying.self) private var now
    private let look = Look()
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let all = StageLayout.allCases, shown = StageLayout(cover: look.showCover, lyrics: look.showLyrics && !now.lacksLyrics)
        let at = all.firstIndex(of: shown) ?? 0, usable = all.filter(canShow)
        Button { pick(usable[((usable.firstIndex(of: shown) ?? 0) + 1) % usable.count]) } label: {
            LayoutPicture(layout: shown).frame(width: 40, height: 40).contentShape(.rect)
        }
        .buttonStyle(Press(lift: 1.08, rest: 0.8))
        .accessibilityLabel("Layout")
        .accessibilityValue(shown.title)
        .modifier(HoverTray(way: .down, isOpen: $isOpen) {
            VStack(spacing: 0) {
                ForEach(all, id: \.self) { layout in
                    Button { pick(layout) } label: {
                        LayoutPicture(layout: layout).frame(width: 40, height: 36).contentShape(.rect)
                    }
                    .buttonStyle(Press(rest: shown == layout ? 1 : canShow(layout) ? 0.55 : 0.2))
                    .disabled(!canShow(layout))
                    .tip(canShow(layout) ? layout.title : "No lyrics for this song", .beside)
                    .accessibilityLabel(layout.title)
                    .accessibilityAddTraits(shown == layout ? .isSelected : [])
                }
            }
            .background(alignment: .top) {
                Capsule().fill(.white.opacity(0.16)).frame(width: 34, height: 28).offset(y: 4 + 36 * Double(at))
                    .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: at)
            }
            .padding(.vertical, 5)
        })
    }

    private func canShow(_ layout: StageLayout) -> Bool { !(now.lacksLyrics && layout.hasLyrics) }
    private func pick(_ layout: StageLayout) {
        if now.lacksLyrics { look.showCover = layout.hasCover } else { look.layout = layout }  // lyrics come back with the next song that has them
    }
}

private struct LayoutPicture: View {
    let layout: StageLayout

    var body: some View {
        HStack(spacing: 3) {
            if layout.hasCover { RoundedRectangle(cornerRadius: 2.5).frame(width: 11, height: 11) }
            if layout.hasLyrics {
                VStack(alignment: .leading, spacing: 2.5) {
                    ForEach([8.0, 6, 7], id: \.self) { Capsule().frame(width: layout == .both ? $0 : $0 * 1.8, height: 2) }
                }
            }
            if layout == .name { Capsule().frame(width: 16, height: 3) }
        }
        .foregroundStyle(Color.white)
        .frame(width: 24, height: 14)
        .animation(.easeOut(duration: 0.2), value: layout)
    }
}
