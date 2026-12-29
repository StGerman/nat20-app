import SwiftUI
import TableUI

/// The few choices kept across launches (spec §5.4), in `UserDefaults`.
enum Preferences {
    static let appearance = "appearance"
    static let vibrate = Hand.key
    static let developer = "developer"
    static let voice = "voice"
    static let textSpeed = "textSpeed"
    static let animationSpeed = "animationSpeed"
    static let lightEndTurn = "lightEndTurn"
    /// The developer's, until Stas has chosen how the die's tile comes in (design decision 61).
    static let dieInPlace = "dieInPlace"

    /// "As on the phone", "Light", "Dark".
    enum Appearance: String, CaseIterable {
        case phone, light, dark

        var scheme: ColorScheme? {
            switch self {
            case .phone: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    /// On in a debug build by default; seven taps on Version turn it on in any build (spec D1).
    static var developerByDefault: Bool {
        #if DEBUG
            return true
        #else
            return false
        #endif
    }
}
