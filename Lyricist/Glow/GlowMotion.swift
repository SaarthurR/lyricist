// Ported from AppleIntelligenceGlowEffect (github.com/jacobamobin/AppleIntelligenceGlowEffect, MIT, Jacob Mobin). License: licenses/AppleIntelligenceGlowEffect.txt
import Foundation

/// Frame-rate-independent envelopes keep FFT, waveform phase and loudness changes fluid.
public struct GlowMotion {
    private var frame = AudioFeatures.silence
    private var bassReference: Float = 0.55
    private var beat: Float = 0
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

    /// Call after `update`. High reaction rises right on the kick, high snap lets go right after it.
    /// Either one takes the hit before it is smoothed. 0...1, and up to 1.5 when snap is past `spikesFrom`.
    public mutating func beat(_ input: AudioFeatures, reaction: Float, snap: Float, elapsed: Float) -> Float {
        let sharp = max(reaction,min(1,snap/Self.spikesFrom))
        let onset = frame.onset+(input.onset-frame.onset)*sharp
        return follow(min(1,onset+(0.35-0.25*sharp)*frame.bass),reaction: reaction,snap: snap,elapsed: elapsed)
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
