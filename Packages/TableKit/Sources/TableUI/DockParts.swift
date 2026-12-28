import Screen

/// What stands in the dock while it is whole (docs/dock-field-state-design.md §4.2), from the screen, the
/// draft, the focus and the health rule. `DockView` draws the parts and decides nothing; whether the dock
/// is whole at all is `DockFace`'s to say.
struct DockParts: Equatable {
    /// What stands above the field.
    enum Lines: Equatable {
        case none
        /// The table's moves out of a fight, and what it says before them.
        case moves
        /// Three lines suggested for the hero, or nil while they are late and bars hold their places
        /// (decisions 49 and 53). The table's own moves wait in "What else" then.
        case suggested([String]?)
        /// The suggested lines are gone for now, or none came: "What else" keeps its place.
        case elsewhere
        case fight, card, reaction
        /// Chosen from the list only: whom to strike, where to go, a level-up.
        case pick
    }

    struct Field: Equatable {
        /// Nothing is left in the dock but the field: the glass itself is the field.
        let alone: Bool
        /// Under the table's moves or a card: "Or write your own".
        let orOwn: Bool
    }

    /// What stands at the field's right: the hero beside it while it is empty, the arrow inside it once
    /// there are words. Never both.
    enum Side: Equatable { case hero, send }

    /// The hero's health line (decision 51), folded with the moves.
    let health: Bool
    let lines: Lines
    /// Nil when the list alone answers.
    let field: Field?
    let side: Side

    init(_ screen: Screen, draft: Draft, typing: Bool, healthStands: Bool) {
        let dock = screen.chrome.dock
        // While the player types the moves fold away; a card's choices and a reaction's answers stay,
        // since they are the question being answered (design §7.1, Stas 2026-12-05).
        let folds = typing && dock.card == nil && dock.sheet?.reaction == nil
        let prompt = screen.view.ask?.prompt
        let suggest = dock.open && prompt == .explore ? screen.view.suggest : nil
        let writes = dock.open && prompt != .pick && prompt != .levelUp && prompt != .road
        health = healthStands && !folds && screen.chrome.me != nil
        lines = folds ? .none : Self.lines(screen, suggest, own: draft.isOwn)
        let offers = suggest.map { $0.state == .waiting || $0.state == .rows } ?? !dock.chips.isEmpty
        field = writes ? Field(alone: folds, orOwn: offers || dock.card != nil) : nil
        side = draft.hasWords ? .send : .hero
    }

    /// With nothing to draw it is `none`: an empty stack would still take the gap above the field and push
    /// it off the glass's middle.
    private static func lines(_ screen: Screen, _ suggest: Suggestions?, own: Bool) -> Lines {
        let dock = screen.chrome.dock
        if dock.sheet?.reaction != nil { return .reaction }
        if dock.card != nil { return .card }
        if dock.sheet?.forced == true { return .pick }
        if dock.budget != nil { return .fight }
        // The player's own words are never overwritten: with some in the field there is nothing to tap.
        if let suggest, !own {
            if suggest.state == .waiting { return .suggested(nil) }
            if suggest.state == .rows, let rows = suggest.rows, !rows.isEmpty { return .suggested(rows) }
        }
        let says =
            dock.refusal != nil || !dock.spent.isEmpty || screen.view.card?.card["text"]?.string != nil
            || (dock.sheet?.lead ?? dock.sheet?.question) != nil || dock.search != nil
        if suggest != nil { return says || dock.more != nil ? .elsewhere : .none }
        return says || !dock.chips.isEmpty || dock.more != nil ? .moves : .none
    }
}

/// When the health line stands (decision 51): in a fight and while the hero is hurt, and after either
/// until the next question opens, so that the player sees what a healing did.
struct HealthStand: Equatable {
    struct Moment: Equatable {
        let needed: Bool
        /// The open question's id; nil while there is none.
        let question: String?

        init(needed: Bool, question: String?) { (self.needed, self.question) = (needed, question) }

        /// `hero` as the dock shows them, which is behind the table while a blow is still being told.
        init(_ screen: Screen, hero: Chrome.Hero?) {
            self.init(needed: screen.chrome.fight == true || hero.map { $0.hp < $0.hpMax } ?? false, question: screen.view.ask?.id)
        }
    }

    private var stood = false
    private var question: String?

    /// Whether it stands at this moment, the last one seen being behind it.
    func stands(at moment: Moment) -> Bool {
        moment.needed || stood && (moment.question == nil || moment.question == question)
    }

    mutating func see(_ moment: Moment) {
        stood = stands(at: moment)
        question = moment.question ?? question
    }
}
