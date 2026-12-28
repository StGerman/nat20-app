import SwiftUI
import TableUI
import UIKit

/// What the iPhone plays for each moment (design §8.1, decision 59).
extension Hand {
    /// Kept between the moments, so that the die's is ready on the frame it stops.
    private static let die = UIImpactFeedbackGenerator(style: .medium)

    static let phone = Hand { what in
        if Hooks.testing { Played.shared.moments.append("\(what)") }
        switch what {
        case .question: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .die: die.impactOccurred()
        case .wound: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .signed, .code: UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    /// A die has started to turn.
    func awaitDie() {
        if on { Self.die.prepare() }
    }
}

/// What the hand was given, for a UI test: a simulator has no vibration to look at.
@MainActor @Observable private final class Played {
    static let shared = Played()
    var moments: [String] = []
}

/// The moments played since the launch, in order, as a mark no one sees. Under a UI test only.
struct PlayedMark: View {
    var body: some View {
        if Hooks.testing {
            Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(Played.shared.moments.joined(separator: " "))
                .accessibilityIdentifier("hand.played")
        }
    }
}
