/// The table's own frame words that the table does not send (picture-book design §9, spec §7), in the
/// table's language. Each goes to Vera before Stas.
public struct TableWords: Sendable {
    public let map: String
    public let settings: String
    public let leave: String
    public let send: String
    public let developer: String
    let rollNo: String
    /// «Люди»'s groups and a person's card (design §7.5); the table sends no words for them.
    let withYou: String
    let met: String
    let dead: String
    let heard: String
    let lastSeen: String
    let remembers: String

    public init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(_ frame: [String], people: [String]) {
        (map, settings, leave, send, developer, rollNo) = (frame[0], frame[1], frame[2], frame[3], frame[4], frame[5])
        (withYou, met, dead, heard, lastSeen, remembers) = (people[0], people[1], people[2], people[3], people[4], people[5])
    }

    /// "Roll no. 11", «Бросок № 11»: never the bare id (decision 0098); the log keeps `r11`.
    public func roll(_ id: String) -> String {
        let number = id.hasPrefix("r") ? String(id.dropFirst()) : id
        return rollNo.replacingOccurrences(of: "{0}", with: number)
    }

    static let english = TableWords(
        ["Map", "Settings", "Leave the table", "Send", "Dev", "Roll no. {0}"],
        people: ["With you", "You have met", "No longer alive", "Only heard of", "Last seen: {0}", "Remembers"])
    static let russian = TableWords(
        ["Карта", "Настройки", "Встать из-за стола", "Отправить", "Dev", "Бросок № {0}"],
        people: ["С вами", "Вы встречали", "Нет в живых", "Только слышали", "Последний раз: {0}", "Помнит"])
}
