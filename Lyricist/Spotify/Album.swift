import Foundation

struct Album: Equatable {
    struct Entry: Equatable, Identifiable { let id, title: String, durationMS: Double, isPlayable: Bool }
    let id, title: String, songs: [Entry]
}

enum AlbumPage {
    static func album(ofSong id: String) async -> Album? {
        guard let page = try? await get("track/\(id)"), let album = albumID(inPage: page), let songs = try? await get("embed/album/\(album)") else { return nil }
        return self.album(inPage: songs)
    }

    private static func get(_ path: String) async throws -> String {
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
            struct Entity: Decodable { let id, name: String, trackList: [Track] }
            struct Track: Decodable { let uri, title: String, duration: Double, isPlayable: Bool? }
            let props: Props
        }
        guard let json = html.firstMatch(of: /<script id="__NEXT_DATA__"[^>]*>(.*?)<\/script>/.dotMatchesNewlines()),
              let found = try? JSONDecoder().decode(Page.self, from: Foundation.Data(json.1.utf8)).props.pageProps.state.data.entity else { return nil }
        let songs = found.trackList.compactMap { track -> Album.Entry? in
            guard track.uri.hasPrefix("spotify:track:") else { return nil }
            return .init(id: String(track.uri.dropFirst(14)), title: track.title, durationMS: track.duration, isPlayable: track.isPlayable ?? true)
        }
        return songs.isEmpty ? nil : Album(id: found.id, title: found.name, songs: songs)
    }
}
