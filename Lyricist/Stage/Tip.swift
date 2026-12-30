import SwiftUI

/// A small name that shows when the pointer rests on something. Each one waits; in the settings only the first.
struct Tip {
    enum Place { case below, inside, beside }
    let text: String, place: Place, target: Anchor<CGRect>

    struct Key: PreferenceKey {
        static var defaultValue: Tip? { nil }
        static func reduce(value: inout Tip?, nextValue: () -> Tip?) { value = nextValue() ?? value }
    }

    fileprivate struct Source: ViewModifier {
        let text: String, place: Place, isOn: Bool
        @Environment(\.tipsFollow) private var follows
        @State private var isHovering = false
        @State private var isShown = false
        @State private var press: Any?
        @State private var id = UUID()
        @MainActor private static var open: UUID?, closedAt = Date.distantPast  // whose tip is there, or when the last one went
        @MainActor private static var pressedAt: NSPoint?  // no tip until the pointer moves on, even over what the click brought in

        func body(content: Content) -> some View {
            content
                .anchorPreference(key: Key.self, value: .bounds) { isShown && isOn ? Tip(text: text, place: place, target: $0) : nil }
                .onHover {
                    isHovering = $0 && Self.pressedAt != NSEvent.mouseLocation
                    forget()
                    guard $0 else { return }
                    press = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
                        (isHovering, Self.pressedAt) = (false, NSEvent.mouseLocation)
                        return event
                    }
                }
                .onDisappear { forget(); close() }
                .task(id: isHovering) {
                    isShown = false
                    close()
                    guard isHovering else { return }
                    let isNext = follows && (Self.open != nil || Date.now.timeIntervalSince(Self.closedAt) < 0.4)
                    if !isNext, (try? await Task.sleep(for: .seconds(follows ? 0.5 : 1.2))) == nil { return }
                    (isShown, Self.open) = (true, id)
                }
        }

        private func close() { if Self.open == id { (Self.open, Self.closedAt) = (nil, .now) } }

        private func forget() {
            if let press { NSEvent.removeMonitor(press) }
            press = nil
        }
    }
}

extension EnvironmentValues { @Entry var tipsFollow = false }  // once one tip is open, the next shows at once

/// Draws the tips of everything inside, above all of it and never past its edge.
struct TipLayer: ViewModifier {
    func body(content: Content) -> some View {
        content.overlayPreferenceValue(Tip.Key.self) { tip in
            GeometryReader { geo in
                ZStack {
                    if let tip {
                        let target = geo[tip.target]
                        let y = switch tip.place { case .below: target.maxY + 17; case .inside: target.maxY - 28; case .beside: target.midY }
                        TipLabel(text: tip.text)
                            .alignmentGuide(.leading) { size in
                                let x = tip.place == .beside ? target.minX - size.width - 32 : target.midX - size.width / 2
                                return -min(max(8, x), geo.size.width - size.width - 8)
                            }
                            .alignmentGuide(.top) { $0.height / 2 - y }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .id(tip.text)
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.12), value: tip?.text)
            }
            .allowsHitTesting(false)
        }
    }
}

struct TipLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(.white)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 9).frame(height: 24)
            .glass(in: .capsule, shade: 0.4)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The quiet white fill of a small button, a little brighter under the pointer.
private struct QuietFill<S: Shape>: ViewModifier {
    let shape: S
    @State private var isHovering = false
    func body(content: Content) -> some View {
        content
            .background(.white.opacity(isHovering ? 0.22 : 0.12), in: shape)
            .contentShape(shape)
            .onHover { isHovering = $0 }
            .animation(.easeOut(duration: 0.15), value: isHovering)
    }
}

extension View {
    func tip(_ text: String, _ place: Tip.Place = .below, isOn: Bool = true) -> some View { modifier(Tip.Source(text: text, place: place, isOn: isOn)) }

    /// Liquid Glass, darkened so white text stays readable on any cover.
    @ViewBuilder func glass(in shape: some Shape, shade: Double) -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular.tint(.black.opacity(shade)), in: shape)
        } else {
            background(.black.opacity(shade), in: shape).background(.ultraThinMaterial, in: shape)
                .overlay { shape.stroke(.white.opacity(0.1)) }
        }
    }
    func quietFill(_ shape: some Shape) -> some View { modifier(QuietFill(shape: shape)) }
}

/// Every button: grows or lights up a little under the pointer, gives a little when pressed.
struct Press: ButtonStyle {
    var lift = 1.0, rest = 1.0, press = 0.94

    func makeBody(configuration: Configuration) -> some View { Label(configuration: configuration, lift: lift, rest: rest, press: press) }

    private struct Label: View {
        let configuration: Configuration, lift, rest, press: Double
        @State private var isOver = false
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        private var isHovering: Bool { isOver && isEnabled }
        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && press < 1 ? press : isHovering && !reduceMotion ? lift : 1)
                .opacity(isHovering ? 1 : rest)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovering)
                .onHover { isOver = $0 }
                .geometryGroup()  // or a button let go while its page starts to scroll makes the whole trip in these 0.12 s
        }
    }
}
