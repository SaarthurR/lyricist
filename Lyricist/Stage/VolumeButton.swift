import SwiftUI

struct VolumeButton: View {
    @Environment(NowPlaying.self) private var now
    @Binding var isOpen: Bool
    @State private var isOverSlider = false
    @State private var isDragging = false
    private static let length = 96.0

    var body: some View {
        Button { now.toggleMute() } label: {
            Image(systemName: now.volume == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: now.volume)
                .font(.system(size: 15, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 40, height: 40)
                .contentShape(.rect)
        }
        .buttonStyle(Press(lift: 1.08, rest: 0.8))
        .modifier(HoverTray(way: .up, isOpen: $isOpen, isHeld: isDragging) { slider })
        .accessibilityElement()
        .accessibilityLabel("Volume")
        .accessibilityValue("\(Int((now.volume * 100).rounded())) percent")
        .accessibilityAdjustableAction { now.setVolume(now.volume + ($0 == .increment ? 0.1 : -0.1)) }
        .accessibilityAction { now.toggleMute() }
    }

    private var slider: some View {
        ZStack(alignment: .bottom) {
            Capsule().fill(.white.opacity(0.2))
            Capsule().fill(.white.opacity(0.9)).frame(height: Self.length * now.volume)
        }
        .frame(width: isOverSlider || isDragging ? 6 : 4, height: Self.length)
        .clipShape(.capsule)
        .animation(.easeOut(duration: 0.15), value: isOverSlider || isDragging)
        .frame(width: 32, height: Self.length + 28)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { isDragging = true; now.setVolume(1 - ($0.location.y - 14) / Self.length) }
                .onEnded { _ in isDragging = false }
        )
        .onHover { isOverSlider = $0 }
    }
}

struct ShuffleButton: View {
    @Environment(NowPlaying.self) private var now

    var body: some View {
        Button { now.toggleShuffle() } label: {
            Image(systemName: "shuffle")
                .font(.system(size: 15, weight: .semibold))
                .overlay(alignment: .bottom) { Circle().frame(width: 4, height: 4).offset(y: 8).opacity(now.isShuffling ? 1 : 0) }
                .frame(width: 40, height: 40)
                .contentShape(.rect)
        }
        .buttonStyle(Press(lift: 1.08, rest: now.isShuffling ? 1 : 0.5))
        .animation(.easeOut(duration: 0.2), value: now.isShuffling)
        .tip(now.isShuffling ? "Shuffle is on" : "Shuffle")
        .accessibilityLabel("Shuffle")
        .accessibilityAddTraits(now.isShuffling ? .isSelected : [])
    }
}
