// The scrolling lyrics. From Lyric Fever (MIT, Avi Wadhwa), changed: hover, click to seek, word fill, scaling.
// Frame-based AppKit on purpose: Auto Layout labels inside SwiftUI loop on updateConstraints.

import AppKit
import SwiftUI

// MARK: - Constants / font helpers

// shortcut: one shared scale for every lyrics view (there is only the one fullscreen window); pass it per view if that changes.
private var lyricScale: CGFloat = 1
private var lyricSongTimeMS: () -> Double = { 0 }  // word fill follows the player clock (frozen while paused)
private var primaryFont:     NSFont { lyricFont(scale: lyricScale) }
private func lyricFont(scale: CGFloat) -> NSFont { NSFont.boldSystemFont(ofSize: 40 * scale) }
private var cellPad:    CGFloat { 20 * lyricScale }
private var trailInset: CGFloat { 100 * lyricScale }

private struct Measure: Hashable { let text: String, points: CGFloat, width: CGFloat }
private var measured: [Measure: NSSize] = [:]

/// Size of a single wrapped text block at a given width. Remembered: measuring every line again on each line change dropped frames.
private func textSize(_ text: String, font: NSFont, width: CGFloat) -> NSSize {
    guard width > 0 else { return NSSize(width: 0, height: ceil(font.pointSize * 1.4)) }
    let key = Measure(text: text, points: font.pointSize, width: width)
    if let known = measured[key] { return known }
    let attrs: [NSAttributedString.Key: Any] = [.font: font]
    let rect = (text as NSString).boundingRect(
        with: NSSize(width: width, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attrs)
    let size = NSSize(width: ceil(rect.width), height: max(ceil(rect.height), ceil(font.pointSize * 1.2)))
    if measured.count > 1000 { measured = [:] }
    measured[key] = size
    return size
}

/// Total height for one lyric cell at the given cell width.
private func rowHeight(_ text: String, cellWidth: CGFloat) -> CGFloat {
    let textW = cellWidth - 2 * cellPad
    guard textW > 0 else { return cellPad * 2 + 50 }
    return max(textSize(text, font: primaryFont, width: textW).height + 2 * cellPad, 50)
}

// MARK: - Lyric cell view (fully frame-based — NO Auto Layout on labels)

class LyricCellView: NSView {
    // translatesAutoresizingMaskIntoConstraints stays TRUE (the default).
    // This prevents NSTextField from creating internal "content size" constraints
    // whose constant changes would propagate to SwiftUI's hosting view and loop.
    let primaryLabel = NSTextField(labelWithString: "")

    private var lastIsCurrentLine: Bool = false
    private var lastBlurRadius:    CGFloat = 0.0
    private var lastTargetAlpha:   CGFloat = 0.0
    private var baseBlurRadius:    CGFloat = 0.0

    // Spotify-style: hovering a line lights it up, clicking seeks to it. The document view says which line is hovered.
    /// Where the words are. The cell itself is as wide as the column.
    private(set) var textRect = NSRect.zero
    var onClick: (() -> Void)?
    private var isHovered = false
    private let hoverAlpha: CGFloat = 0.8

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Labels must not swallow the click; the words are the target.
        textRect.contains(convert(point, from: superview)) ? self : nil
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if textRect.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }

    // MARK: Word-by-word fill
    // Read off the player clock every frame, so pauses and seeks land on the right word.
    private var ticker: CADisplayLink?
    private var fill: LineFill?
    private var lit: [UInt8] = []
    private var tickedAt: CFTimeInterval = 0
    /// Set once the next line has started: this one's words fade together from where they are.
    private var leftAt: CFTimeInterval?
    private static let restAlpha: CGFloat = 0.35, fadeTime = 0.4

    private func startFill(_ newFill: LineFill) {
        stopFill()
        fill = newFill
        lit = [UInt8](repeating: 0, count: primaryLabel.stringValue.count)
        tickedAt = CACurrentMediaTime()
        renderFill(lit)
        ticker = (window?.screen ?? .main)?.displayLink(target: self, selector: #selector(tickFill))
        ticker?.add(to: .main, forMode: .common)
    }

    private func stopFill() {
        ticker?.invalidate()
        ticker = nil
        guard fill != nil else { return }
        (fill, leftAt, lit) = (nil, nil, [])
        let text = primaryLabel.stringValue
        primaryLabel.attributedStringValue = NSAttributedString(string: "")
        primaryLabel.stringValue = text
        primaryLabel.font = primaryFont
        primaryLabel.textColor = .white
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopFill() }  // the ticker holds on to the cell
    }

    @objc private func tickFill() {
        guard let fill else { return }
        // No letter goes all the way in under 0.1 s, so a seek or a late frame glides too.
        let now = CACurrentMediaTime(), step = min(255, (now - tickedAt) / 0.1 * 255)
        tickedAt = now
        let before = lit
        lit = zip(lit, fill.lit(at: lyricSongTimeMS(), count: lit.count)).map { UInt8(min(max(Double($1), Double($0) - step), Double($0) + step)) }
        guard let leftAt else {
            if lit != before { renderFill(lit) }
            return
        }
        let p = min((now - leftAt) / Self.fadeTime, 1)
        guard p < 1 else {
            stopFill()
            alphaValue = lastTargetAlpha  // plain white at this alpha looks the same as the faded words
            if isHovered { fadeToShownAlpha() }
            return
        }
        let left = 1 - p * p * (3 - 2 * p)
        renderFill(lit.map { UInt8(Double($0) * left) })
    }

    /// Sung characters are white, the rest dim.
    private func renderFill(_ lit: [UInt8]) {
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byWordWrapping
        let out = NSMutableAttributedString(), font = primaryFont
        var run = "", level: UInt8 = 0
        func close() {
            guard !run.isEmpty else { return }
            out.append(NSAttributedString(string: run, attributes: [
                .font: font,
                .foregroundColor: NSColor.white.withAlphaComponent(Self.restAlpha + (1 - Self.restAlpha) * Double(level) / 255),
                .paragraphStyle: para,
            ]))
            run = ""
        }
        for (i, ch) in primaryLabel.stringValue.enumerated() {
            let next = i < lit.count ? lit[i] : 0
            if next != level { close(); level = next }
            run.append(ch)
        }
        close()
        primaryLabel.attributedStringValue = out
    }

    func setHovered(_ hovered: Bool) {
        guard hovered != isHovered else { return }
        isHovered = hovered
        if lastIsCurrentLine { return }
        fadeToShownAlpha()
        lastBlurRadius = hovered ? 0 : baseBlurRadius
        applyBlur(radius: lastBlurRadius)
    }

    private func fadeToShownAlpha() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            self.animator().alphaValue = shownAlpha
        }
    }

    /// While words fill or fade, their own colors carry the brightness and the cell stays at 1.
    private var shownAlpha: CGFloat {
        if fill != nil { return 1 }
        return isHovered && !lastIsCurrentLine ? max(lastTargetAlpha, hoverAlpha) : lastTargetAlpha
    }

    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        primaryLabel.isBezeled = false
        primaryLabel.drawsBackground = false
        primaryLabel.isEditable = false
        primaryLabel.isSelectable = false
        primaryLabel.textColor = .white
        primaryLabel.maximumNumberOfLines = 0
        primaryLabel.lineBreakMode = .byWordWrapping
        primaryLabel.usesSingleLineMode = false
        addSubview(primaryLabel)
        applyFonts()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyFonts() {
        primaryLabel.font = primaryFont
        layoutLabels()
    }

    override func resizeSubviews(withOldSize _: NSSize) {
        layoutLabels()
    }

    func layoutLabels() {
        let textW = bounds.width - 2 * cellPad
        guard textW > 0 else { return }
        let size = textSize(primaryLabel.stringValue, font: primaryFont, width: textW)
        primaryLabel.frame = NSRect(x: cellPad, y: cellPad, width: textW, height: size.height)
        textRect = NSRect(x: cellPad, y: cellPad, width: size.width, height: size.height).insetBy(dx: -8 * lyricScale, dy: -6 * lyricScale)
    }

    func configure(primaryText: String, isCurrentLine: Bool,
                   blurRadius: CGFloat, animationDelay: Double = 0,
                   skipAnimations: Bool = false, fill newFill: LineFill? = nil) {
        // Re-setting the same text would wipe a running fill's colors for a frame.
        if primaryLabel.stringValue != primaryText {
            stopFill()
            primaryLabel.stringValue = primaryText
        }
        if let newFill, isCurrentLine {
            leftAt = nil
            if newFill != fill { startFill(newFill) }
        } else if fill != nil, !isCurrentLine, !skipAnimations {
            leftAt = leftAt ?? CACurrentMediaTime()
        } else {
            stopFill()
        }

        // Sung lines stay dim and blur with distance like the coming ones, and fade out the top through the view's edge mask.
        let baseAlpha: CGFloat = isCurrentLine ? 1.0 : Self.restAlpha
        lastTargetAlpha = baseAlpha
        baseBlurRadius = blurRadius
        let blurRadius = isHovered && !isCurrentLine ? 0 : blurRadius
        let focusChanged = isCurrentLine != lastIsCurrentLine
        lastIsCurrentLine = isCurrentLine
        let targetAlpha = shownAlpha

        let fromRadius = lastBlurRadius
        lastBlurRadius = blurRadius

        // Snap instantly when the caller requests no animation (song change, first lyric, etc.).
        // Exception: the currently-focused cell always animates so the unblur transition
        // is visible even on the nil → non-nil index transition.
        if skipAnimations && !isCurrentLine {
            alphaValue = targetAlpha
            applyBlur(radius: blurRadius)
            layoutLabels()
            return
        }

        if fill != nil {
            // Not faded in: the first word would be sung on a line that is still dark.
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0
                self.animator().alphaValue = 1
            }
            if fromRadius != blurRadius { animateBlur(from: fromRadius, to: blurRadius, duration: Self.fadeTime) }
        } else if focusChanged {
            let animDuration = Self.fadeTime
            DispatchQueue.main.asyncAfter(deadline: .now() + animationDelay) { [weak self] in
                guard let self else { return }
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = animDuration
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    self.animator().alphaValue = self.shownAlpha  // as it is now: the pointer may have left during the delay
                }
                guard self.lastBlurRadius == blurRadius else { return }
                if fromRadius != blurRadius {
                    self.animateBlur(from: fromRadius, to: blurRadius, duration: animDuration)
                } else {
                    self.applyBlur(radius: blurRadius)
                }
            }
        } else {
            alphaValue = targetAlpha
            if fromRadius != blurRadius { animateBlur(from: fromRadius, to: blurRadius, duration: Self.fadeTime) }
        }

        layoutLabels()
    }

    private func applyBlur(radius: CGFloat) {
        layer?.removeAnimation(forKey: "blurAnim")
        if radius > 0, let f = CIFilter(name: "CIGaussianBlur") {
            f.setValue(radius, forKey: kCIInputRadiusKey)
            layer?.filters = [f]
        } else {
            layer?.filters = []
        }
        layer?.rasterizationScale = window?.backingScaleFactor ?? 2
        layer?.shouldRasterize = radius > 0  // a line at rest is blurred once, not again in every frame of the glow behind it
    }

    private func animateBlur(from fromRadius: CGFloat, to toRadius: CGFloat, duration: CFTimeInterval) {
        guard let layer = layer else {
            applyBlur(radius: toRadius)
            return
        }
        let f = CIFilter(name: "CIGaussianBlur")!
        f.setValue(max(toRadius, 0.0), forKey: kCIInputRadiusKey)
        layer.shouldRasterize = false
        layer.filters = [f]

        let anim = CABasicAnimation(keyPath: "filters.CIGaussianBlur.inputRadius")
        anim.fromValue = fromRadius
        anim.toValue   = toRadius
        anim.duration  = duration
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.fillMode  = .forwards
        anim.isRemovedOnCompletion = false
        layer.add(anim, forKey: "blurAnim")

        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self, self.lastBlurRadius == toRadius else { return }
            self.applyBlur(radius: toRadius)
        }
    }
}

