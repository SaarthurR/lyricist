import AppKit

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

// A line change never flashes: a new line starts as bright as it rested, and words of the old one that were not reached stay dim.
MainActor.assumeIsolated {
    func brightness(_ cell: LyricCellView, at i: Int) -> CGFloat {
        let color = cell.primaryLabel.attributedStringValue.attribute(.foregroundColor, at: i, effectiveRange: nil) as? NSColor
        return cell.alphaValue * (color ?? .white).alphaComponent
    }
    let cell = LyricCellView(), late = LyricLine(startTime: 5000, words: "Hello there")
    cell.configure(primaryText: late.words, isCurrentLine: false, blurRadius: 1.5, skipAnimations: true)
    let resting = brightness(cell, at: 0)
    cell.configure(primaryText: late.words, isCurrentLine: true, blurRadius: 0, fill: LineFill(text: late.words, line: late, nextStartMS: 9000, wordAtATime: false))
    check(abs(brightness(cell, at: 10) - resting) < 0.01, "a new line starts as bright as it rested")
    cell.configure(primaryText: late.words, isCurrentLine: false, blurRadius: 1.5)
    check(abs(brightness(cell, at: 10) - resting) < 0.01, "words that were not reached don't flash when the line ends")
    RunLoop.main.run(until: .now + 0.8)
    check(abs(brightness(cell, at: 10) - resting) < 0.01 && cell.alphaValue < 0.4, "an old line comes to rest")
}

// With the beat all the way up, the glow is most of the way there 50 ms after a kick. Snap back decides how fast it lets go.
func glow(snap: Float) -> [Float] {
    var motion = GlowMotion(), kick = AudioFeatures.silence
    return (0..<30).map { frame in
        kick.onset = frame < 3 ? 1 : 0
        return (motion.beat(kick, reaction: 1, snap: snap, elapsed: 1.0 / 60) - GlowMotion.rest) / (1 - GlowMotion.rest)
    }
}
let slow = glow(snap: 0), fast = glow(snap: GlowMotion.spikesFrom), spike = glow(snap: 1)
check(slow[2] > 0.7 && fast[2] > 0.7, "the glow jumps on a kick")
check(fast[15] < 0.25 && slow[15] > 0.6, "snap back decides how fast it lets go")
check(spike[..<4].max()! > 1 && spike[7] < 0.3 && spike[12] < 0.05, "full snap back is a spike: past full on the kick, gone right after")

func loudestHit(_ sound: (Float) -> Float) -> Float {
    let analyzer = AudioFeatureAnalyzer(), samples = (0..<144_000).map { sound(Float($0) / 48_000) }
    return stride(from: 2048, through: samples.count, by: 800).map { end in
        let part = Array(samples[end - 2048..<end])
        return (end, analyzer.analyze(left: part, right: part, sampleRate: 48_000, elapsed: 1.0 / 60).onset)
    }.filter { $0.0 > 48_000 }.map(\.1).max()!
}
let tone = { (hz: Float, time: Float) in sin(2 * .pi * hz * time) }
let note = { (time: Float) in min(1, time.truncatingRemainder(dividingBy: 0.75) / 0.08) * min(1, max(0, (0.6 - time.truncatingRemainder(dividingBy: 0.75)) / 0.1)) }
check(loudestHit { 0.6 * exp(-$0.truncatingRemainder(dividingBy: 0.5) / 0.09) * tone(50, $0.truncatingRemainder(dividingBy: 0.5)) } > 0.6, "a kick moves the glow")
check(loudestHit { 0.35 * tone(55, $0) } < 0.05, "a held bass note doesn't")
for hz in [Float(180), 440] { check(loudestHit { 0.3 * note($0) * tone(hz, $0) } < 0.15, "singing at \(hz) Hz doesn't") }

