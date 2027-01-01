import Seat

/// The dock's lines on a fight turn (design §7.1, decisions 32 and 33): a line needs a reason. Before
/// the turn's main move, the chips as the page picks them, less any healing for someone unhurt; after
/// it, only a strike still open at a foe and healing for someone hurt. Swift's own: the page has no
/// such rule yet, so the goldens compare without it. Healing is the table's mark (`about.heals`).
extension PageView {
    func fightLines(_ listed: [Choice], words: Words) -> (lines: [Chrome.Move], mainMade: Bool, bonusLeft: Bool) {
        let budget = dock.options?.body["budget"]
        let mainMade = (budget?["action"]?.number ?? 1) <= 0
        let bonusLeft = (budget?["bonus_action"]?.number ?? 0) > 0
        let fair = listed.filter { $0.id != "end_turn" && (!isHealing($0) || hurt(healed($0))) }
        let picked = mainMade ? fair.filter { isStrike($0) || isHealing($0) } : chipsOf(fair, fight: true)
        return (picked.map { line($0, words) }, mainMade, bonusLeft)
    }

    /// A choice that heals, as the table marks it (`about.heals`).
    private func isHealing(_ choice: Choice) -> Bool { choice.body["about"]?["heals"] == .bool(true) }

    private func isStrike(_ choice: Choice) -> Bool {
        let id = choice.id ?? ""
        let strike = ["melee_attack", "ranged_attack"].contains { id == $0 || id.hasPrefix("\($0)/") }
        return strike && choice.act != nil && choice.body["target"]?["side"]?.string == "hostile"
    }

    /// Whom a healing move is for: its target, else the hero.
    private func healed(_ choice: Choice) -> String { choice.body["target"]?["handle"]?.string ?? me }

    /// The table's health band for a creature: "unhurt", "bloodied" or "down".
    func health(of handle: String) -> String? {
        let situation = self.situation?.body["situation"]
        if situation?["me"]?["handle"]?.string == handle { return situation?["me"]?["health"]?.string }
        // A foe out of the fight leaves the panel's creatures for its list of the fallen.
        if (situation?["down"]?.array ?? []).contains(.string(handle)) { return "down" }
        let creature = (situation?["creatures"]?.array ?? []).first { $0["handle"]?.string == handle }
        return creature?["health"]?.string
    }

    private func hurt(_ handle: String) -> Bool { ["bloodied", "down"].contains(health(of: handle) ?? "") }

    /// A line: the chip, with what is left of a limited move in place of its cost and, on healing,
    /// how the one it is for stands. A strike says so only of a foe who lies unconscious: nobody
    /// should learn it from the blow (table AGT-216).
    private func line(_ choice: Choice, _ words: Words) -> Chrome.Move {
        var move = chip(choice, words)
        let left = usesLeft(of: choice, in: dock.options?.body["uses"]?.array ?? [])
        if let left { move.usesLeft = spoken(words.fill("ui.panel.left", numeral(left))) }
        if isHealing(choice) {
            move.moveHeals = true
            let handle = healed(choice)
            move.targetHandle = move.targetHandle ?? handle
            move.targetName = move.targetName ?? shownName(handle)
            move.healthBand = health(of: handle)
        } else if isStrike(choice), let foe = choice.body["target"]?["handle"]?.string, health(of: foe) == "down" {
            move.healthBand = "down"
        }
        return move
    }
}
