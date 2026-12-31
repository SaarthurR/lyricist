import SwiftUI

/// Spotify-style title: cut off with "…" for a second, scrolls through once, loops back to the start, pauses again.
/// Text that fits stays where it is.
struct ScrollingTitle: View {
    let text: String, size: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fullWidth: CGFloat = 0
    @State private var shownWidth: CGFloat = 0
    @State private var scrolling = false
    @State private var offset: CGFloat = 0
    @State private var leftFade = 0.0  // 0 at the start of the title, so its first letter stays solid
    private let gap: CGFloat = 60
    private let pointsPerSecond: CGFloat = 45

    private struct Run: Equatable { let text: String, width: CGFloat, scrolls: Bool }

    private var title: some View { GrowingText(text: text, size: size, weight: .bold) }

    var body: some View {
        title
            .lineLimit(1)
            .opacity(scrolling ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { shownWidth = $0 }
            .background {
                title.fixedSize().hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { fullWidth = $0 }
            }
            .overlay(alignment: .leading) {
                if scrolling {
                    HStack(spacing: gap) { title; title }
                        .fixedSize()
                        .offset(x: offset)
                        .accessibilityHidden(true)
                }
            }
            // Letters melt away at both sides instead of being cut.
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(1 - leftFade), .black], startPoint: .leading, endPoint: .trailing).frame(width: 36)
                    Rectangle()
                    LinearGradient(colors: [.black, .black.opacity(scrolling ? 0 : 1)], startPoint: .leading, endPoint: .trailing).frame(width: 36)
                }
                .padding(.vertical, -8)
            }
            .task(id: Run(text: text, width: fullWidth, scrolls: fullWidth > shownWidth + 1 && !reduceMotion)) {
                scrolling = false
                offset = 0
                leftFade = 0
                guard fullWidth > shownWidth + 1, !reduceMotion else { return }
                let distance = fullWidth + gap
                let seconds = Double(distance / pointsPerSecond)
                do {
                    while true {
                        try await Task.sleep(for: .seconds(1))
                        scrolling = true
                        try await Task.sleep(for: .milliseconds(30))  // let the scrolling copy appear at 0 first
                        withAnimation(.linear(duration: seconds)) { offset = -distance }
                        withAnimation(.easeOut(duration: 0.4)) { leftFade = 1 }
                        try await Task.sleep(for: .seconds(seconds - 0.4))
                        withAnimation(.easeIn(duration: 0.4)) { leftFade = 0 }
                        try await Task.sleep(for: .seconds(0.4))
                        scrolling = false  // the second copy is now exactly where the first began
                        offset = 0
                    }
                } catch {}  // new song or size: the next run starts over
            }
    }
}
