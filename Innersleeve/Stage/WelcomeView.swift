import SwiftUI

/// First run, and any time there is nothing to show. The steps are sung like lyrics: the next thing to do is the lit line.
struct WelcomeView: View {
    @Environment(NowPlaying.self) private var now
    let size: CGSize
    let colors: [Color]
    private let look = Look()

    private let steps = ["Open Spotify", "Connect it", "Light up the edges", "Press play"]
    private var step: Int {
        switch now.link {
        case .notInstalled, .notRunning: 0
        case .unasked, .denied: 1
        case .ready: look.glowAsked ? 3 : 2
        }
    }

    var body: some View {
        let scale = min(1, max(0.55, size.width / 1470))
        let row = 124 * scale
        ZStack(alignment: .leading) {
            ForEach(steps.indices, id: \.self) { i in
                Text(steps[i])
                    .font(.system(size: 64 * scale, weight: .bold))
                    .opacity(i == step ? 1 : 0.3)
                    .blur(radius: i == step ? 0 : CGFloat(abs(i - step)) * 1.5)
                    // Lines after the lit one make room for its button.
                    .offset(y: CGFloat(i - step) * row + (i > step ? 76 : 0) - 40)
                    .accessibilityHidden(i != step)
            }
            buttons.offset(y: 44 * scale + 12)
        }
        .frame(width: size.width * 0.56, height: size.height, alignment: .leading)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.05), .init(color: .black, location: 0.35),
                                     .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        .frame(width: size.width, height: size.height)
        .animation(.spring(response: 0.7, dampingFraction: 0.86), value: step)
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 18) {
            switch now.link {
            case .notInstalled:
                action("Get Spotify") { NSWorkspace.shared.open(URL(string: "https://www.spotify.com/download/mac/")!) }
            case .notRunning:
                action("Open Spotify") { SpotifyPlayer.launch() }
            case .unasked:
                action("Allow access") { now.connect() }
            case .denied:
                action("Turn on in System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                }
            case .ready where !look.glowAsked:
                action("Let the glow hear the music") { look.glowOn = true; look.glowAsked = true }
                Button("Not now") { look.glowAsked = true }.buttonStyle(.plain).opacity(0.7)
            case .ready:
                action("Play") { now.togglePlayback() }
            }
        }
        .font(.system(size: 15, weight: .semibold))
        .id(step)
        .transition(.opacity)
    }

    private func action(_ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(name).foregroundStyle(.black).padding(.horizontal, 20).frame(height: 44).background(.white, in: .capsule)
        }
        .buttonStyle(Press())
        .keyboardShortcut(.defaultAction)
    }
}
