import AppKit

enum PlaybackWindow {
    static func displays(for pid: pid_t) -> Set<CGDirectDisplayID>? {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        var foreground: [CGRect] = []
        return Set(windows.compactMap { window -> CGDirectDisplayID? in
            guard let owner = window[kCGWindowOwnerPID as String] as? pid_t,
                  window[kCGWindowLayer as String] as? Int == 0,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds), !frame.isEmpty else { return nil }
            if owner != pid {
                foreground.append(frame)
                return nil
            }
            var display: CGDirectDisplayID = 0, count: UInt32 = 0
            let center = CGPoint(x: frame.midX, y: frame.midY)
            guard !foreground.contains(where: { $0.contains(center) }),
                  CGGetDisplaysWithPoint(center, 1, &display, &count) == .success, count > 0 else { return nil }
            return display
        })
    }

    static func shouldHide(wasHidden: Bool, before: Set<CGDirectDisplayID>?, after: Set<CGDirectDisplayID>?) -> Bool {
        if wasHidden { return true }
        guard let before, let after else { return false }
        return !after.isSubset(of: before)
    }
}
