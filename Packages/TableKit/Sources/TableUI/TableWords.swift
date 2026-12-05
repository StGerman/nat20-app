import Foundation
import Screen

/// The table's own frame words that the table does not send (picture-book design §9, spec §7), in the
/// table's language. Each goes to Vera before Stas.
public struct TableWords: Sendable {
    public let map: String
    public let settings: String
    public let leave: String
    public let send: String
    public let developer: String
    let rollNo: String
    /// A pick's way out, and what VoiceOver hears for the bar's dots.
    let back: String
    let questionWaiting: String
    let mapUnopened: String

    public init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(_ lines: [String]) {
        (map, settings, leave, send, developer, rollNo) = (lines[0], lines[1], lines[2], lines[3], lines[4], lines[5])
        (back, questionWaiting, mapUnopened) = (lines[6], lines[7], lines[8])
    }

    /// "Roll no. 11", «Бросок № 11»: never the bare id (decision 0098); the log keeps `r11`.
    public func roll(_ id: String) -> String {
        let number = id.hasPrefix("r") ? String(id.dropFirst()) : id
        return rollNo.replacingOccurrences(of: "{0}", with: number)
    }

    static let english = TableWords([
        "Map", "Settings", "Leave the table", "Send", "Dev", "Roll no. {0}", "Back", "A question is waiting", "Not opened yet",
    ])
    static let russian = TableWords([
        "Карта", "Настройки", "Встать из-за стола", "Отправить", "Dev", "Бросок № {0}", "Назад", "Ждёт вопрос", "Ещё не открыта",
    ])
}

/// Where someone stands, for VoiceOver on Who's where: in reach or not, how far and which way from the hero.
extension TableWords {
    func whereFrom(_ hero: YardToken, to other: YardToken, reach: Double) -> String {
        let (dx, dy) = (other.x - hero.x, hero.y - other.y)
        let feet = Int((dx * dx + dy * dy).squareRoot().rounded())
        let russian = rollNo.hasPrefix("Бросок")
        let ways =
            russian
            ? ["восток", "северо-восток", "север", "северо-запад", "запад", "юго-запад", "юг", "юго-восток"]
            : ["east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east"]
        let turn = (atan2(dy, dx) / (.pi / 4)).rounded()
        let way = ways[(Int(turn) + 8) % 8]
        let distance = russian ? "\(feet) фт, \(way)" : "\(feet) ft \(way)"
        guard reach > 0 else { return distance }
        let within = Double(feet) <= reach
        let reachWord = russian ? (within ? "в пределах хода" : "дальше хода") : (within ? "within reach" : "out of reach")
        return "\(distance), \(reachWord)"
    }
}
