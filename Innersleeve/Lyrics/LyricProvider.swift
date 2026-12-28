import Foundation

/// One unreachable provider must not stall the rest.
let lyricProviderRequestTimeout: TimeInterval = 10

extension URLSessionConfiguration {
    func applyLyricProviderTimeouts() {
        timeoutIntervalForRequest = lyricProviderRequestTimeout
        timeoutIntervalForResource = lyricProviderRequestTimeout
    }
}

protocol LyricProvider {
    var providerName: String { get }

    /// Empty when the provider has no lyrics for the song; throws only when it could not answer.
    @MainActor
    func fetchNetworkLyrics(trackName: String, trackID: String, currentlyPlayingArtist: String?, currentAlbumName: String?) async throws -> [LyricLine]
}
