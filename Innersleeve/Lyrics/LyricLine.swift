import Foundation

/// One word of a line, with when it is sung. Some providers only time whole lines; those leave `wordTimings` nil.
struct LyricWord: Codable, Hashable {
    let text: String
    /// Position in the song in milliseconds, not relative to the line.
    let startTimeMS: TimeInterval
    let durationMS: TimeInterval
}

struct LyricLine: Codable, Hashable {
    let startTimeMS: TimeInterval
    let words: String
    let wordTimings: [LyricWord]?

    init(startTime: TimeInterval, words: String, wordTimings: [LyricWord]? = nil) {
        startTimeMS = startTime
        self.words = words
        self.wordTimings = wordTimings
    }
}