for curve in [{ (v: Float) in v * v * v }, { v in exp(6.908 * v) / 1000 }, { v in v }] {
    let hearing = SteadyHearing(), rate: Float = 48_000
    func volume(_ t: Float) -> Float { t < 4 ? 1 : max(0.3, 1 - ((t - 4) * 30).rounded(.down) / 30) }
    var steady: [Float] = [], moving: [Float] = [], after: [Float] = [], last: Float?
    for frame in 0..<540 {
        let t = Float(frame) / 60, heard = curve(volume(t - 0.15))
        let part = (0..<2048).map { i -> Float in let s = t + Float(i) / rate; return heard * 0.25 * (1 + 0.3 * sin(s * 9)) * (tone(220, s) + tone(700, s)) }
        let swell = hearing.hear(left: part, right: part, volume: volume(t), sampleRate: 48_000, elapsed: 1.0 / 60).swell
        if t > 2, t < 4 { steady.append(swell) } else if t >= 4, t < 6 { moving.append(swell); check(abs(swell - last!) < 0.12, "the glow doesn't jump while the volume moves") } else if t > 7 { after.append(swell) }
        last = swell
    }
    func mean(_ x: [Float]) -> Float { x.reduce(0, +) / Float(x.count) }
    check(moving.max()! < steady.max()! + 0.2, "the glow doesn't flare while the volume moves")
    check(abs(mean(after) - mean(steady)) < 0.2, "the glow is as big as before once the volume is down")
}

do {  // pause and play: nothing, then the song again, fading in
    let hearing = SteadyHearing()
    var back = GlowReturn(), wait = SoundWait(), sizes: [(t: Float, size: Float)] = [], waited = 0
    for frame in 0..<600 {
        let t = Float(frame) / 60, isPaused = t >= 5 && t < 6, isBack = t >= 6
        if isPaused { continue }
        let part = (0..<2048).map { i -> Float in
            let s = t + Float(i) / 48_000, fade = isBack ? max(0, min(1, (s - 6.4) / 0.3)) : 1
            return fade * 0.25 * (1 + 0.3 * sin(s * 9)) * (tone(220, s) + tone(700, s))
        }
        let waits = isBack && !wait.isOver && !wait.hear(part, elapsed: 1.0 / 60)
        if waits { waited += 1 }
        let heard = waits ? 0 : hearing.hear(left: part, right: part, volume: 0.7, sampleRate: 48_000, elapsed: 1.0 / 60).swell
        sizes.append((t, back.size(heard, waits: waits, elapsed: waits ? 0 : 1.0 / 60)))
    }
    let before = sizes.filter { $0.t > 3 && $0.t < 5 }.map(\.size), after = sizes.filter { $0.t >= 6 }.map(\.size)
    check(waited > 15 && waited < 40, "the glow stands still until the song is heard again")
    check(after.min()! > before.min()! * 0.8, "the glow doesn't disappear when the song plays again: \(after.min()!) after, \(before.min()!) before")
    check(zip(after, after.dropFirst()).allSatisfy { abs($0 - $1) < 0.12 }, "nor does it jump")
    var quiet = SoundWait(), frames = 0
    while !quiet.hear([0, 0], elapsed: 1.0 / 60) { frames += 1 }
    check(frames < 125, "a song without sound doesn't hold the glow forever")
}

// Glow styles crossfade: always one full glow in total, done in about a third of a second, also when the pick changes halfway.
var shares = GlowMotion.only(0, of: 8)
for frame in 0..<60 {
    shares = GlowMotion.crossfade(shares, to: frame < 6 ? 6 : 2, elapsed: 1.0 / 60)
    check(abs(shares.reduce(0, +) - 1) < 0.001, "the crossfade never dims or doubles the glow")
    if frame == 5 { check(shares[0] > 0.2 && shares[6] > 0.2, "both glows show halfway") }
    if frame == 27 { check(shares[2] > 0.9, "the new glow is in after a third of a second") }
}
check(shares == GlowMotion.only(2, of: 8), "only the picked glow is drawn in the end")

// Hover lights a line only over its words, and never stays behind.
let page = LyricsDocumentView(frame: NSRect(x: 0, y: 0, width: 900, height: 400))
page.lyricViews = ["Short", "Another one"].map { text in
    let cell = LyricCellView()
    page.addSubview(cell)
    cell.configure(primaryText: text, isCurrentLine: false, blurRadius: 0, skipAnimations: true)
    return cell
}
page.layout()
let first = page.lyricViews[0]
func settle() { RunLoop.main.run(until: .now + 0.6) }
page.hover(at: NSPoint(x: 700, y: first.frame.midY)); settle()
check(first.alphaValue < 0.4, "to the right of the words nothing lights up")
page.hover(at: NSPoint(x: 50, y: first.frame.midY)); settle()
check(first.alphaValue > 0.7, "over the words the line lights up")
first.configure(primaryText: "Short", isCurrentLine: true, blurRadius: 0)
first.configure(primaryText: "Short", isCurrentLine: false, blurRadius: 0, animationDelay: 0.2)
page.hover(at: nil); settle()
check(first.alphaValue < 0.4, "a line lets go when the lyrics move on")
print("ok")
