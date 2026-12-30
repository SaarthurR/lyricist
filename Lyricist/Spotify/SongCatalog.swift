import Foundation

enum SongCatalog {
    static func playlist(_ id: String) async throws -> Album {
        guard var found = AlbumPage.album(inPage: try await AlbumPage.get("embed/playlist/\(id)")), found.id == id else { throw URLError(.cannotParseResponse) }
        found.source = .playlist
        return found
    }

    static func isLink(_ text: String) -> Bool { text.contains("://") || text.hasPrefix("spotify:") || text.hasPrefix("open.spotify.com") }

    struct Found { let list: Album; var albums: [AlbumHit] = [] }

    static func find(_ query: String) async throws -> Found {
        if let match = query.wholeMatch(of: /(?:(?:https?:\/\/)?open\.spotify\.com\/(?:intl-[\w-]+\/)?playlist\/|spotify:playlist:)([a-zA-Z0-9]{22})(?:\?.*)?/) {
            return Found(list: try await playlist(String(match.1)))
        }
        guard !isLink(query) else { throw URLError(.badURL) }
        async let named = StatsAnswer(query)
        async let meant = AppleSong.search(query)
        let records = Task { await DeezerAlbum.search(query) }
        let exact = try await named
        async let record = DeezerAlbum.pick(from: await records.value, for: query)?.hit(known: exact.albums)
        let hits = await meant
        let others = moreNames(for: query, hits: hits)
        let more = await withTaskGroup(of: StatsAnswer?.self) { group in
            for name in others { group.addTask { try? await StatsAnswer(name) } }
            return await group.reduce(into: [StatsAnswer]()) { if let found = $1 { $0.append(found) } }
        }
        try Task.checkCancellation()
        return results(query, exact: exact, hits: hits, more: more, record: await record)
    }

    static func moreNames(for query: String, hits: [AppleSong]) -> [String] {
        var seen: Set = [TextSimilarity.coreTitle(query)]
        let songs = hits.map(\.core).filter { seen.insert($0).inserted }.prefix(3), albums = hits.compactMap(\.albumName).filter { seen.insert($0).inserted }.prefix(2)
        return Array(songs) + albums
    }

    static func results(_ query: String, exact: StatsAnswer, hits: [AppleSong] = [], more: [StatsAnswer] = [], record: AlbumHit? = nil) -> Found {
        let tracks = (exact.tracks + more.flatMap(\.tracks)).filter { $0.spotifyID != nil }
        let best = hits.compactMap { hit -> StatsAnswer.Track? in
            let same = tracks.filter { TextSimilarity.titlesMatch(hit.trackName, $0.name) && hit.isBy($0.artists) }
            return same.first { track in track.albums?.contains { TextSimilarity.coreTitle($0.name) == hit.albumName } == true } ?? same.first
        }
        var seen = Set<String>(), versions = Set<String>()
        let songs = (best + exact.tracks).compactMap { track -> Album.Entry? in
            guard let id = track.spotifyID, seen.insert(id).inserted else { return nil }
            let artist = track.artists.map(\.name).joined(separator: ", ")
            let length = min(track.durationMs ?? 0, Album.longest)
            guard versions.insert("\(artist.lowercased())\n\(track.name.lowercased())\n\(Int(length / 1000))").inserted else { return nil }
            return Album.Entry(id: id, title: track.name, durationMS: length, isPlayable: true, artist: artist)
        }

        let known = (exact.albums + more.flatMap(\.albums)).filter { $0.type != "single" }.sorted { ($0.spotifyPopularity ?? 0) > ($1.spotifyPopularity ?? 0) }
        func albums(_ name: String, by hit: AppleSong?) -> [AlbumHit] {
            known.filter { TextSimilarity.coreTitle($0.name) == name && hit?.isBy($0.artists) != false }.compactMap { album in
                let song = tracks.first { track in
                    track.albums?.contains { TextSimilarity.coreTitle($0.name) == name } == true && track.artists.contains { artist in album.artists.contains { $0.name == artist.name } }
                }
                guard let page = album.spotifyID.map(AlbumHit.Page.album) ?? song?.spotifyID.map(AlbumHit.Page.ofSong) else { return nil }
                return AlbumHit(page: page, title: album.name, artist: album.artists.map(\.name).joined(separator: ", "), cover: album.image.flatMap { URL(string: $0.replacing("ab67616d0000b273", with: "ab67616d00001e02")) })  // 300 pixels instead of 640
            }
        }
        let wanted = TextSimilarity.coreTitle(query)
        var pages = Set<AlbumHit.Page>()
        let first = record.map { [$0] } ?? Array(albums(wanted, by: nil).prefix(1)), taken = [wanted, record.map { TextSimilarity.coreTitle($0.title) }]
        let found = first + hits.compactMap { hit in hit.albumName.flatMap { taken.contains($0) ? nil : albums($0, by: hit).first } }
        return Found(list: Album(id: "", title: "", songs: songs, source: .search), albums: Array(found.filter { pages.insert($0.page).inserted }.prefix(2)))
    }

