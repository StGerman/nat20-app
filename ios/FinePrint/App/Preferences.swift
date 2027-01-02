import Cloud
import Foundation
import Seat
import SwiftUI
import TableUI

/// The few choices kept across launches (spec §5.4), in `UserDefaults`.
enum Preferences {
    static let appearance = "appearance"
    static let vibrate = Hand.key
    static let developer = "developer"
    static let voice = "voice"
    /// The Narrator's model and how hard the companions think; the table's own while absent.
    static let narratorModel = "narratorModel"
    static let playersEffort = "playersEffort"
    static let textSpeed = "textSpeed"
    static let animationSpeed = "animationSpeed"
    static let lightEndTurn = "lightEndTurn"
    /// The language the next story in the cloud is told in; the phone's while absent.
    static let storyLanguage = "storyLanguage"

    static var languageOfStories: Lobby.Language {
        let kept = UserDefaults.standard.string(forKey: storyLanguage).map(Lobby.Language.init(rawValue:))
        return kept ?? (Words.isRussian ? .ru : .en)
    }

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

    /// How the player asked the table's agents to think, as the table is told it.
    static var minds: Wire.PageMessage {
        let kept = UserDefaults.standard
        return .minds(
            .init(
                narratorModel: kept.string(forKey: narratorModel),
                playersEffort: kept.string(forKey: playersEffort).map(Wire.PlayersEffort.init(rawValue:))))
    }

    /// The Narrator's voice, as the table is told it.
    static var voiceChoice: Wire.PageMessage {
        let kept = UserDefaults.standard.string(forKey: voice).map(Wire.NarratorVoice.init(rawValue:))
        return .voice(.init(voice: kept ?? .plain))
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
