import Foundation

/// Some albums have a cover that moves. Apple Music shows it on the album's public web page, so no account is needed.
enum MovingCover {
    private static let folder = URL.cachesDirectory.appending(path: "Lyricist/Covers")
    private static let kept = 30  // about 10 MB each
    @MainActor private static var without: Set<String> = []  // albums already known to have a still cover

    /// A video file on this Mac, or nil when the album has none.
    @MainActor static func file(for song: Song) async -> URL? {
        guard !song.album.isEmpty, !song.artist.isEmpty else { return nil }
        let name = "\(song.artist) - \(song.album)".replacing("/", with: "_").prefix(60) + ".mp4"
        let file = folder.appending(path: String(name))
        if FileManager.default.fileExists(atPath: file.path) { return file }
        guard !without.contains(String(name)) else { return nil }
        do {
            guard let video = try await find(song) else { without.insert(String(name)); return nil }
            let (download, response) = try await URLSession.shared.download(from: video)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: download, to: file)
            prune()
            return file
        } catch { return nil }  // offline or skipped: the next song of the album asks again
    }

    private static func find(_ song: Song) async throws -> URL? {
        var search = URLComponents(string: "https://itunes.apple.com/search")!
        search.queryItems = [.init(name: "entity", value: "album"), .init(name: "limit", value: "10"), .init(name: "term", value: "\(song.artist) \(song.album)")]
        for id in try albums(in: await get(search.url!), like: song).prefix(3) {
            let page = try await get(URL(string: "https://music.apple.com/us/album/\(id)")!)
            guard let list = playlist(inPage: String(decoding: page, as: UTF8.self)),
                  let stream = stream(in: String(decoding: try await get(list), as: UTF8.self), at: list) else { continue }
            return video(in: String(decoding: try await get(stream), as: UTF8.self), at: stream)
        }
        return nil
    }

    private static func get(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private static func prune() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let made = { (file: URL) in (try? file.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast }
        for old in files.sorted(by: { made($0) > made($1) }).dropFirst(kept) { try? FileManager.default.removeItem(at: old) }
    }

    // MARK: Reading Apple's answers

    /// The same album by the same artist, the exact name first: "GUTS" before "GUTS (spilled)".
    static func albums(in search: Data, like song: Song) throws -> [Int] {
        struct Answer: Decodable { struct Album: Decodable { let collectionId: Int?, collectionName: String?, artistName: String? }; let results: [Album] }
        let same = try JSONDecoder().decode(Answer.self, from: search).results.filter {
            TextSimilarity.titlesMatch(song.album, $0.collectionName ?? "") && TextSimilarity.namesMatch(song.artist, $0.artistName ?? "")
        }
        let isExact = { (album: Answer.Album) in album.collectionName?.lowercased() == song.album.lowercased() }
        return (same.filter(isExact) + same.filter { !isExact($0) }).compactMap(\.collectionId)
    }

    static func playlist(inPage html: String) -> URL? {
        html.firstMatch(of: /"videoArtwork":\{.*?"video":"(https:\/\/[^"\/]+\.apple\.com\/[^"]+\.m3u8)"/).flatMap { URL(string: String($0.1)) }
    }

    /// The sharpest 1080 one that stays a small download.
    static func stream(in playlist: String, at url: URL) -> URL? {
        let lines = playlist.split(whereSeparator: \.isNewline)
        let streams = zip(lines, lines.dropFirst()).compactMap { info, path -> (rate: Int, path: String)? in
            guard info.hasPrefix("#EXT-X-STREAM-INF"), info.contains("RESOLUTION=1080x1080"),
                  let rate = info.firstMatch(of: /[:,]BANDWIDTH=(\d+)/).flatMap({ Int($0.1) }) else { return nil }
            return (rate, String(path))
        }.sorted { $0.rate < $1.rate }
        return (streams.last { $0.rate < 5_500_000 } ?? streams.first).flatMap { URL(string: $0.path, relativeTo: url)?.absoluteURL }
    }

    /// Every piece of the stream is a part of one file, so it can be kept and looped without the network.
    static func video(in stream: String, at url: URL) -> URL? {
        stream.firstMatch(of: /#EXT-X-MAP:URI="([^"]+\.mp4)"/).flatMap { URL(string: String($0.1), relativeTo: url)?.absoluteURL }
    }
}