    static func album(_ hit: AlbumHit) async -> Album? {
        switch hit.page {
        case .album(let id): return (try? await AlbumPage.get("embed/album/\(id)")).flatMap(AlbumPage.album)
        case .ofSong(let id): return await AlbumPage.album(ofSong: id)
        }
    }
}

struct AlbumHit: Equatable, Identifiable {
    enum Page: Hashable { case album(String), ofSong(String) }  // stats.fm lacks the Spotify ID of some albums, but any of its songs leads there
    let page: Page, title, artist: String, cover: URL?
    var id: Page { page }
}

struct StatsAnswer: Decodable {
    struct Artist: Decodable { let name: String }
    struct IDs: Decodable { let spotify: [String]? }
    struct Name: Decodable { let name: String }
    struct Track: Decodable {
        let name: String, artists: [Artist], albums: [Name]?, durationMs: Double?, externalIds: IDs?
        var spotifyID: String? { externalIds?.valid }
    }
    struct Record: Decodable {
        let name: String, artists: [Artist], image: String?, type: String?, spotifyPopularity: Double?, externalIds: IDs?
        var spotifyID: String? { externalIds?.valid }
    }
    private struct Answer: Decodable {
        struct Items: Decodable { let tracks: [Track]?, albums: [Record]? }
        let items: Items
    }
    let tracks: [Track], albums: [Record]

    init(from decoder: Decoder) throws {
        let items = try Answer(from: decoder).items
        (tracks, albums) = (items.tracks ?? [], items.albums ?? [])
    }

    init(_ query: String) async throws {
        var url = URLComponents(string: "https://api.stats.fm/api/v1/search")!
        url.queryItems = [.init(name: "query", value: query), .init(name: "type", value: "track,album"), .init(name: "limit", value: "15")]
        let (data, response) = try await URLSession.shared.data(from: url.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        self = try JSONDecoder().decode(Self.self, from: data)
    }
}

extension StatsAnswer.IDs {
    var valid: String? { spotify?.first { $0.wholeMatch(of: /[a-zA-Z0-9]{22}/) != nil } }
}

struct AppleSong: Decodable {  // Apple's search forgives spelling and knows song and artist together, stats.fm wants the exact name
    let trackName, artistName: String, collectionName: String?
    var core: String { TextSimilarity.coreTitle(trackName.components(separatedBy: " - ")[0]) }
    var albumName: String? {
        if let film = trackName.firstMatch(of: /\(From "([^"]+)"\)/) { return TextSimilarity.coreTitle(String(film.1)) }
        return collectionName.flatMap { $0.hasSuffix(" - Single") ? nil : TextSimilarity.coreTitle($0) }
    }

    func isBy(_ artists: [StatsAnswer.Artist]) -> Bool { artists.contains { $0.name == "Various Artists" || TextSimilarity.namesMatch(artistName, $0.name) } }

    static func search(_ query: String) async -> [AppleSong] {
        struct Answer: Decodable { let results: [AppleSong] }
        var url = URLComponents(string: "https://itunes.apple.com/search")!
        url.queryItems = [.init(name: "entity", value: "song"), .init(name: "limit", value: "8"), .init(name: "term", value: query)]
        guard let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url.url!, timeoutInterval: 2.5)) else { return [] }
        return (try? JSONDecoder().decode(Answer.self, from: data).results) ?? []
    }
}

