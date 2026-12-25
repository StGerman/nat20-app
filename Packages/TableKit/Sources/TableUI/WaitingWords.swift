import Screen

/// The words for who is thinking (design §7.1 and §7.2, decision 38), in the table's language.
struct WaitingWords: Sendable {
    let narrator: String
    /// Beside the name on the story's waiting row.
    let isThinking: String
    /// The dock's own words with no question open.
    let notYet: String
    private let thinkingOne: String
    private let thinkingMany: String

    init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(narrator: String, isThinking: String, notYet: String, thinking: (one: String, many: String)) {
        (self.narrator, self.isThinking, self.notYet) = (narrator, isThinking, notYet)
        (thinkingOne, thinkingMany) = (thinking.one, thinking.many)
    }

    static let english = WaitingWords(
        narrator: "The Narrator", isThinking: "is thinking", notYet: "Not your turn yet", thinking: ("Thinking", "Thinking"))
    static let russian = WaitingWords(
        narrator: "Рассказчик", isThinking: "думает", notYet: "Пока не твой ход", thinking: ("Думает", "Думают"))

    func name(_ row: WaitingScreen.Row) -> String {
        switch row {
        case .narrator: narrator
        case .companion(_, let name): name
        }
    }

    /// "Torva is thinking", the waiting row as VoiceOver hears it.
    func spoken(_ row: WaitingScreen.Row) -> String { "\(name(row)) \(isThinking)" }

    /// "Not your turn yet. Thinking: Torva, Maren", the dock's row as VoiceOver hears it.
    func spoken(_ waiting: WaitingScreen) -> String {
        let who = (waiting.narrator ? [narrator] : []) + waiting.companions.filter(\.thinking).map(\.name)
        guard !who.isEmpty else { return notYet }
        return "\(notYet). \(who.count == 1 ? thinkingOne : thinkingMany): \(who.joined(separator: ", "))"
    }

    /// The dock's words: whose wait it is by name while the story's foot, where it shows, is out of sight.
    func line(_ waiting: WaitingScreen, on wait: String?, footInSight: Bool) -> String {
        guard !footInSight, let wait, !wait.isEmpty else { return notYet }
        return wait
    }
}
