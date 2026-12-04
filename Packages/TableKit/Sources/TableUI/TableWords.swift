/// The table's own frame words that the table does not send (picture-book design §9, spec §7), in the
/// table's language. Each goes to Vera before Stas.
public struct TableWords: Sendable {
    public let map: String
    public let settings: String
    public let leave: String
    public let send: String
    public let developer: String
    let rollNo: String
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
        (map, settings, leave, send, developer, rollNo) = (frame[0], frame[1], frame[2], frame[3], frame[4], frame[5])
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
        ["Map", "Settings", "Leave the table", "Send", "Dev", "Roll no. {0}"],
        people: ["With you", "You have met", "No longer alive", "Only heard of", "Last seen at {0}.", "Remembers"],
        states: [
            "here": "Here with you now.", "unconscious": "Lying unconscious.", "elsewhere": "Not here now.",
            "companion": "Travels with you.",
            "heard": "You have only heard this name.", "dead": "No longer alive.",
            "health.unhurt": "No serious wounds to be seen.", "health.bloodied": "Badly hurt, but still on their feet.",
            "health.down": "Lying unconscious.",
        ])
    static let russian = TableWords(
        ["Карта", "Настройки", "Встать из-за стола", "Отправить", "Dev", "Бросок № {0}"],
        people: ["С вами идут", "Вы встречали", "Нет в живых", "Только слышали", "Последняя встреча: {0}.", "Помнит"],
        states: [
            "here": "Сейчас рядом с вами.", "unconscious": "Лежит без сознания.", "elsewhere": "Сейчас не рядом.",
            "companion": "Идёт с вами.",
            "heard": "Вы только слышали это имя.", "dead": "Нет в живых.",
            "health.unhurt": "Серьёзных ран не видно.", "health.bloodied": "Тяжёлые раны, но ещё на ногах.",
            "health.down": "Лежит без сознания.",
        ])
}
