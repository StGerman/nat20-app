import TableUI
import UIKit

/// What the iPhone plays for each moment (design §8.1, decision 59).
extension Hand {
    /// Kept between the moments, so that the die's is ready on the frame it stops.
    private static let die = UIImpactFeedbackGenerator(style: .medium)

    static let phone = Hand { what in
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
