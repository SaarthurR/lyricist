import SwiftUI

enum NewFeature: CaseIterable {
    case turningCover, smallWindow

    var build: Int {
        switch self {
        case .turningCover, .smallWindow: 27
        }
    }
    var title: String {
        switch self {
        case .turningCover: "The cover has a back"
        case .smallWindow: "Lyrics above your other apps"
        }
    }
    var line: Text {
        switch self {
        case .turningCover: Text("Swipe it to see the album. Click a song to play it.")
        case .smallWindow: Text("Click \(Image(systemName: "pip.enter")) in the corner, or press M.")
        }
    }

    static var latest: Int { allCases.map(\.build).max() ?? 0 }
    static func since(_ build: Int) -> [NewFeature] { allCases.filter { $0.build > build } }
}

struct WhatsNewView: View {
    let features: [NewFeature], size: CGSize, onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    private var isLast: Bool { page == features.count - 1 }

    var body: some View {
        let feature = features[page], side = max(200, min(400, size.height * 0.46, size.width * 0.5))
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                VStack(spacing: 0) {
                    picture(feature, side: side).frame(height: side)
                    Text(feature.title).font(.system(size: 30, weight: .bold)).padding(.top, 44)
                    feature.line.font(.system(size: 16, weight: .medium)).opacity(0.7).padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .id(page)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(x: 70), removal: .offset(x: -70)).combined(with: AnyTransition(.blurReplace)))
            }
            HStack(spacing: 14) {
                if !isLast {
                    Button(action: onDone) { Text("Skip").padding(.horizontal, 20).frame(height: 44).quietFill(.capsule) }
                        .buttonStyle(Press())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                Button { isLast ? onDone() : (page += 1) } label: {
                    ZStack {
                        if isLast { Text("Back to the music").fixedSize().transition(.blurReplace) } else { Text("Next").fixedSize().transition(.blurReplace) }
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
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.88), value: page)
        .background { Button("Skip", action: onDone).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }

    @ViewBuilder private func picture(_ feature: NewFeature, side: CGFloat) -> some View {
        switch feature {
        case .turningCover: CoverCard(side: side, mayHint: true, isLesson: true)
        case .smallWindow: SmallView().shadow(color: .black.opacity(0.35), radius: 24, y: 12).allowsHitTesting(false).offset(y: side * 0.2)
        }
    }
}
