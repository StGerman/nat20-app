import Screen

/// The hero's health as the dock shows it (design §8.1, decision 56). It changes after the last word of what
/// was told, never while the pen still writes the blow. What was told before the phone caught up with the
/// table is simply there.
struct HealthShown: Equatable {
    /// How the last change came: the view moves the bar by it.
    enum Change: Equatable {
        case none
        case healing
        /// Where the bar stood, for the lost part to drain from. Two blows close together drain as one.
        case blow(from: Double)
    }

    struct Moment: Equatable {
        let hero: Chrome.Hero?
        /// Something told is not written out yet.
        let writes: Bool
        let toldBefore: Int

        init(hero: Chrome.Hero?, writes: Bool, toldBefore: Int = 0) {
            (self.hero, self.writes, self.toldBefore) = (hero, writes, toldBefore)
        }

        init(_ screen: Screen, writes: Bool) {
            self.init(hero: screen.chrome.me, writes: writes, toldBefore: screen.toldBefore)
        }
    }

    private(set) var hero: Chrome.Hero?
    private(set) var change = Change.none
    /// Counts the changes: a second blow of the same size is another one.
    private(set) var changes = 0
    private var toldBefore = 0

    /// True when the hero took a blow by it.
    @discardableResult
    mutating func see(_ moment: Moment) -> Bool {
        let caughtUp = moment.toldBefore != toldBefore
        toldBefore = moment.toldBefore
        guard let new = moment.hero, let old = hero, !caughtUp, new.name == old.name, new.hpMax == old.hpMax else {
            (hero, change) = (moment.hero, .none)
            return false
        }
        guard !moment.writes, new != old else { return false }
        hero = new
        guard new.hp != old.hp else { return false }
        changes += 1
        if new.hp > old.hp {
            change = .healing
            return false
        }
        if case .blow(let from) = change {
            change = .blow(from: max(from, old.part))
        } else {
            change = .blow(from: old.part)
        }
        return true
    }

    /// The lost part of this change has drained: the next blow drains from where the bar stands then.
    mutating func drained(_ number: Int) {
        if number == changes { change = .none }
    }
}