struct DeezerAlbum: Decodable {  // stats.fm buries an album called like many songs: Deezer knows which one is meant, and one of its songs leads to Spotify's page
    struct Artist: Decodable { let name: String }
    let id: Int, title: String, artist: Artist, cover_big: String?, record_type: String?

    static func search(_ query: String) async -> [DeezerAlbum] { await get("search/album", ["limit": "10", "q": query.replacing(/(?i)\s+album$/, with: "")]) ?? [] }

    static func pick(from albums: [DeezerAlbum], for query: String) -> DeezerAlbum? {
        let real = albums.filter { $0.record_type == "album" }
        return real.first { $0.isMeant(by: query, spelling: 1) } ?? real.first { $0.isMeant(by: query, spelling: 0.8) }
    }

    func hit(known: [StatsAnswer.Record]) async -> AlbumHit? {
        if let direct = hit(among: known) { return direct }
        struct Row: Decodable { let title: String }
        guard let rows: [Row] = await Self.get("album/\(id)/tracks", ["limit": "50"]) else { return nil }
        return await withTaskGroup(of: AlbumHit?.self) { group in
            for name in Self.tellingNames(rows.map(\.title)) { group.addTask { (try? await StatsAnswer(name)).flatMap { hit(in: $0) } } }
            for await case let hit? in group { group.cancelAll(); return hit }
            return nil
        }
    }

    static func tellingNames(_ songs: [String]) -> Set<String> {  // long names have few namesakes; with and without "(feat. X)", because stats.fm lacks the Spotify ID of many songs
        Set([songs, songs.map(TextSimilarity.coreTitle)].flatMap { $0.sorted { $0.count > $1.count }.prefix(4) })
    }

    func isMeant(by query: String, spelling: Double) -> Bool {  // "nitrous", "nitrous don toliver", "nitrous album", "astrowrld"
        func words(_ text: String) -> [String] { text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        func all(_ some: [String], in others: [String]) -> Bool { some.allSatisfy { word in others.contains { $0 == word || TextSimilarity.editSimilarity($0, word) >= spelling } } }
        let asked = words(query), name = words(TextSimilarity.coreTitle(title))
        return !name.isEmpty && all(name, in: asked) && all(asked, in: name + words(artist.name) + ["album", "by"])
    }

    func hit(among known: [StatsAnswer.Record]) -> AlbumHit? {
        let name = TextSimilarity.coreTitle(title)
        return known.first { $0.spotifyID != nil && $0.type != "single" && isBy($0.artists) && TextSimilarity.coreTitle($0.name) == name }?.spotifyID.map { hit(at: .album($0)) }
    }

    func hit(in answer: StatsAnswer) -> AlbumHit? {
        let name = TextSimilarity.coreTitle(title)
        let song = answer.tracks.first { track in
            track.spotifyID != nil && isBy(track.artists) && track.albums?.contains { TextSimilarity.coreTitle($0.name) == name } == true
        }
        return song?.spotifyID.map { hit(at: .ofSong($0)) }
    }

    private func isBy(_ artists: [StatsAnswer.Artist]) -> Bool { artists.contains { TextSimilarity.namesMatch(artist.name, $0.name) } }
    private func hit(at page: AlbumHit.Page) -> AlbumHit { AlbumHit(page: page, title: title, artist: artist.name, cover: cover_big.flatMap(URL.init)) }

    private struct Answer<Row: Decodable>: Decodable { let data: [Row] }

    private static func get<Row: Decodable>(_ path: String, _ items: [String: String]) async -> [Row]? {
        var url = URLComponents(string: "https://api.deezer.com/\(path)")!
        url.queryItems = items.map { .init(name: $0, value: $1) }
        guard let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url.url!, timeoutInterval: 2.5)) else { return nil }
        return try? JSONDecoder().decode(Answer<Row>.self, from: data).data
    }
}