// MARK: - Document view (positions cells manually, no Auto Layout)

class LyricsDocumentView: NSView {
    override var isFlipped: Bool { true }

    var lyricViews:   [LyricCellView] = []
    var topPadding:    CGFloat = 0
    var bottomPadding: CGFloat = 0

    // One tracker for all lines. Lines that tracked themselves stayed lit when the lyrics scrolled away under a still pointer.
    private weak var hovered: LyricCellView?

    func hover(at point: NSPoint?) {
        let cell = point.flatMap { p in lyricViews.first { $0.textRect.contains(convert(p, to: $0)) } }
        guard cell !== hovered else { return }
        hovered?.setHovered(false)
        cell?.setHovered(true)
        hovered = cell
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseMoved(with event: NSEvent) { hover(at: convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { hover(at: nil) }

    /// Position every cell vertically within the current bounds width.
    override func layout() {
        super.layout()
        let w = bounds.width     // already accounts for the trailing inset set on frame
        guard w > 0 else { return }
        var y = topPadding
        for cell in lyricViews {
            let h = rowHeight(cell.primaryLabel.stringValue, cellWidth: w)
            cell.frame = NSRect(x: 0, y: y, width: w, height: h)
            y += h
        }
    }

    /// Total document height for the given clip-view width.
    func computeTotalHeight(clipWidth: CGFloat) -> CGFloat {
        let w = max(0, clipWidth - trailInset)
        var h = topPadding + bottomPadding
        for cell in lyricViews {
            h += rowHeight(cell.primaryLabel.stringValue, cellWidth: w)
        }
        return h
    }
}

// MARK: - Non-scrollable scroll view

class NonScrollableScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) { /* user scrolling disabled */ }
}

// MARK: - NSViewRepresentable

struct LyricsView: NSViewRepresentable {

