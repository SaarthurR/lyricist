import Foundation

struct Album: Equatable, Identifiable, Codable {
    struct Entry: Equatable, Identifiable, Codable { let id, title: String, durationMS: Double, isPlayable: Bool; var artist = "" }
    let id, title: String, songs: [Entry]
    enum Source: String, Codable { case album, playlist, search }
    var source = Source.album
    var cover: URL?
    static let most = 100  // Spotify's public page names no more songs than this
    static let longest = 86_400_000.0  // a day: a number too big for a clock would crash the app
    var count: String { songs.count >= Self.most ? "First \(Self.most) songs" : songs.count == 1 ? "1 song" : "\(songs.count) songs" }
    func entry(of song: Song) -> Entry? { songs.first { $0.id == song.id } ?? songs.first { $0.title == song.title } }  // Spotify may play the same song under another ID
    var context: String? {
        switch source {
        case .album: return "spotify:album:\(id)"
        case .playlist: return "spotify:playlist:\(id)"
        case .search: return nil
        }
    }
}

enum AlbumPage {
    static func album(ofSong id: String) async -> Album? {
        guard let page = try? await get("track/\(id)"), let album = albumID(inPage: page), let songs = try? await get("embed/album/\(album)") else { return nil }
        return self.album(inPage: songs)
    }

    static func get(_ path: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://open.spotify.com/\(path)")!)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return String(decoding: data, as: UTF8.self)
    }

    static func albumID(inPage html: String) -> String? {
        html.firstMatch(of: /"music:album" content="https:\/\/open\.spotify\.com\/album\/([A-Za-z0-9]{22})"/).map { String($0.1) }
    }

    static func album(inPage html: String) -> Album? {
        struct Page: Decodable {
            struct Props: Decodable { let pageProps: PageProps }
            struct PageProps: Decodable { let state: State }
            struct State: Decodable { let data: Data }
            struct Data: Decodable { let entity: Entity }
            struct Entity: Decodable { let id, name: String, trackList: [Track], visualIdentity: Look?, coverArt: Art? }
            struct Look: Decodable { let image: [Picture]? }
            struct Art: Decodable { let sources: [Picture]? }
            struct Picture: Decodable { let url: String, maxWidth: Double? }
            struct Track: Decodable { let uri, title: String, subtitle: String?, duration: Double, isPlayable: Bool? }
            let props: Props
        }
        guard let json = html.firstMatch(of: /<script id="__NEXT_DATA__"[^>]*>(.*?)<\/script>/.dotMatchesNewlines()),
              let found = try? JSONDecoder().decode(Page.self, from: Foundation.Data(json.1.utf8)).props.pageProps.state.data.entity else { return nil }
        let songs = found.trackList.compactMap { track -> Album.Entry? in
            guard track.uri.hasPrefix("spotify:track:") else { return nil }
            return .init(id: String(track.uri.dropFirst(14)), title: track.title, durationMS: min(track.duration, Album.longest), isPlayable: track.isPlayable ?? true, artist: track.subtitle ?? "")
        }
        let pictures = [found.visualIdentity?.image, found.coverArt?.sources].compactMap { $0 }.first { !$0.isEmpty } ?? []
        return songs.isEmpty ? nil : Album(id: found.id, title: found.name, songs: songs, cover: pictures.max { ($0.maxWidth ?? 0) < ($1.maxWidth ?? 0) }.flatMap { URL(string: $0.url) })
    }
}
