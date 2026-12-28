import Foundation

enum WordTiming {
    /// Copies word timing onto lines with the same letters that start within 2.5 s, nearest first.
    /// Providers disagree a little about line starts; LineFill only uses the spacing between words.
    static func attach(_ timed: [LyricLine], to lines: [LyricLine]) -> [LyricLine] {
        let candidates = timed.filter { $0.wordTimings != nil }.map { (line: $0, letters: letters($0.words)) }
        return lines.map { line in
            let text = letters(line.words)
            guard line.wordTimings == nil, !text.isEmpty else { return line }
            let best = candidates
                .filter { $0.letters == text && abs($0.line.startTimeMS - line.startTimeMS) <= 2500 }
                .min { abs($0.line.startTimeMS - line.startTimeMS) < abs($1.line.startTimeMS - line.startTimeMS) }
            guard let best else { return line }
            return LyricLine(startTime: line.startTimeMS, words: line.words, wordTimings: best.line.wordTimings)
        }
    }

    private static func letters(_ s: String) -> String { String(s.lowercased().filter { $0.isLetter || $0.isNumber }) }
}
