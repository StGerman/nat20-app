import Screen

/// The words of the stop before a fight (design §7.2, decision 42), in the table's language.
struct FightWords: Sendable {
    let against: String
    /// The dock's button.
    let enter: String
    private let beside: String
    private let open: String
    /// The Go menu's words for a landmark's side (`stands_by` in nat20-table): the place in its dictionary
    /// form, or as it is when its name already says "by": «у фургона».
    private let by: (own: String, word: String)
    private let youFirst: String
    private let goesFirst: String

    init(_ language: String) {
        if language == "ru" {
            (against, enter) = ("Против тебя", "В бой")
            (beside, open, by) = ("вплотную к тебе", "на открытом месте", ("у ", "рядом"))
            (youFirst, goesFirst) = ("Начинаешь ты.", "Начинает {0}.")
        } else {
            (against, enter) = ("Against you", "Into the fight")
            (beside, open, by) = ("beside you", "in the open", ("by ", "by"))
            (youFirst, goesFirst) = ("You go first.", "{0} goes first.")
        }
    }

    func place(_ spot: FightOpening.Spot) -> String {
        switch spot {
        case .by(let name): name.hasPrefix(by.own) ? name : "\(by.word) \(name)"
        case .beside: beside
        case .open: open
        }
    }

    /// "Goblin 2 goes first."; nil is the player.
    func first(_ name: String?) -> String {
        guard let name else { return youFirst }
        let said = goesFirst.replacingOccurrences(of: "{0}", with: name)
        return said.prefix(1).uppercased() + said.dropFirst()
    }
}
