import SwiftUI

enum Outside {
    case coffee, star, issue

    @MainActor func open() {
        let info = Bundle.main.infoDictionary, repo = "https://github.com/SaarthurR/lyricist"
        var url = URL(string: self == .coffee ? "https://ko-fi.com/saarthr" : self == .star ? repo : repo + "/issues/new")!
        if self == .issue {
            let app = "Lyricist \(info?["CFBundleShortVersionString"] ?? "") (\(info?["CFBundleVersion"] ?? "")), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"
            url.append(queryItems: [.init(name: "body", value: "What happened:\n\n\nWhat you expected:\n\n\n\(app)")])
        }
        if self == .star { UserDefaults.standard.set(true, forKey: "starAsked") }
        NSWorkspace.shared.open(url)
    }
}

struct StarNote: View {  // asks once, ever: half a minute into the 20th song
    let mayShow: Bool
    @Environment(NowPlaying.self) private var now
    @AppStorage("songsHeard") private var songsHeard = 0
    @AppStorage("starAsked") private var wasAsked = false
    @State private var isShown = false
    @State private var isFree = false  // mayShow as it is now: the task below keeps the one it started with
    @State private var isLit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isShown {
                Button { Outside.star.open(); isShown = false } label: {
                    HStack(spacing: 9) {
                        Image(systemName: isLit ? "star.fill" : "star").contentTransition(.symbolEffect(.replace)).font(.system(size: 13, weight: .semibold))
                        Text("Enjoying Lyricist?").opacity(0.7)
                        Text("Star it on GitHub").underline(pattern: .solid, color: .white.opacity(0.45))
                    }
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white).fixedSize()
                    .padding(.horizontal, 16).frame(height: 36)
                    .glass(in: .capsule, shade: 0.4)
                    .contentShape(.capsule)
                }
                .buttonStyle(Press(lift: 1.03))
                .padding(.top, 16)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -14)))
                .task {
                    guard (try? await Task.sleep(for: .seconds(0.9))) != nil else { return }
                    withAnimation { isLit = true }
                }
            }
        }
        .animation(.spring(response: 0.7, dampingFraction: 0.9), value: isShown)
        .onChange(of: mayShow, initial: true) { isFree = mayShow; if !mayShow { isShown = false } }
        .task(id: now.song?.id) {
            isShown = false
            guard !wasAsked, now.song != nil, (try? await Task.sleep(for: .seconds(30))) != nil else { return }
            songsHeard += 1
            guard songsHeard >= 20, isFree, now.isPlaying, NSApp.isActive else { return }
            (isShown, wasAsked) = (true, true)
            guard (try? await Task.sleep(for: .seconds(15))) != nil else { return }
            isShown = false
        }
    }
}
