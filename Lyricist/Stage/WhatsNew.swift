import SwiftUI

enum NewFeature: CaseIterable {
    case turningCover, settings

    var build: Int {
        switch self {
        case .turningCover: 27
        case .settings: 0  // not new, so only the first run shows them (newsSeen is -1 then)
        }
    }
    var title: String {
        switch self {
        case .turningCover: "The cover has a back"
        case .settings: "Make it yours"
        }
    }
    var line: Text {
        switch self {
        case .turningCover: Text("Swipe it to see the album. Click a song to play it.")
        case .settings: Text("Settings are at the top right.")
        }
    }

    static var latest: Int { allCases.map(\.build).max() ?? 0 }
    static func since(_ build: Int) -> [NewFeature] { allCases.filter { $0.build > build } }
}

struct WhatsNewView: View {
    let features: [NewFeature], size: CGSize, onSettings: () -> Void, onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    private var isLast: Bool { page == features.count - 1 }

    var body: some View {
        let feature = features[page], side = max(200, min(400, size.height * 0.46, size.width * 0.5))
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                VStack(spacing: 0) {
                    Group {
                        switch feature {
                        case .turningCover: CoverCard(side: side, mayHint: true, isLesson: true)
                        case .settings: Color.clear
                        }
                    }
                    .frame(height: side)
                    Text(feature.title).font(.system(size: 30, weight: .bold)).padding(.top, 44)
                    feature.line.font(.system(size: 16, weight: .medium)).opacity(0.7).padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .id(page)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(x: 70), removal: .offset(x: -70)).combined(with: AnyTransition(.blurReplace)))
            }
            HStack(spacing: 14) {
                if !isLast {
                    Button(action: onDone) { Text("Skip").fixedSize().padding(.horizontal, 20).frame(height: 44).quietFill(.capsule) }
                        .buttonStyle(Press())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                Button { if isLast { onDone() } else { page += 1 } } label: {
                    ZStack {
                        if isLast { Text("Back to the music").fixedSize().transition(.blurReplace) }
                        else { Text("Next").fixedSize().transition(.blurReplace) }
                    }
                    .foregroundStyle(.black).padding(.horizontal, 22).frame(height: 44).background(.white, in: .capsule)
                }
                .buttonStyle(Press(lift: 1.04))
                .keyboardShortcut(.defaultAction)
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.top, 40)
            Spacer()
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        .overlay { if feature == .settings { WayToSettings(size: size, onOpen: onSettings).transition(AnyTransition(.blurReplace)) } }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.88), value: page)
        .background { Button("Skip", action: onDone).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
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
                    .background {
                        Circle().strokeBorder(.white, lineWidth: 1.5)
                            .keyframeAnimator(initialValue: 1.0, trigger: rings) { ring, spread in
                                ring.scaleEffect(1 + spread * 1.1).opacity(0.7 * (1 - spread))
                            } keyframes: { _ in
                                MoveKeyframe(reduceMotion ? 1 : 0)
                                CubicKeyframe(1, duration: 1.4)
                            }
                    }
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
