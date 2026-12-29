import AVFoundation
import SwiftUI

/// A silent video that starts over by itself. Clear until its first frame is there, so the still cover shows through.
struct LoopingVideo: NSViewRepresentable {
    let file: URL
    let isPlaying: Bool
    var isShown = true  // fades by itself, slowly: the still cover is often another picture

    func makeNSView(context: Context) -> VideoView { VideoView(file) }
    func updateNSView(_ view: VideoView, context: Context) {
        isPlaying ? view.player.play() : view.player.pause()
        view.isShown = isShown
    }

    final class VideoView: NSView {
        let player = AVQueuePlayer()
        private let looper: AVPlayerLooper
        private let picture = AVPlayerLayer()
        private var ready: NSKeyValueObservation?
        var isShown = true { didSet { if isShown != oldValue { fade() } } }

        init(_ file: URL) {
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: file))
            super.init(frame: .zero)
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            picture.player = player
            picture.videoGravity = .resizeAspectFill
            picture.opacity = 0
            wantsLayer = true
            layer?.addSublayer(picture)
            ready = picture.observe(\.isReadyForDisplay) { [weak self] _, _ in DispatchQueue.main.async { self?.fade() } }
        }

        private func fade() {
            CATransaction.begin()
            CATransaction.setAnimationDuration(isShown ? 0.8 : NowPlaying.coverFade)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
            picture.opacity = isShown && picture.isReadyForDisplay ? 1 : 0
            CATransaction.commit()
        }
        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            picture.frame = bounds
            CATransaction.commit()
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }  // clicks belong to the cover
    }
}
