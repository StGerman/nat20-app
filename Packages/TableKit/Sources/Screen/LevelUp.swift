import Seat

/// The level-up page (CON-88, canvas page "LevelUp"): no numbers, each option by its name with the
/// line on it, the engine's suggested picks marked. Every word on it is the table's.
public struct LevelUpScreen: Equatable, Sendable, Encodable {
    /// One option, by the number that picks it.
    public struct Option: Equatable, Sendable, Encodable {
        public var number: Int
        public var name: String
        public var line: String?
        public var suggested: Bool
    }

    /// The hero's name, as the seat calls them.
    public var hero: String
    /// The table's title over the list (the level, what is chosen, the picks left); nil when it sends none.
    public var lead: String?
    public var options: [Option]
}

extension PageView {
    /// The open level-up choice as its page; nil while none is open. The list's first line, which
    /// takes the whole suggestion, stays off the page: the suggested options are marked instead.
    public func levelUpScreen() -> LevelUpScreen? {
        guard ask?.prompt == .levelUp, case .moves(_, .levelUp, let options) = dock else { return nil }
        let picks = (options?.body["choices"]?.array ?? []).map(Choice.init).filter { $0.id != "recommended" }
        guard !picks.isEmpty else { return nil }
        let shown = picks.map { choice in
            LevelUpScreen.Option(
                number: choice.number, name: spoken(choice.body["name"]?.string) ?? choice.label, line: choice.summary,
                suggested: choice.body["about"]?["recommended"] == .bool(true))
        }
        let lead = spoken(options?.body["title"]?.string)
        return LevelUpScreen(hero: named(me), lead: lead, options: shown)
    }
}
