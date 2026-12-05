import Foundation
import Screen

/// The table's own frame words that the table does not send (picture-book design §9, spec §7), in the
/// table's language. Each goes to Vera before Stas.
public struct TableWords: Sendable {
    public let map: String
    public let settings: String
    public let leave: String
    public let send: String
    let rollNo: String
    /// A pick's way out, and what VoiceOver hears for the bar's dots.
    let back: String
    let questionWaiting: String
    let mapUnopened: String
    /// The dock field's prompt (Stas 2026-12-05, after Vera looked for a microphone at "say"): with no
    /// moves above it, and under the table's moves. A table PR moves them into `words.json`.
    let typeHere: String
    let orWrite: String
    /// After the turn's main move (decision 32), the reader's page turn (34) and the rolls (35): words
    /// Vera read; a table PR moves them into `words.json`.
    let mainMade: String
    let timeForSmall: String
    let unconscious: String
    let turnPage: String
    let whatRolled: String
    /// «Люди»'s groups and a person's card, word for word the table's `PEOPLE_WORDS` (`ui/people.ts`),
    /// which `words.json` does not carry yet: a table PR adds them there, and these come from it.
    let withYou: String
    let met: String
    let dead: String
    let heard: String
    let lastSeen: String
    let remembers: String
    let states: [String: String]

    public init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(_ frame: [String], people: [String], states: [String: String]) {
        (map, settings, leave, send, rollNo) = (frame[0], frame[1], frame[2], frame[3], frame[4])
        (back, questionWaiting, mapUnopened) = (frame[5], frame[6], frame[7])
        (typeHere, orWrite) = (frame[8], frame[9])
        (mainMade, timeForSmall, unconscious) = (frame[10], frame[11], frame[12])
        (turnPage, whatRolled) = (frame[13], frame[14])
        (withYou, met, dead, heard, lastSeen, remembers) = (people[0], people[1], people[2], people[3], people[4], people[5])
        self.states = states
    }

    /// "Roll no. 11", «Бросок № 11»: never the bare id (decision 0098); the log keeps `r11`.
    public func roll(_ id: String) -> String {
        rollNo.replacingOccurrences(of: "{0}", with: Self.number(id))
    }

    /// The short mark after the first of many: "no. 12", «№ 12».
    public func rollNumber(_ id: String) -> String {
        let short = rollNo.range(of: "no. {0}") != nil ? "no. {0}" : "№ {0}"
        return short.replacingOccurrences(of: "{0}", with: Self.number(id))
    }

    private static func number(_ id: String) -> String {
        id.hasPrefix("r") ? String(id.dropFirst()) : id
    }

    static let english = TableWords(
        [
            "Map", "Settings", "Leave the table", "Send", "Roll no. {0}", "Back", "A question is waiting", "Not opened yet",
            "What do you do? Type it here", "Or write your own",
            "Your main move this turn is made.", "You still have time for something small.", "unconscious",
            "Turn the page", "what was rolled",
        ],
        people: ["With you", "You have met", "No longer alive", "Only heard of", "Last seen at {0}.", "Remembers"],
        states: [
            "here": "Here with you now.", "unconscious": "Lying unconscious.", "elsewhere": "Not here now.",
            "companion": "Travels with you.",
            "heard": "You have only heard this name.", "dead": "No longer alive.",
            "health.unhurt": "No serious wounds to be seen.", "health.bloodied": "Badly hurt, but still on their feet.",
            "health.down": "Lying unconscious.",
        ])
    static let russian = TableWords(
        [
            "Карта", "Настройки", "Встать из-за стола", "Отправить", "Бросок № {0}", "Назад", "Ждёт вопрос", "Ещё не открыта",
            "Что ты делаешь? Напиши здесь", "Или напиши своими словами",
            "Главное дело этого хода сделано.", "Осталось время на что-то небольшое.", "без сознания",
            "Перевернуть страницу", "что выпало",
        ],
        people: ["С вами идут", "Вы встречали", "Нет в живых", "Только слышали", "Последняя встреча: {0}.", "Помнит"],
        states: [
            "here": "Сейчас рядом с вами.", "unconscious": "Лежит без сознания.", "elsewhere": "Сейчас не рядом.",
            "companion": "Идёт с вами.",
            "heard": "Вы только слышали это имя.", "dead": "Нет в живых.",
            "health.unhurt": "Серьёзных ран не видно.", "health.bloodied": "Тяжёлые раны, но ещё на ногах.",
            "health.down": "Лежит без сознания.",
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