    let lyrics:                  [LyricLine]
    let currentIndex:            Int?
    let padding:                 CGFloat
    var scale:                   CGFloat = 1
    var wordFill:                Bool = false
    var wordAtATime:             Bool = false
    var songTimeMS:              () -> Double = { 0 }
    var onSeek:                  (Int) -> Void = { _ in }

    static func centering(_ lines: [LyricLine], scale: CGFloat, width: CGFloat) -> CGFloat {  // how far to move the column so the words, not the column, are in the middle: one place for the whole song, long lines weigh more
        let room = max(0, width - 140 * scale), font = lyricFont(scale: scale)
        var sum: CGFloat = 0, squares: CGFloat = 0
        for line in lines {
            let wide = min(room, textSize(line.words, font: font, width: room).width)
            (sum, squares) = (sum + wide, squares + wide * wide)
        }
        let block = sum > 0 ? squares / sum : room
        return width / 2 - 20 * scale - block / 2
    }

    // MARK: Coordinator

    class Coordinator: NSObject {
        var scrollView:   NonScrollableScrollView!
        var documentView: LyricsDocumentView!
        var onSeek:       (Int) -> Void = { _ in }

        // Shadow copies for change detection
        var prevLyrics:            [LyricLine] = []
        var prevIndex:             Int?         = nil
        var prevIndexWasNil:       Bool         = true
        var prevPadding:           CGFloat      = 0
        var prevScale:             CGFloat      = 1
        var prevWordFill:          Bool         = false
        var prevWordAtATime:       Bool         = false
        /// Set when lyrics change so only the first async fires the pre-position logic.
        var pendingPrePosition:    Bool         = false

