import Foundation

enum SongCatalog {
    static func playlist(_ id: String) async throws -> Album {
        guard var found = AlbumPage.album(inPage: try await AlbumPage.get("embed/playlist/\(id)")) else { throw URLError(.cannotParseResponse) }
        found.source = .playlist
        return found
    }

    static func isLink(_ text: String) -> Bool { text.contains("://") || text.hasPrefix("spotify:") || text.hasPrefix("open.spotify.com") }

    static func find(_ query: String) async throws -> Album {
        if let match = query.wholeMatch(of: /(?:(?:https?:\/\/)?open\.spotify\.com\/(?:intl-[\w-]+\/)?playlist\/|spotify:playlist:)([a-zA-Z0-9]{22})(?:\?.*)?/) {
            return try await playlist(String(match.1))
        }
        guard !isLink(query) else { throw URLError(.badURL) }
        var url = URLComponents(string: "https://api.stats.fm/api/v1/search")!
        url.queryItems = [.init(name: "query", value: query), .init(name: "type", value: "track"), .init(name: "limit", value: "15")]
        let (data, response) = try await URLSession.shared.data(from: url.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try results(data)
    }

    static func results(_ data: Data) throws -> Album {
        struct Answer: Decodable {
            struct Items: Decodable { let tracks: [Track] }
            struct Track: Decodable {
                struct Artist: Decodable { let name: String }
                struct IDs: Decodable { let spotify: [String]? }
                let name: String, artists: [Artist], durationMs: Double?, externalIds: IDs?
            }
            let items: Items
        }
        let tracks = try JSONDecoder().decode(Answer.self, from: data).items.tracks
        var seen = Set<String>(), versions = Set<String>()
        let songs = tracks.compactMap { track -> Album.Entry? in
            guard let id = track.externalIds?.spotify?.first, id.wholeMatch(of: /[a-zA-Z0-9]{22}/) != nil,
                  seen.insert(id).inserted else { return nil }
            let artist = track.artists.map(\.name).joined(separator: ", ")
            guard versions.insert("\(artist.lowercased())\n\(track.name.lowercased())\n\(Int((track.durationMs ?? 0) / 1000))").inserted else { return nil }
            return Album.Entry(id: id, title: track.name, durationMS: track.durationMs ?? 0, isPlayable: true,
                               artist: artist)
        }
        return Album(id: "", title: "", songs: songs, source: .search)
    }
}
