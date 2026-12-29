import SwiftUI

struct MorphingText: View {  // the letter both texts have glides, the rest blurs over one by one. After torph (MIT, Lochie Axon)
    let text: String, shared: Character, isUnderlined: Bool  // shared: once in each text
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var letters: [(id: String, at: Int, letter: String)] {
        text.enumerated().map { at, letter in (letter == shared ? "shared" : "\(text)\(at)", at, String(letter)) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(letters, id: \.id) { letter in
                Text(verbatim: letter.letter).fixedSize()
                    .transition(.asymmetric(insertion: change.animation(.easeOut(duration: 0.32).delay(0.1 + Double(letter.at) * 0.014)),
                                            removal: change.animation(.easeOut(duration: 0.2).delay(Double(letter.at) * 0.006))))
            }
        }
        .overlay(alignment: .bottom) {
            Capsule().fill(.white.opacity(0.5)).frame(height: 1).offset(y: 1)
                .animation(isUnderlined ? .spring(response: 0.5, dampingFraction: 0.9).delay(0.22) : .easeOut(duration: 0.12)) {
                    $0.scaleEffect(x: isUnderlined ? 1 : 0).opacity(isUnderlined ? 1 : 0)
                }
        }
        .accessibilityElement().accessibilityLabel(text)
    }

    private var change: AnyTransition {
        reduceMotion ? .opacity : .modifier(active: Softened(amount: 1), identity: Softened(amount: 0))
    }
}

private struct Softened: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View { content.blur(radius: 5 * amount).scaleEffect(1 - 0.35 * amount).opacity(1 - amount) }
}
