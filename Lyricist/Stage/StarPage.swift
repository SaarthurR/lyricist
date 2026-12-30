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
        if self != .issue { UserDefaults.standard.set(true, forKey: self == .star ? "starAsked" : "coffeeAsked") }
        NSWorkspace.shared.open(url)
    }
}

enum StarAsks {  // three times at most: after 6 minutes of music, then the 8th time the app is opened after a no, then the 25th after another
    private static let openings = [0, 8, 25]
    private static var store: UserDefaults { .standard }
    static var isOver: Bool { store.bool(forKey: "starAsked") }  // Star was clicked, here or in the settings, or the last no

    static func countOpening() { if store.integer(forKey: "starNos") > 0 { store.set(store.integer(forKey: "starOpenings") + 1, forKey: "starOpenings") } }

    static func isTime(heardNow: Int, isNewSong: Bool) -> Bool {  // as a song starts, or in the middle of a very long one
        let nos = store.integer(forKey: "starNos")
        guard !isOver, nos < openings.count, store.integer(forKey: "starOpenings") >= openings[nos] else { return false }
        let heard = nos == 0 ? store.integer(forKey: "secondsHeard") : heardNow
        return heard >= (isNewSong ? (nos == 0 ? 360 : 60) : 600)
    }

    static func asked() {  // a no until Star is clicked: quitting on the page is one too
        let nos = store.integer(forKey: "starNos") + 1
        store.set(nos, forKey: "starNos")
        store.set(0, forKey: "starOpenings")
        if nos >= openings.count { store.set(true, forKey: "starAsked") }
    }
}

enum CoffeeAsks {  // twice at most, after 2 and after 10 hours of music, and never before the star
    private static let hours = [2, 10]
    private static var store: UserDefaults { .standard }
    static var isOver: Bool { store.bool(forKey: "coffeeAsked") }  // the button was clicked, here or in the settings, or the last no

    static func isTime(isNewSong: Bool) -> Bool {
        let nos = store.integer(forKey: "coffeeNos")
        guard isNewSong, !isOver, nos < hours.count, StarAsks.isOver || store.integer(forKey: "starNos") > 0 else { return false }
        return store.integer(forKey: "secondsHeard") >= hours[nos] * 3600
    }

    static func asked() {
        let nos = store.integer(forKey: "coffeeNos") + 1
        store.set(nos, forKey: "coffeeNos")
        if nos >= hours.count { store.set(true, forKey: "coffeeAsked") }
    }
}

enum Ask { case star, coffee }

struct AskClock: View {
    let mayAsk: Bool, onAsk: (Ask) -> Void
    @Environment(NowPlaying.self) private var now
    @State private var isFree = false  // mayAsk as it is now: the task below keeps the one it started with
    @State private var lastSong: String?
    @State private var heardNow = 0  // since the app was opened
    @State private var hasAsked = false  // one page a day is enough, whichever it is

    var body: some View {
        Color.clear
            .onChange(of: mayAsk, initial: true) { isFree = mayAsk }
            .task(id: now.isPlaying) {
                let store = UserDefaults.standard
                while now.isPlaying, !hasAsked, !(StarAsks.isOver && CoffeeAsks.isOver), (try? await Task.sleep(for: .seconds(1))) != nil {
                    let isNewSong = lastSong != nil && lastSong != now.song?.id
                    heardNow += 1
                    lastSong = now.song?.id
                    store.set(store.integer(forKey: "secondsHeard") + 1, forKey: "secondsHeard")
                    guard isFree, NSApp.isActive else { continue }
                    if StarAsks.isTime(heardNow: heardNow, isNewSong: isNewSong) {
                        StarAsks.asked()
                        (hasAsked, isFree) = (true, false)
                        onAsk(.star)
                    } else if CoffeeAsks.isTime(isNewSong: isNewSong) {
                        CoffeeAsks.asked()
                        (hasAsked, isFree) = (true, false)
                        onAsk(.coffee)
                    }
                }
            }
    }
}

struct AskPage: View {
    let ask: Ask, size: CGSize, onDone: () -> Void

    var body: some View {
        let isStar = ask == .star
        VStack(spacing: 0) {
            Spacer()
            Group { if isStar { SungSymbol(name: "star") } else { SungSymbol(name: "cup.and.saucer", rises: true) } }
                .frame(height: max(200, min(400, size.height * 0.46, size.width * 0.5)))
            Text(isStar ? "Enjoying Lyricist?" : "Lyricist is free").font(.system(size: 30, weight: .bold)).padding(.top, 44)
            Text(isStar ? "A star on GitHub helps others find it." : "A coffee helps me keep making it better.").font(.system(size: 16, weight: .medium)).opacity(0.7).padding(.top, 10)
            Button { (isStar ? Outside.star : .coffee).open(); onDone() } label: {
                Text(isStar ? "Star on GitHub" : "Buy me a coffee").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.black).padding(.horizontal, 22).frame(height: 44).background(.white, in: .capsule)
            }
            .buttonStyle(Press(lift: 1.04))
            .padding(.top, 40)
            Button(action: onDone) {
                Text("Back to the music").font(.system(size: 13, weight: .medium)).padding(.horizontal, 16).frame(height: 36).contentShape(.rect)
            }
            .buttonStyle(Press(rest: 0.6))
            .keyboardShortcut(.defaultAction)  // Return never opens a browser
            .padding(.top, 8)
            Spacer()
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        .background { Button("Back to the music", action: onDone).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }
}

private struct SungSymbol: View {  // fills from left to right, like a word being sung, or from below, like a cup
    let name: String
    var rises = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSung = false

    var body: some View {
        let width: CGFloat = 170
        ZStack {
            Image(systemName: name).opacity(0.35)
            Image(systemName: name + ".fill")
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: rises ? .bottom : .leading, endPoint: rises ? .top : .trailing)
                        .frame(width: width * 1.45, height: width * 1.45)
                        .offset(x: rises ? 0 : isSung ? width * 0.225 : width * -1.225, y: !rises ? 0 : isSung ? width * -0.225 : width * 1.225)
                }
                .shadow(color: .white.opacity(isSung ? 0.35 : 0), radius: 34)
        }
        .font(.system(size: 110, weight: .semibold))
        .fixedSize()
        .accessibilityHidden(true)
        .task {
            if !reduceMotion, (try? await Task.sleep(for: .seconds(0.9))) == nil { return }
            withAnimation(reduceMotion ? nil : .timingCurve(0.45, 0, 0.3, 1, duration: 1.6)) { isSung = true }
        }
    }
}
