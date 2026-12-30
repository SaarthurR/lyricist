// Renderer ported from AppleIntelligenceGlowEffect's MusicGlow GlowRenderer (github.com/jacobamobin/AppleIntelligenceGlowEffect,
// MIT, Jacob Mobin; licenses/AppleIntelligenceGlowEffect.txt). Changed: no cursor/preview/benchmark, default Metal
// library, hosted in SwiftUI over the fullscreen window, palette from the artwork.
import SwiftUI
import MetalKit

enum GlowStyle: Int, CaseIterable {
    case wave, liquid, swells, ribbon, smoke, lights, ambient
    /// The ones that draw a shape along the edge.
    static let edges = allCases.filter { $0 != .ambient }
    var isSoft: Bool { [.wave, .smoke, .lights, .ambient].contains(self) }  // nothing thin in it, so half the pixels look the same
    var name: String {
        switch self {
        case .wave: "Wave"
        case .liquid: "Liquid"
        case .swells: "Swells"
        case .ribbon: "Ribbon"
        case .smoke: "Smoke"
        case .lights: "Lights"
        case .ambient: "Ambient"
        }
    }
}

final class MusicGlowRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    var palette = PaletteTransition()
    var playing = false, holds = false
    var features = AudioFeatures.silence { didSet { waits = false } }
    var waits = false  // for the first sound after play
    private var back = GlowReturn()
    private var pace: Float = 1, held = AudioFeatures.silence, busyUntil = 0.0
    /// Amount, reach, reaction, snap. What is drawn glides to what was picked, so a jump of a slider never shows as one.
    var picked = SIMD4<Float>(0.18, 0.48, 0.5, 0.15)
    private var eased: SIMD4<Float>?
    var style = GlowStyle.wave
    private var shares: [Float]?
    /// Set: the glow moves by itself at this speed and doesn't hear the music. nil: it follows the music.
    var ambientSpeed: Float?
    var shapeSpeed: Float = 1
    var follows = GlowMove.beat
    private var swelling: Float?, flowing: Float?, trail = [Float](repeating: 0, count: 172), trailTime: Float = 0
    private var ambient: Float?  // 0...1, eased
    private var speed: Float = 1, clock: Float = 20
    /// A made-up steady beat, for the pictures in settings and the demo song.
    var pretendsToHear = false, hearsDemo = false
    private var motion = GlowMotion()
    private var peaks = [Float](repeating: 0, count: 64)
    private var uniforms = [SIMD4<Float>](repeating: .zero, count: 56)
    private var opacity: Float = 0
    private var lastTime = CACurrentMediaTime()

    init?(device: MTLDevice?) {
        guard let device, let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary() else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "musicGlowVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "musicGlowFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        descriptor.colorAttachments[0].isBlendingEnabled = true  // styles add up while they crossfade
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.device = device; commandQueue = queue; self.pipeline = pipeline
        super.init()
    }

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime(), dt = Float(min(0.1, max(0, now - lastTime)))
        lastTime = now
        let target: Float = playing ? 1 : holds ? opacity : 0
        opacity += (target - opacity) * (1 - exp(-dt / (target > opacity ? 0.65 : 1.15)))
        let moves = playing && !waits
        pace += ((moves ? 1 : 0) - pace) * (1 - exp(-dt / 0.3))
        if moves { held = features }
        let step = moves || pace > 0.004 ? dt * pace : 0
        if !playing && (opacity < 0.002 || (step == 0 && now > busyUntil)) { if opacity < 0.002 { opacity = 0 }; view.isPaused = true }
        let look = eased.map { $0 + (picked - $0) * (1 - exp(-dt / 0.07)) } ?? picked
        eased = look
        let glide = 1 - exp(-dt / 0.3), calm = ambient.map { $0 + ((ambientSpeed == nil ? 0 : 1) - $0) * glide } ?? (ambientSpeed == nil ? 0 : 1)
        ambient = calm
        speed += ((ambientSpeed ?? shapeSpeed) - speed) * glide
        clock += step * speed
        func share(_ now: Float?, _ isPicked: Bool) -> Float { now.map { $0 + ((isPicked ? 1 : 0) - $0) * glide } ?? (isPicked ? 1 : 0) }
        let swell = share(swelling, follows != .beat), flow = share(flowing, follows == .flow)
        (swelling, flowing) = (swell, flow)
        let (amount, reach, snap) = (look.x, look.y, look.w), music = look.z + (0.45 + 0.55 * look.z - look.z) * swell
        let reaction = music + (GlowMotion.calmReaction - music) * calm
        let shares = shares.map { GlowMotion.crossfade($0, to: style.rawValue, elapsed: dt) } ?? GlowMotion.only(style.rawValue, of: GlowStyle.allCases.count)
        self.shares = shares
        let demo = hearsDemo ? Demo.hear(elapsed: step) : nil
        if playing, let demo { held = demo }
        let source = motion.update(held, elapsed: step)
        let bands = source.bands
        let pretends = pretendsToHear && demo == nil
        let kick = pretends
            ? motion.follow(Float(exp(-3.2 * (now * 1.2).truncatingRemainder(dividingBy: 1))), reaction: reaction, snap: snap, elapsed: step)
            : motion.beat(held, reaction: reaction, snap: snap, elapsed: step)
        let size = pretends ? GlowMotion.pretendSwell(at: Float(now.truncatingRemainder(dividingBy: 3600))) : held.swell
        let heard = back.size(kick + (GlowMotion.quiet + (1 - GlowMotion.quiet) * size - kick) * swell, waits: waits, elapsed: step)
        let beat = heard + (GlowMotion.breath(at: clock) - heard) * calm
        trailTime += step
        while trailTime >= 1 / 60 { trailTime -= 1 / 60; trail.removeLast(); trail.insert(heard, at: 0) }
        for i in 0..<64 { peaks[i] = max(bands[i], peaks[i] * exp(-step / 0.44)) }
        let colors = palette.value(at: now).colors
        uniforms[0] = SIMD4(clock, opacity, Float(view.bounds.width), Float(view.bounds.height))
        uniforms[1] = SIMD4(source.loudness, source.onset, flow * (1 - calm), 0)  // the style goes in below
        uniforms[55] = SIMD4(amount, reach, beat, reaction)
        uniforms[2] = SIMD4(source.bass, source.mids, source.treble, source.rms)
        for i in 0..<4 { uniforms[i + 3] = SIMD4(colors[i], 1) }
        for i in 0..<16 {
            uniforms[i + 7] = SIMD4(bands[i*4], bands[i*4+1], bands[i*4+2], bands[i*4+3])
            uniforms[i + 23] = SIMD4(peaks[i*4], peaks[i*4+1], peaks[i*4+2], peaks[i*4+3])
            func then(_ k: Int) -> Float { let at = Float(k) * 170 / 63, j = Int(at); return trail[j] + (trail[j + 1] - trail[j]) * (at - Float(j)) }
            uniforms[i + 39] = SIMD4(then(i*4), then(i*4+1), then(i*4+2), then(i*4+3))
        }
        var layers = shares
        layers[GlowStyle.ambient.rawValue] += 0.5 * calm
        (view as? LogicalMTKView)?.isSoft = !GlowStyle.allCases.contains { !$0.isSoft && layers[$0.rawValue] > 0.002 }
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor,
              let command = commandQueue.makeCommandBuffer(), let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        for (i, share) in layers.enumerated() where share > 0.002 {
            uniforms[0].y = opacity * share
            uniforms[1].w = Float(i)
            uniforms.withUnsafeBytes { encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 0) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        encoder.endEncoding(); command.present(drawable); command.commit()
    }

    func wake(_ view: MTKView, for seconds: Double = 1.5) {  // while paused, so new colors and moved sliders show
        busyUntil = max(busyUntil, CACurrentMediaTime() + seconds)
        if view.isPaused { lastTime = CACurrentMediaTime(); view.isPaused = false }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { }
}

