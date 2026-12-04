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
