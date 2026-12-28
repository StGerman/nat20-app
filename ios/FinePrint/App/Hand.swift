import Foundation
import TableUI
import UIKit

/// The phone's vibrations (design §8.1, decision 59): one switch in Settings for all of them.
@MainActor enum Hand {
    /// Kept between the moments, so that the die's is ready on the frame it stops.
    private static let die = UIImpactFeedbackGenerator(style: .medium)

    private static var on: Bool { UserDefaults.standard.object(forKey: Preferences.vibrate) as? Bool ?? true }

    static func feel(_ what: Vibration) {
        guard on else { return }
        switch what {
        case .question: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .die: die.impactOccurred()
        case .wound: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .signed, .code: UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    /// A die has started to turn.
    static func awaitDie() {
        if on { die.prepare() }
    }
}