/// Draws at logical (1x) size: the glow is soft, so Retina resolution would only cost GPU time (same call as the original).
final class LogicalMTKView: MTKView {
    var isPicture = false { didSet { keepPace(); fit() } }
    var isSoft = false { didSet { if isSoft != oldValue { fit() } } }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        keepPace()
        NotificationCenter.default.removeObserver(self)
        if let window { NotificationCenter.default.addObserver(self, selector: #selector(keepPace), name: NSWindow.didChangeScreenNotification, object: window) }
    }
    @objc private func keepPace() { preferredFramesPerSecond = isPicture ? 30 : max(60, window?.screen?.maximumFramesPerSecond ?? 60) }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fit()
    }
    private func fit() {
        let k = isSoft && !isPicture ? 0.5 : 1
        drawableSize = CGSize(width: ceil(frame.width * k), height: ceil(frame.height * k))
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }  // clicks pass through to the lyrics
}

struct MusicGlowView: NSViewRepresentable {
    var bundleID: String?  // nil = not playing → stand still (without a song: fade out) and stop listening
    var hasSong = false, isSeen = true
    var artwork: NSImage?
    var style = GlowStyle.wave
    var ambientSpeed: Double?  // nil = it moves with the music
    var follows = GlowMove.beat
    var amount = 0.18, reach = 0.48, reaction = 0.5, snap = 0.15
    var background = BackgroundColor.album  // a picked background color also colors the glow
    var volume = 1.0, speed = 1.0
    /// A small picture of the style: runs by itself and never listens to audio.
    var isPreview = false
    private var isPretending: Bool { isPreview || Demo.coverPath != nil }
    var previewColors: GlowPalette?

