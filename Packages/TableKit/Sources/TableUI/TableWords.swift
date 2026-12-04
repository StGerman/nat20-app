/// The table's own frame words that the table does not send (picture-book design §9, spec §7), in the
/// table's language. Each goes to Vera before Stas.
public struct TableWords: Sendable {
    public let map: String
    public let settings: String
    public let leave: String
    public let send: String
    public let developer: String
    let rollNo: String

    public init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(map: String, settings: String, leave: String, send: String, developer: String, rollNo: String) {
        (self.map, self.settings, self.leave, self.send, self.developer, self.rollNo) = (map, settings, leave, send, developer, rollNo)
    }

    /// "Roll no. 11", «Бросок № 11»: never the bare id (decision 0098); the log keeps `r11`.
    public func roll(_ id: String) -> String {
        let number = id.hasPrefix("r") ? String(id.dropFirst()) : id
        return rollNo.replacingOccurrences(of: "{0}", with: number)
    }

    static let english = TableWords(
        map: "Map", settings: "Settings", leave: "Leave the table", send: "Send", developer: "Dev", rollNo: "Roll no. {0}")
    static let russian = TableWords(
        map: "Карта", settings: "Настройки", leave: "Встать из-за стола", send: "Отправить", developer: "Dev", rollNo: "Бросок № {0}")
}
