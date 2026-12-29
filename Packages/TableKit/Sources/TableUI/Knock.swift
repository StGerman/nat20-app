import Screen

/// When the turn has come to the player (design §8.2): once in a turn of a fight, however often the table asks
/// within it; at a reaction; and at any other question after something was told. A question that follows the
/// player's own tap at once calls nobody, and neither does one that waited for the phone to come back.
struct Knock: Equatable {
    /// The last turn of a fight it knocked for.
    private var turn: String?
    /// How far the story went at the last question.
    private var heard = 0

    mutating func comes(_ screen: Screen) -> Bool {
        let view = screen.view
        defer { (turn, heard) = (view.heroTurn ?? turn, view.next) }
        guard view.next > screen.toldBefore else { return false }
        if let now = view.heroTurn { return now != turn }
        if view.ask?.prompt == .reaction { return true }
        let new = max(heard, screen.toldBefore)
        return view.story.contains { ($0.id ?? -1) >= new && [.narration, .speech].contains($0.beat) }
    }
}

extension TableViewState {
    /// A new question is open, and what was told before it is read: the hand feels it, and a turn that came knocks.
    public func asked(_ screen: Screen) {
        if asked(screen.view.ask?.id), knock.comes(screen) { sounds?.play(.turn) }
    }

    /// The die on the tile turns for `seconds`, and its last knock is on the frame it stops.
    func dieRolls(for seconds: Double) { sounds?.play(.die, landsIn: seconds) }

    /// The player's own die has stopped on the table's number, by itself or, `early`, at a tap.
    func dieStopped(on token: RollToken, early: Bool = false) {
        guard dieStopped(on: token.id) else { return }
        if let told = Sound(outcome: token.outcome) { sounds?.play(told) } else if early { sounds?.play(.die) }
    }

    /// The health on the dock's line moved, as the bar shows it.
    func healthMoved(blow: Bool) {
        if blow { feel(.wound) }
        sounds?.play(blow ? .hurt : .healed)
    }
}