    final class Coordinator {
        let renderer = MusicGlowRenderer(device: MTLCreateSystemDefaultDevice())
        let capture = AudioCapture()
        var artwork: NSImage?
        var background = BackgroundColor.album
        var colored = false
        init() { capture.onFeatures = { [weak renderer] in renderer?.features = $0 } }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> LogicalMTKView {
        let view = LogicalMTKView(frame: .zero, device: context.coordinator.renderer?.device)
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.layer?.isOpaque = false
        view.framebufferOnly = true
        view.autoResizeDrawable = false
        view.delegate = context.coordinator.renderer
        return view
    }

    func updateNSView(_ view: LogicalMTKView, context: Context) {
        let c = context.coordinator
        guard let renderer = c.renderer else { return }
        guard isSeen else { c.capture.reconcile(bundleID: nil); view.isPaused = true; return }
        renderer.style = style
        renderer.ambientSpeed = ambientSpeed.map(Float.init)
        renderer.shapeSpeed = Float(speed)
        renderer.follows = follows
        if view.isPicture != isPreview { view.isPicture = isPreview }
        renderer.pretendsToHear = isPretending
        renderer.hearsDemo = !isPreview
        renderer.picked = SIMD4(Float(amount), Float(reach), Float(reaction), Float(snap))
        c.capture.volume = volume
        if !isPretending, c.capture.reconcile(bundleID: bundleID) { renderer.waits = true }
        if bundleID == nil { renderer.waits = false }
        renderer.playing = isPreview || ambientSpeed != nil || bundleID != nil
        renderer.holds = hasSong
        renderer.wake(view)
        if let previewColors { renderer.palette.set(previewColors, at: CACurrentMediaTime(), over: c.colored ? 1 : 0); c.colored = true; return }
        // No artwork (the gap between songs) keeps the last album's colors instead of flashing the blue fallback.
        let picked = background != c.background
        guard picked || (artwork != nil && artwork !== c.artwork) else { return }
        c.background = background
        c.artwork = artwork ?? c.artwork
        let palette = background != BackgroundColor.album ? BackgroundColor.glow(of: background)
            : c.artwork.flatMap(Self.rgba).map { GlowPalette.extract(rgba: $0) } ?? .fallback
        renderer.wake(view, for: 6)
        renderer.palette.set(palette, at: CACurrentMediaTime(), over: !c.colored ? 0 : picked ? 1 : 5)
        // Just turned on: start in the right color (it faded in from the blue fallback). After that, the background's lengths.
        c.colored = true
    }

    static func dismantleNSView(_ view: LogicalMTKView, coordinator: Coordinator) {
        coordinator.capture.stop()
        view.isPaused = true
    }

    /// Artwork downscaled to 48×48 RGBA for the palette extractor.
    private static func rgba(_ image: NSImage) -> [UInt8]? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixels = [UInt8](repeating: 0, count: 48 * 48 * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 48 * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 48, height: 48))
            return true
        }
        return drawn ? pixels : nil
    }
}
