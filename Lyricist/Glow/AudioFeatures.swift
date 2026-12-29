// Ported from AppleIntelligenceGlowEffect (github.com/jacobamobin/AppleIntelligenceGlowEffect, MIT, Jacob Mobin). License: licenses/AppleIntelligenceGlowEffect.txt
import Accelerate
import Foundation

public struct AudioFeatures {
    public var bands: [Float]
    public var waveform: [Float]
    public var rms: Float
    public var bass: Float
    public var mids: Float
    public var treble: Float
    public var onset: Float
    public var swell: Float = 0
    public var loudness: Float { min(1, pow(max(0, rms)*4, 0.7)) }
    public static var silence: AudioFeatures {
        AudioFeatures(bands: Array(repeating: 0, count: 64), waveform: Array(repeating: 0, count: 64), rms: 0, bass: 0, mids: 0, treble: 0, onset: 0)
    }
}

/// Loudness, spectrum, kicks (`onset`) and the size of the sound wave (`swell`). No clock-generated motion.
public final class AudioFeatureAnalyzer {
    private let spectrum = SpectrumAnalyzer()
    private var kicks = KickDetector()
    private var swells = SwellMeter()
    public init() { }

    public func analyze(left: [Float], right: [Float], sampleRate: Double, elapsed: Float) -> AudioFeatures {
        guard left.count == 2048, right.count == 2048 else { return .silence }
        var leftRMS: Float = 0, rightRMS: Float = 0
        vDSP_rmsqv(left, 1, &leftRMS, 2048); vDSP_rmsqv(right, 1, &rightRMS, 2048)
        let rms = sqrt((leftRMS*leftRMS + rightRMS*rightRMS)*0.5)
        let dt = max(0.001, min(0.25, elapsed))
        let raw = spectrum.analyzeStereo(left: left, right: right, sampleRate: sampleRate)
        // Restore contrast lost to the wide logarithmic display range; music dynamics stay visible.
        let bands = raw.map { pow($0, 2.4) }
        let bass = bands[0..<18].max() ?? 0
        let mids = bands[18..<46].max() ?? 0
        let treble = bands[46..<64].max() ?? 0
        let onset = kicks.hear(zip(left, right).map { ($0+$1)/2 }, sampleRate: Float(sampleRate), elapsed: dt)
        let source = leftRMS >= rightRMS ? left : right
        let waveform = (0..<64).map { index -> Float in
            var sum: Float = 0
            for i in (index*32)..<((index+1)*32) { sum += source[i] }
            return max(-1, min(1, sum/32*4))
        }
        return AudioFeatures(bands: bands, waveform: waveform, rms: rms,
                             bass: bass, mids: mids, treble: treble, onset: onset, swell: swells.hear(rms: rms, elapsed: dt))
    }
}

/// Spotify turns itself down before the glow hears it, and a little later than the slider moves. So the glow holds still meanwhile, then compares the sound with before and carries on where it was.
public final class SteadyHearing {
    private let analyzer = AudioFeatureAnalyzer()
    private var volume: Float?, trim: Float = 1
    private var level: Float = 0, before: Float = 0
    private var held = AudioFeatures.silence, last = AudioFeatures.silence
    private var sinceChange: Float?, sum: Float = 0, count: Float = 0
    private static let lands: Float = 0.4, holds: Float = 0.9
    public init() { }

    public func hear(left: [Float], right: [Float], volume next: Float, sampleRate: Double, elapsed: Float) -> AudioFeatures {
        if next != volume {
            if volume != nil {
                if sinceChange == nil { before = level; held = last; held.onset = 0 }
                sinceChange = 0; sum = 0; count = 0
            }
            volume = next
        }
        func power(_ x: [Float]) -> Float { x.reduce(0) { $0 + $1 * $1 } / Float(max(1, x.count)) }
        let raw = (power(left) + power(right)) / 2, curve = pow(max(next, 0.05), -3)
        if let since = sinceChange {
            sinceChange = since + elapsed
            if since > Self.lands { sum += raw; count += 1 }
            guard since + elapsed >= Self.holds else { return held }
            sinceChange = nil
            let now = sum / max(1, count) * curve * curve
            if next == 1 { trim = 1 } else if now > 1e-7, before > 1e-7 { trim = max(0.1, min(10, sqrt(before / now))) }
        }
        let gain = curve * trim, power = raw * gain * gain
        if power > 1e-7 { level += (power - level) * (level == 0 ? 1 : 1 - exp(-elapsed / 1)) }
        last = analyzer.analyze(left: left.map { $0 * gain }, right: right.map { $0 * gain }, sampleRate: sampleRate, elapsed: elapsed)
        return last
    }
}

/// How big the sound wave is, against the song's loudest part so far: quiet parts stay small, full ones get big.
private struct SwellMeter {
    private var slow: Float = 0, top: Float = -16, size: Float = 0

    mutating func hear(rms: Float, elapsed: Float) -> Float {
        func follow(_ value: Float, _ target: Float, up: Float, down: Float) -> Float { value+(target-value)*(1-exp(-elapsed/(target > value ? up : down))) }
        slow = follow(slow, rms*rms, up: 0.4, down: 0.8)
        top = max(-16, follow(top, 10*log10(max(1e-8, slow)), up: 0.3, down: 120))
        let x = max(0, min(1.15, (20*log10(max(1e-4, rms))-top+9)/12))
        size = follow(size, x*x, up: 0.09, down: 0.38)
        return size
    }
}

/// Hits below 100 Hz, under where voices sing, against the loudest one lately. A held bass note is no hit, and neither is a song's faint rumble.
private struct KickDetector {
    private var loudest: Float = 0, whole: Float = 0, before: Float = 0

    mutating func hear(_ samples: [Float], sampleRate: Float, elapsed: Float) -> Float {
        var low = samples
        for q in [Float(0.54), 1.31] { Self.lowPass(&low, at: 100, q: q, sampleRate: sampleRate) }
        let now = Self.rms(low.suffix(1024))
        func follow(_ value: Float, _ target: Float) -> Float { value+(target-value)*(1-exp(-elapsed/(target > value ? 0.05 : 4))) }
        loudest = follow(loudest, now); whole = follow(whole, Self.rms(samples[...]))
        let level = now/max(loudest, 0.004)
        let share = max(0, min(1, (loudest/max(whole, 0.004)-0.06)/0.19))
        let hit = min(1, max(0, level-before-0.08)*2.6)*share*share*(3-2*share)
        before += (level-before)*(1-exp(-elapsed/0.3))
        return hit
    }

    private static func rms(_ x: ArraySlice<Float>) -> Float { sqrt(x.reduce(0) { $0+$1*$1 }/Float(x.count)) }

    private static func lowPass(_ x: inout [Float], at hz: Float, q: Float, sampleRate: Float) {
        let w = 2*Float.pi*hz/sampleRate, alpha = sin(w)/(2*q), a0 = 1+alpha
        let b = (1-cos(w))/2/a0, a1 = -2*cos(w)/a0, a2 = (1-alpha)/a0
        var x1: Float = 0, x2: Float = 0, y1: Float = 0, y2: Float = 0
        for i in x.indices {
            let y = b*(x[i]+2*x1+x2)-a1*y1-a2*y2
            (x2, x1, y2, y1) = (x1, x[i], y1, y); x[i] = y
        }
    }
}
