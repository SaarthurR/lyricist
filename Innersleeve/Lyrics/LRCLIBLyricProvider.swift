//
//  LRCLIBLyricProvider.swift
//  Innersleeve (from Lyric Fever)
//
//  Created by Avi Wadhwa on 2025-06-16.
//

import Foundation

class LRCLIBLyricProvider: LyricProvider {
    var providerName = "LRCLIB Lyric Provider"
    // LRCLIB User Agent
    let LRCLIBUserAgentConfig = URLSessionConfiguration.default
    let LRCLIBUserAgentSession: URLSession
    
    init() {
        LRCLIBUserAgentConfig.httpAdditionalHeaders = ["User-Agent": "Innersleeve (https://github.com/SaarthurR/innersleeve)"]
        LRCLIBUserAgentConfig.applyLyricProviderTimeouts()
        LRCLIBUserAgentSession = URLSession(configuration: LRCLIBUserAgentConfig)
    }
    
    func fetchNetworkLyrics(trackName: String, trackID: String, currentlyPlayingArtist: String?, currentAlbumName: String?) async throws -> [LyricLine] {
        guard let currentlyPlayingArtist, let currentAlbumName else {
            return []
        }
        guard let url = makeComponents(path: "/api/get", items: [
            URLQueryItem(name: "artist_name", value: currentlyPlayingArtist),
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "album_name", value: currentAlbumName)
        ]).url else {
            return []
        }
        let req = URLRequest(url: url)
        let urlResponseAndData = try await LRCLIBUserAgentSession.data(for: req)
        // LRCLIB answers 404 with a `{"name":"TrackNotFound",...}` body (no `id`), which is just
        // "no lyrics for this track", not a decoding failure.
        let statusCode = (urlResponseAndData.1 as? HTTPURLResponse)?.statusCode
        if statusCode != 404 {
            guard statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let lrcLyrics = try JSONDecoder().decode(LRCLIBLyrics.self, from: urlResponseAndData.0)
            if !lrcLyrics.lyrics.isEmpty {
                return lrcLyrics.lyrics
            }
        }
        // Exact title/album lookup missed or was plain-only: search for a synced upload of the same song
        // (titles differ: "YOU (FT DON TOLIVER)" is uploaded as "YOU").
        let results = try await search(trackName: TextSimilarity.coreTitle(trackName), artistName: currentlyPlayingArtist)
        let match = results.first {
            !$0.lyrics.isEmpty && TextSimilarity.titlesMatch(trackName, $0.trackName)
                && TextSimilarity.namesMatch(currentlyPlayingArtist, $0.artistName)
        }
        return match?.lyrics ?? []
    }
    func search(trackName: String, artistName: String) async throws -> [LRCLIBLyrics] {
        guard let url = makeComponents(path: "/api/search", items: [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artistName)
        ]).url else {
            return []
        }
        let req = URLRequest(url: url)
        let urlResponseAndData = try await LRCLIBUserAgentSession.data(for: req)
        let statusCode = (urlResponseAndData.1 as? HTTPURLResponse)?.statusCode
        if statusCode == 404 {
            return []
        }
        guard statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let lrcLyrics = try JSONDecoder().decode(PluralLRCLIBLyrics.self, from: urlResponseAndData.0)
        return lrcLyrics.lyrics
    }
    
    func makeComponents(path: String, items: [URLQueryItem]) -> URLComponents {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = "lrclib.net"
        comps.path = path
        comps.queryItems = items
        return comps
    }
}
