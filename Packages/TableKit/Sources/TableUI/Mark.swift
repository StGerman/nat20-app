import SwiftUI

/// The sixteen Lucide marks of the design system (decision 0098), drawn in the text's colour and never
/// without their word.
public enum Mark: String, CaseIterable, Sendable {
    case bookOpen = "book-open"
    case map
    case landPlot = "land-plot"
    case mapPin = "map-pin"
    case users
    case scrollText = "scroll-text"
    case coins, footprints, tent, sunrise, moon, swords, shield
    case heartPulse = "heart-pulse"
    case flaskRound = "flask-round"
    case lock
    // The fight turn's six (design §9, 2026-12-05).
    case sword, sparkles, hand, hourglass, ellipsis, handshake
    // "What was rolled" (design §7.2, decision 35).
    case dice5 = "dice-5"
    // The "Go" pick's four (design §7.1, decision 37).
    case arrowLeft = "arrow-left"
    case doorOpen = "door-open"
    case check, zap
    // The hero's health line (design §7.1, decision 39): the one mark that is filled.
    case heart
    // The Narrator's quill, while he thinks and as he writes (design §7.1 and §7.2, decision 38).
    case feather
    // The bag's two (docs/inventory-design.md §4.2, §4.3).
    case search, backpack
    // What is heard or seen at a place of the yard (design §7.3, decision 63).
    case audioLines = "audio-lines"
    case picture = "image"

    /// The mark for a kind of move (`about.id`), `hand` for one the app does not know (design §7.1).
    public static func move(_ kind: String?, heals: Bool = false) -> Mark {
        let id = kind ?? ""
        // Healing, as the table marks it: a potion's flask, else the pulse.
        if heals { return id.contains("potion") || id.hasPrefix("use/") ? .flaskRound : .heartPulse }
        if id == "accept_surrender" { return .handshake }
        if id == "fight_on" { return .swords }
        if id.contains("potion") || id.hasPrefix("use/") { return .flaskRound }
        if id == "dodge" || id.contains("defend") || id.contains("shield") { return .shield }
        if id == "move" || id == "dash" || id == "disengage" { return .footprints }
        if id.hasPrefix("spell") || id.hasPrefix("cast") || id.contains("cantrip") { return .sparkles }
        if id.contains("attack") || id.hasPrefix("melee") || id.hasPrefix("ranged") { return .sword }
        if id == "end_turn" { return .hourglass }
        return .hand
    }

    /// The mark for what a walk is for (`go.purpose`), a pin for one the app does not know.
    static func going(_ purpose: String) -> Mark {
        switch purpose {
        case "foe": .swords
        case "friend": .users
        case "thing": .shield
        case "step_back": .arrowLeft
        case "way_out": .doorOpen
        default: .mapPin
        }
    }

    public var image: Image {
        // Never without its word, so the word is what VoiceOver reads.
        Image(decorative: "Marks/\(rawValue)", bundle: .module).renderingMode(.template)
    }
}

/// A mark over its word, as the bottom bar shows them.
struct MarkOverWord: View {
    let mark: Mark
    let word: String
    /// Something new waits on that page: a dot on the mark's own corner.
    var dot = false

    var body: some View {
        VStack(spacing: 2) {
            mark.image.resizable().frame(width: 22, height: 22)
                .overlay(alignment: .topTrailing) {
                    if dot { Circle().fill(Theme.accent).frame(width: 7, height: 7).offset(x: 5, y: -2) }
                }
            Text(word).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}
