//
//  LineFill.swift
//  Lyricist (from Lyric Fever)
//
//  When each character of the current fullscreen line lights up. Words come from the provider's word timing
//  when the shown text is the original line; otherwise (no timing, romanized, converted) the line is split
//  at spaces and spread by length at 60 ms per character from the line start. 60 ms is measured: LRCLIB word
//  timings of 8 songs (pop to rap) run 39–82 ms per character, median ~55. (Was 120 ms + 0.6 s: twice too slow.)
//

import Foundation

struct LineFill: Equatable {
    struct Segment: Equatable {
        let start: Int, end: Int          // character range [start, end) in the shown text
        let startMS: Double, endMS: Double
    }
    let segments: [Segment]
    let wordAtATime: Bool
    private let lineStart: Double
    private let rate: Double
    private static let fadeLead = 60.0
    /// A word sweeps in over its own length, 250 ms at most; under 120 ms it would pop.
    private static func sweep(_ word: Segment) -> Double { min(max(word.endMS - word.startMS + fadeLead, 120), 250) }

    init(text: String, line: LyricLine, nextStartMS: Double?, wordAtATime: Bool) {
        let chars = Array(text)
        self.wordAtATime = wordAtATime
        lineStart = line.startTimeMS
        if text == line.words, let words = line.wordTimings, let timed = Self.timed(words, in: chars) {
            segments = timed
        } else {
            let gap = max(0, (nextStartMS ?? line.startTimeMS + 5000) - line.startTimeMS)
            let total = min(gap, Double(chars.count) * 60)
            let n = Double(max(chars.count, 1))
            segments = Self.wordRanges(chars).map {
                Segment(start: $0.lowerBound, end: $0.upperBound,
                        startMS: line.startTimeMS + total * Double($0.lowerBound) / n,
                        endMS: line.startTimeMS + total * Double($0.upperBound) / n)
            }
        }

        // Anchor the first visible word to this line, including for cross-provider matches.
        // Speed up only when the final fade or sweep would miss the last few frames.
        let origin = segments.first?.startMS ?? line.startTimeMS
        let finish = segments.map {
            wordAtATime ? $0.startMS + Self.fadeLead : $0.startMS - Self.fadeLead + Self.sweep($0)
        }.max() ?? origin
        if let nextStartMS, nextStartMS > line.startTimeMS {
            let gap = nextStartMS - line.startTimeMS
            rate = max(1, (finish - origin) / (gap - min(50, gap / 2)))
        } else {
            rate = 1
        }
    }

    /// Each word with the spaces after it.
    private static func wordRanges(_ chars: [Character]) -> [Range<Int>] {
        var out: [Range<Int>] = [], i = 0
        while i < chars.count {
            var j = i
            while j < chars.count, !chars[j].isWhitespace { j += 1 }
            while j < chars.count, chars[j].isWhitespace { j += 1 }
            out.append(i..<j)
            i = j
        }
        return out
    }

    /// Finds each timed word in the text, in order; nil if one is missing (then the estimate is used).
    private static func timed(_ words: [LyricWord], in chars: [Character]) -> [Segment]? {
        var found: [(Int, Int, LyricWord)] = [], cursor = 0
        for w in words {
            let t = Array(w.text.trimmingCharacters(in: .whitespaces))
            guard !t.isEmpty else { continue }
            guard let at = (cursor...max(cursor, chars.count - t.count)).first(where: {
                $0 + t.count <= chars.count && Array(chars[$0..<$0 + t.count]) == t
            }) else { return nil }
            found.append((at, at + t.count, w))
            cursor = at + t.count
        }
        guard !found.isEmpty else { return nil }
        // Stretch each word over the gap up to the next one, so spaces light with the word before them.
        return found.indices.map { k in
            let (s, _, w) = found[k]
            return Segment(start: k == 0 ? 0 : s, end: k + 1 < found.count ? found[k + 1].0 : chars.count,
                           startMS: w.startTimeMS, endMS: w.startTimeMS + max(w.durationMS, 1))
        }
    }

    /// Lit amount per character, 0...255, at song time `t` (ms).
    func lit(at t: Double, count: Int) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: count)
        guard let first = segments.first else { return out }
        let t = first.startMS + (t - lineStart) * rate
        for seg in segments {
            let n = seg.end - seg.start
            guard n > 0 else { continue }
            guard t >= seg.startMS - Self.fadeLead else { continue }
            if wordAtATime {
                let a = min(max((t - seg.startMS + Self.fadeLead) / (2 * Self.fadeLead), 0), 1)  // whole word, 120 ms fade centered on its start
                for i in seg.start..<min(seg.end, count) { out[i] = UInt8(a * 255) }
            } else {
                // A word reads as sung at its onset, so it sweeps in quickly from just before it starts (250 ms at most)
                // instead of over its whole held length, which felt late. A soft edge runs up to 2 letters ahead.
                let from = seg.startMS - Self.fadeLead
                let p = min(max((t - from) / Self.sweep(seg), 0), 1)
                let head = p * Double(n)
                let edge = min(2, Double(n))
                for i in seg.start..<min(seg.end, count) {
                    out[i] = UInt8(min(max((head - Double(i - seg.start)) / edge + 1, 0), 1) * 255)
                }
            }
        }
        return out
    }
}
