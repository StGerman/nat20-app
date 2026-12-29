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

/// What the hand and the ear were given, for a UI test: a simulator has no vibration to look at, and its tests
/// have no ear.
@MainActor @Observable final class Played {
    static let shared = Played()
    var moments: [String] = []
    var sounds: [String] = []
}

/// The moments and the sounds played since the launch, in order, as two marks no one sees. Under a UI test only.
struct PlayedMark: View {
    var body: some View {
        if Hooks.testing {
            HStack(spacing: 0) {
                mark(Played.shared.moments, "hand.played")
                mark(Played.shared.sounds, "sounds.played")
            }
        }
    }

    private func mark(_ played: [String], _ name: String) -> some View {
        Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(played.joined(separator: " "))
            .accessibilityIdentifier(name)
    }
}
