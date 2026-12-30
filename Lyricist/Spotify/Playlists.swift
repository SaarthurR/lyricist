import AppKit

@MainActor @Observable
final class Playlists {
    private(set) var all: [Album] { didSet { store.set(try? JSONEncoder().encode(all), forKey: Self.key) } }
    private(set) var removed: Removed?
    struct Removed { let list: Album, place: Int }
    @ObservationIgnored private let store: UserDefaults
    private static let key = "playlists"

    init(store: UserDefaults = .standard) {
        self.store = store
        all = store.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Album].self, from: $0) } ?? []
    }

    func has(_ list: Album) -> Bool { all.contains { $0.id == list.id } }

    func add(_ list: Album) {
        guard list.source == .playlist, !has(list) else { return }
        all.insert(list, at: 0)
        removed = nil
    }

    func remove(_ list: Album) {
        guard let place = all.firstIndex(where: { $0.id == list.id }) else { return }
        removed = Removed(list: all.remove(at: place), place: place)
    }

    func undoRemove() {
        guard let removed else { return }
        self.removed = nil
        if !has(removed.list) { all.insert(removed.list, at: min(removed.place, all.count)) }
    }

    func forgetRemoved() { removed = nil }

    func refresh() async { await withTaskGroup(of: Void.self) { for list in all { $0.addTask { await self.refresh(list) } } } }

    private func refresh(_ list: Album) async {  // no answer keeps what was saved
        guard let fresh = try? await SongCatalog.playlist(list.id), fresh != list, let place = all.firstIndex(where: { $0.id == list.id }) else { return }
        all[place] = fresh
    }
}

@MainActor enum CoverStore {
    private static var kept: [URL: NSImage] = [:]
    static func known(_ url: URL?) -> NSImage? { url.flatMap { kept[$0] } }

    static func load(_ url: URL?) async -> NSImage? {
        guard let url else { return nil }
        if let found = kept[url] { return found }
        guard let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)), let image = NSImage(data: data) else { return nil }
        kept[url] = image
        return image
    }
}
