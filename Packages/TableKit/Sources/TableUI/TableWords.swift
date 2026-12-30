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
    /// What a tap on the hero's health line does, for VoiceOver.
    let opensSheet: String
    /// The dock's line while unread text waits under it, and while his moves would cover some (decision 41).
    let readOn: String
    let yourTurn: String
    /// The way on from a story that can't be opened any more.
    let newStory: String
    /// The table's own words (`words.json`), for the lines the table now names: the dock field's
    /// prompt, the told line after the main move, "unconscious", "Turn the page", "what was rolled".
    private var table = Words("en")
    var typeHere: String { table.text("ui.page.typeHere") }
    var orWrite: String { table.text("ui.page.orOwn") }
    var mainMade: String { table.text("ui.page.mainMoveMade") }
    var mainMadeAlone: String { table.text("ui.page.mainMoveMadeAlone") }
    var unconscious: String { table.text("ui.page.unconscious") }
    var turnPage: String { table.text("ui.page.turnPage") }
    var whatRolled: String { table.text("ui.page.whatWasRolled") }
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
        table = Words(language)
    }

    private init(_ frame: [String], people: [String], states: [String: String]) {
        (map, settings, leave, send, rollNo) = (frame[0], frame[1], frame[2], frame[3], frame[4])
        (back, questionWaiting, mapUnopened, opensSheet) = (frame[5], frame[6], frame[7], frame[8])
        (readOn, yourTurn, newStory) = (frame[9], frame[10], frame[11])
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
            "Opens the sheet", "Read on", "Your turn", "New story",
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
            "Открывает лист", "Читать дальше", "Твой ход", "Новая история",
        ],
        people: ["С тобой идут", "Встречались", "Нет в живых", "Только слышали", "Последняя встреча: {0}.", "Помнит"],
        states: [
            "here": "Сейчас рядом с тобой.", "unconscious": "Лежит без сознания.", "elsewhere": "Сейчас не рядом.",
            "companion": "Идёт с тобой.",
            "heard": "Это имя пока только на слуху.", "dead": "Нет в живых.",
            "health.unhurt": "Серьёзных ран не видно.", "health.bloodied": "Тяжёлые раны, но ещё на ногах.",
            "health.down": "Лежит без сознания.",
        ])
}

/// Where someone stands, for VoiceOver on Who's where: in reach or not, how far and which way from the hero.
extension TableWords {
    func whereFrom(_ hero: YardToken, x: Double, y: Double, reach: Double) -> String {
        let (dx, dy) = (x - hero.x, hero.y - y)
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