        /// Sync the document view's frame to match the clip view's current width
        /// and the computed content height.  Call this any time lyrics or clip
        /// width may have changed.
        func syncDocumentFrame() {
            guard let sv = scrollView, let dv = documentView else { return }
            let clipW = sv.contentView.bounds.width
            guard clipW > 0 else { return }
            let h = dv.computeTotalHeight(clipWidth: clipW)
            let newFrame = NSRect(x: 0, y: 0, width: clipW - trailInset, height: h)
            if dv.frame != newFrame {
                dv.frame = newFrame
                dv.needsLayout = true
                sv.reflectScrolledClipView(sv.contentView)
            }
        }

        @objc func clipViewResized(_ note: Notification) {
            syncDocumentFrame()
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    // MARK: makeNSView

    func makeNSView(context: Context) -> NonScrollableScrollView {
        let scrollView = NonScrollableScrollView()
        scrollView.hasVerticalScroller   = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground       = false
        scrollView.verticalScrollElasticity   = .none
        scrollView.horizontalScrollElasticity = .none

        let documentView = LyricsDocumentView()
        documentView.topPadding    = padding
        documentView.bottomPadding = padding
        // translatesAutoresizingMaskIntoConstraints = true (default) — fully frame-based,
        // no constraints that could propagate to SwiftUI's hosting view.
        scrollView.documentView = documentView

        let c = context.coordinator
        c.scrollView   = scrollView
        c.documentView = documentView

        // Watch clip-view frame changes (window resize) to keep document width in sync.
        scrollView.contentView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(
            c, selector: #selector(Coordinator.clipViewResized(_:)),
            name: NSView.frameDidChangeNotification,
            object: scrollView.contentView)

        return scrollView
    }

    // MARK: updateNSView

    func updateNSView(_ nsView: NonScrollableScrollView, context: Context) {
        let c = context.coordinator
        c.onSeek = onSeek
        lyricSongTimeMS = songTimeMS

        if padding != c.prevPadding {
            c.prevPadding = padding
            c.documentView.topPadding    = padding
            c.documentView.bottomPadding = padding
        }

        // Window resized enough to change the text size: restyle the cells (no animation).
        let scaleChanged = abs(scale - c.prevScale) > 0.01
        if scaleChanged {
            c.prevScale = scale
            lyricScale = scale
            for cell in c.documentView.lyricViews { cell.applyFonts() }
            c.documentView.needsLayout = true
        }

        let lyricsChanged      = lyrics != c.prevLyrics
        let indexBecameValid   = c.prevIndexWasNil && currentIndex != nil
        let suppressAnimations = lyricsChanged || indexBecameValid

        let isNextSong = lyricsChanged && c.documentView.lyricViews.first.map { $0.primaryLabel.stringValue != lyrics.first?.words } ?? false

        if lyricsChanged {
            c.prevLyrics = lyrics
            // On a song change the lyrics go empty first: keep the old cells so they fade out with the view.
            if !lyrics.isEmpty {
                c.pendingPrePosition = true    // arm the one-shot pre-position
                rebuildCells(coordinator: c)   // always instant inside rebuildCells
            }
        }

        let needsRefresh = lyricsChanged
            || currentIndex         != c.prevIndex
            || wordFill             != c.prevWordFill
            || wordAtATime          != c.prevWordAtATime
        
        // Capture before prevIndex is updated so we know if the index itself moved.
        let indexJustChanged = currentIndex != c.prevIndex && currentIndex != nil

        if needsRefresh {
            c.documentView.hover(at: nil)  // the lines move away from the pointer; it lights one again when it moves
            c.prevIndex             = currentIndex
            c.prevIndexWasNil       = currentIndex == nil
            c.prevWordFill          = wordFill
            c.prevWordAtATime       = wordAtATime
            refreshCells(coordinator: c, animated: !suppressAnimations)
        }

        // Sync document frame (content height may have changed).
        c.syncDocumentFrame()
        
        // For layout-only changes (word style, text size) correct the scroll
        // position synchronously — before AppKit renders — so the user never sees a jump.
        let layoutOnlyChange = (needsRefresh && !indexJustChanged && !lyricsChanged) || scaleChanged
        if layoutOnlyChange, let idx = currentIndex {
            c.documentView.layoutSubtreeIfNeeded()
            scrollToCenter(coordinator: c, index: idx, animated: false)
        }

        // Scroll after layout has settled.
        let targetIndex = currentIndex
        DispatchQueue.main.async { [c] in
            c.syncDocumentFrame()   // re-check now that real dimensions are known
            if let idx = targetIndex {
                // A lyric is active — clear any pending pre-position and scroll to it.
                c.pendingPrePosition = false
                self.scrollToCenter(coordinator: c, index: idx, animated: !isNextSong)  // the next song's lines start in place, not from where the last song ended
            } else if c.pendingPrePosition, !self.lyrics.isEmpty {
                // New song loaded, no lyric active yet.
                // Consume the flag immediately so only THIS async fires the pre-position.
                c.pendingPrePosition = false

                // Compute first cell's midY directly from topPadding + rowHeight so we
                // don't depend on cell.frame being laid out yet.
                let sv  = c.scrollView!
                let dv  = c.documentView!
                sv.layoutSubtreeIfNeeded()
                c.syncDocumentFrame()
                let clipW = sv.contentView.bounds.width
                let docW  = max(0, clipW - trailInset)
                guard docW > 0 else { return }

                let firstH = rowHeight(self.lyrics[0].words, cellWidth: docW)
                let cellMidY = dv.topPadding + firstH / 2
                let visH     = sv.contentView.bounds.height
                let anchor   = (visH - 150) / 2
                let targetY  = max(0, cellMidY - anchor)
                sv.contentView.scroll(to: NSPoint(x: 0, y: targetY))
                sv.reflectScrolledClipView(sv.contentView)
            }
            // currentIndex == nil but no pending pre-position → keep current scroll position.
        }
    }

    // MARK: Cell management

    private func rebuildCells(coordinator: Coordinator) {
        let dv = coordinator.documentView!
        for v in dv.lyricViews { v.removeFromSuperview() }
        dv.lyricViews = lyrics.indices.map { i in
            let cell = LyricCellView()
            cell.onClick = { [weak coordinator] in coordinator?.onSeek(i) }
            return cell
        }
        for v in dv.lyricViews { dv.addSubview(v) }
        dv.needsLayout = true  // lyrics as tall as the last ones don't resize the page, and the new lines would have no size
        refreshCells(coordinator: coordinator, animated: false)
    }

    private func refreshCells(coordinator: Coordinator, animated: Bool = true) {
        let count = lyrics.count
        for (i, view) in coordinator.documentView.lyricViews.enumerated() {
            guard i < count else { break }
            let element = lyrics[i]

            var fill: LineFill? = nil
            if wordFill, i == currentIndex {
                fill = LineFill(text: element.words, line: element,
                                nextStartMS: i + 1 < count ? lyrics[i + 1].startTimeMS : nil,
                                wordAtATime: wordAtATime)
            }

            let isPastLine = currentIndex.map { i < $0 } ?? false
            let distance   = currentIndex.map { abs(i - $0) } ?? 0
            let animDelay  = isPastLine ? 0 : min(Double(distance) * 0.05, 0.3)

            view.configure(
                primaryText:     element.words,
                isCurrentLine:   (i == currentIndex),
                blurRadius:      currentIndex == nil ? 6.0 : min(CGFloat(distance) * 1.5, 6.0),
                animationDelay:  animDelay,
                skipAnimations:  !animated,
                fill:            fill)
        }
    }

    // MARK: Scrolling

    private func scrollToCenter(coordinator: Coordinator, index: Int, animated: Bool) {
        let dv = coordinator.documentView!
        let sv = coordinator.scrollView!
        guard index < dv.lyricViews.count else { return }

        dv.layoutSubtreeIfNeeded()

        let cell  = dv.lyricViews[index]
        let cellY = cell.frame.midY          // document-view coordinates (flipped, top-down)
        let visH  = sv.contentView.bounds.height
        let docH  = dv.frame.height

        // Anchor the focused lyric at the vertical centre of the album art on the left panel.
        let belowAlbumArt: CGFloat = 150
        let anchor = (visH - belowAlbumArt) / 2

        let rawY  = cellY - anchor
        let targetY = max(0, min(rawY, max(0, docH - visH)))
        let target = NSPoint(x: 0, y: targetY)

        if animated {
            let scrollDelta = targetY - sv.contentView.bounds.origin.y

            sv.contentView.scroll(to: target)
            sv.reflectScrolledClipView(sv.contentView)

            // Only stagger if there's meaningful movement.
            guard abs(scrollDelta) > 1 else { return }

            let animDuration: CFTimeInterval = 0.42   // slightly longer to let the trail breathe
            let staggerDelay = 0.03

            // Animate only cells near the visible area (index ± 20).
            let lo = max(0, index - 20)
            let hi = min(dv.lyricViews.count - 1, index + 20)
            for i in lo...hi {
                let cellView = dv.lyricViews[i]
                guard let layer = cellView.layer else { continue }

                layer.removeAnimation(forKey: "staggerTranslation")

                // The outgoing line moves first, or the new one seems to push it.
                let epicenter = scrollDelta > 0 ? max(lo, index - 1) : min(hi, index + 1)
                let delay = min(Double(abs(i - epicenter)) * staggerDelay, 0.3)
                // Model is already at identity (final state).
                layer.transform = CATransform3DIdentity

                // Animate from old visual position (offset by scrollDelta) to identity.
                let anim = CABasicAnimation(keyPath: "transform.translation.y")
                anim.fromValue = scrollDelta   // where the cell appeared to be before the snap
                anim.toValue   = 0.0
                anim.beginTime = CACurrentMediaTime() + delay
                anim.duration  = animDuration
                anim.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0.8, 0.6, 1.0)
                anim.fillMode  = .backwards    // show fromValue before beginTime
                anim.isRemovedOnCompletion = true
                layer.add(anim, forKey: "staggerTranslation")
            }
        } else {
            sv.contentView.scroll(to: target)
            sv.reflectScrolledClipView(sv.contentView)
        }
    }
}
