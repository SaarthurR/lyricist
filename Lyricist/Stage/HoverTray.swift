import SwiftUI

struct HoverTray<Tray: View>: ViewModifier {
    enum Way { case up, down }
    let way: Way
    @Binding var isOpen: Bool
    var isHeld = false
    @ViewBuilder let tray: Tray
    @State private var isOver = false
    @State private var isOverTray = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var wantsOpen: Bool { isOver || isOverTray || isHeld }

    func body(content: Content) -> some View {
        content
            .onHover { isOver = $0 }
            .overlay(alignment: way == .up ? .bottom : .top) {
                if isOpen {
                    tray.glass(in: .capsule, shade: 0.4)
                        .onHover { isOverTray = $0 }
                        .padding(way == .up ? .bottom : .top, 40)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.85, anchor: way == .up ? .bottom : .top)))
                        .onDisappear { isOverTray = false }
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: isOpen)
            .task(id: wantsOpen) {
                guard (try? await Task.sleep(for: .seconds(wantsOpen ? 0.12 : 0.25))) != nil else { return }
                isOpen = wantsOpen
            }
            .onDisappear { isOpen = false }
    }
}
