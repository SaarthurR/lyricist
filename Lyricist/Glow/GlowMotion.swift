// Ported from AppleIntelligenceGlowEffect (github.com/jacobamobin/AppleIntelligenceGlowEffect, MIT, Jacob Mobin). License: licenses/AppleIntelligenceGlowEffect.txt
import Foundation

/// Play again after a pause: the sound comes back a moment later, softly and from a new listener. The glow stands as it was until then, and carries on from there.
public struct GlowReturn {
    private var shown: Float = 0, from: Float = 0, since: Float = 9
    private static let stays: Float = 0.6, leaves: Float = 1.2
    public init() { }

    public mutating func size(_ heard: Float, waits: Bool, elapsed: Float) -> Float {
        if waits { (from, since) = (shown, 0); return shown }
        since += elapsed
        let left = max(0, min(1, 1 - (since - Self.stays) / Self.leaves))
        shown = max(heard, from * left * left * (3 - 2 * left))
        return shown
    }
}

/// Has the sound begun? Three loud moments in a row, or two seconds without any: a muted song, or one that plays on another device.
public struct SoundWait {
    private var loud = 0, waited: Float = 0
    public private(set) var isOver = false
    public init() { }

    public mutating func hear(_ samples: [Float], elapsed: Float) -> Bool {
        waited += elapsed
        loud = samples.contains { abs($0) > 0.0005 } ? loud + 1 : 0
        if loud >= 3 || waited > 2 { isOver = true }
        return isOver
    }
}

/// Frame-rate-independent envelopes keep FFT, waveform phase and loudness changes fluid.
public struct GlowMotion {
    private var frame = AudioFeatures.silence
    private var bassReference: Float = 0.55
    private var beat: Float = 0
    private var pulse: Float = 0
    private var held: Float = 0
    public init() { }

    public mutating func update(_ input: AudioFeatures, elapsed: Float) -> AudioFeatures {
        guard input.bands.count == 64, input.waveform.count == 64 else { return frame }
        let dt = elapsed.isFinite ? max(0,min(0.1,elapsed)) : 0
        func blend(_ value: Float, _ target: Float, attack: Float, release: Float) -> Float {
            value+(target-value)*(1-exp(-dt/(target > value ? attack : release)))
        }
        // A slow reference trims sustained low-end energy, preserving short hits.
        let bassPeak = max(input.bass,input.bands[0..<18].max() ?? 0)
        bassReference = blend(bassReference,bassPeak,attack:0.35,release:4)
        let bassGain = min(1,0.55/max(0.55,bassReference))
        for i in 0..<64 {
            let fade = max(0,min(1,(Float(i)-14)/12))
            let bassWeight = 1-fade*fade*(3-2*fade)
            let target = input.bands[i]*(1-(1-bassGain)*bassWeight)
            frame.bands[i] = blend(frame.bands[i],target,attack:0.065,release:0.24)
            frame.waveform[i] = blend(frame.waveform[i],input.waveform[i],attack:0.10,release:0.10)
        }
        frame.rms = blend(frame.rms,input.rms,attack:0.08,release:0.28)
        frame.bass = blend(frame.bass,input.bass*bassGain,attack:0.08,release:0.28)
        frame.mids = blend(frame.mids,input.mids,attack:0.08,release:0.28)
        frame.treble = blend(frame.treble,input.treble,attack:0.08,release:0.28)
        frame.onset = blend(frame.onset,input.onset,attack:0.055,release:0.22)
        return frame
    }

    public static let rest: Float = 0.2

    /// High reaction rises right on the kick, high snap lets go right after it. In between the glow stays at `rest`. 0...1, and up to 1.4 when snap is past `spikesFrom`.
    public mutating func beat(_ input: AudioFeatures, reaction: Float, snap: Float, elapsed: Float) -> Float {
        pulse = max(input.onset,pulse*exp(-elapsed/(0.11+0.72*(1-min(1,snap/Self.spikesFrom)))))
        return Self.rest+(1-Self.rest)*follow(pulse,reaction: reaction,snap: snap,elapsed: elapsed)
    }

    /// How much of each glow style is drawn. A new pick fades in over the old one, also halfway through another fade.
    public static func crossfade(_ shares: [Float], to pick: Int, elapsed: Float) -> [Float] {
        let k = 1-exp(-elapsed/0.12)
        let next = shares.indices.map { shares[$0]+(($0 == pick ? 1 : 0)-shares[$0])*k }
        return next[pick] > 0.995 ? only(pick, of: shares.count) : next
    }
    public static func only(_ pick: Int, of count: Int) -> [Float] { (0..<count).map { $0 == pick ? 1 : 0 } }

    /// Ambient: what the glow gets instead of a beat. Two slow breaths at unrelated speeds, so it never loops.
    public static func breath(at clock: Float) -> Float { 0.32+0.16*sin(clock*0.62)+0.10*sin(clock*0.97+1) }
    public static let calmReaction: Float = 0.35

    public static let quiet: Float = 0.06
    public static func pretendSwell(at time: Float) -> Float { pow(0.5+0.32*sin(time*3.1)+0.18*sin(time*5.3+1),2) }

    /// Below this, snap only shortens the release. From here to 1 the glow turns into a spike.
    public static let spikesFrom: Float = 0.75

    public mutating func follow(_ hit: Float, reaction: Float, snap: Float, elapsed: Float) -> Float {
        let spike = max(0,(snap-Self.spikesFrom)/(1-Self.spikesFrom))
        // A bass note rings on after its kick. What was already there is taken off, so only the kick is left.
        held += (hit-held)*(1-exp(-elapsed/0.05))
        let target = hit+(min(1.5,max(0,hit-held)*2.5)-hit)*spike
        let attack = 0.14-0.125*reaction, release = 0.9*pow(0.055,min(1,snap/Self.spikesFrom))  // 0.9 s ... 0.05 s
        beat += (target-beat)*(1-exp(-elapsed/(target > beat ? attack+(0.012-attack)*spike : release+(0.02-release)*spike)))
        return beat
    }
}
