import Foundation

func check(_ ok: Bool, _ what: String) { guard ok else { print("FAILED: \(what)"); exit(1) } }

let words = [LyricWord(text: "Hello", startTimeMS: 1000, durationMS: 400), LyricWord(text: "there", startTimeMS: 2000, durationMS: 400)]
let timed = LyricLine(startTime: 1000, words: "Hello, there", wordTimings: words)

// Word timing moves only to a line with the same letters that starts within 2.5 s.
let attached = WordTiming.attach([timed], to: [
    LyricLine(startTime: 1500, words: "hello there"), LyricLine(startTime: 9000, words: "hello there"), LyricLine(startTime: 1000, words: "goodbye"),
])
check(attached.map { $0.wordTimings != nil } == [true, false, false], "word timing goes to the matching line only")

// A line lights up word by word and is full before the next one starts.
let line = LyricLine(startTime: 1000, words: "Hello there", wordTimings: words)
for wordAtATime in [true, false] {
    let fill = LineFill(text: line.words, line: line, nextStartMS: 3000, wordAtATime: wordAtATime)
    check(fill.lit(at: 0, count: 11).allSatisfy { $0 == 0 }, "dark before the line")
    let middle = fill.lit(at: 1600, count: 11)
    check(middle[0] == 255 && middle[10] == 0, "only the first word is lit")
    check(fill.lit(at: 3000, count: 11).allSatisfy { $0 == 255 }, "full at the end")
}
let untimed = LineFill(text: "No timing", line: LyricLine(startTime: 0, words: "No timing"), nextStartMS: 200, wordAtATime: false)
check(untimed.lit(at: 200, count: 9).allSatisfy { $0 == 255 }, "a short line without timing still fills")

// With the beat all the way up, the glow is most of the way there 50 ms after a kick and has let go before the next one.
var motion = GlowMotion(), kick = AudioFeatures.silence, glow: [Float] = []
for frame in 0..<30 {
    kick.onset = exp(-Float(frame) / 60 / 0.13)
    _ = motion.update(kick, elapsed: 1.0 / 60)
    glow.append(motion.beat(kick, reaction: 1, elapsed: 1.0 / 60))
}
check(glow[2] > 0.7 && glow[29] < 0.25, "the glow jumps on a kick and lets go")
print("ok")
