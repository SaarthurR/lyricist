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

struct LayoutButton: View {
    private let look = Look()
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let all = StageLayout.allCases, at = all.firstIndex(of: look.layout) ?? 0
        Button { look.layout = all[(at + 1) % all.count] } label: {
            LayoutPicture(layout: look.layout).frame(width: 40, height: 40).contentShape(.rect)
        }
        .buttonStyle(Press(lift: 1.08, rest: 0.8))
        .accessibilityLabel("Layout")
        .accessibilityValue(look.layout.title)
        .modifier(HoverTray(way: .down, isOpen: $isOpen) {
            VStack(spacing: 0) {
                ForEach(all, id: \.self) { layout in
                    Button { look.layout = layout } label: {
                        LayoutPicture(layout: layout).frame(width: 40, height: 36).contentShape(.rect)
                    }
                    .buttonStyle(Press(rest: look.layout == layout ? 1 : 0.55))
                    .tip(layout.title, .beside)
                    .accessibilityLabel(layout.title)
                    .accessibilityAddTraits(look.layout == layout ? .isSelected : [])
                }
            }
            .background(alignment: .top) {
                Capsule().fill(.white.opacity(0.16)).frame(width: 34, height: 28).offset(y: 4 + 36 * Double(at))
                    .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: at)
            }
            .padding(.vertical, 5)
        })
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
