import Foundation
import Seat

/// One numbered choice of a list, as the table sent it (`table/choices.ts` `Choice`).
struct Choice {
    let body: JSONValue

    var number: Int { body["number"]?.int ?? 0 }
    var label: String { body["label"]?.string ?? "" }
    var id: String? { body["about"]?["id"]?.string }
    var cost: JSONValue? { body["about"]?["cost"] }
    var summary: String? { body["about"]?["summary"]?.string.flatMap { $0.isEmpty ? nil : $0 } }
    var act: JSONValue? { body["act"] }
}

/// What a move costs, in the panel's words: the sheet's group and the chip's second line.
enum CostGroup: String { case action, bonus, path, free }

func costOf(_ choice: Choice, _ words: Words) -> (group: CostGroup, label: String?) {
    let cost = choice.cost
    let bonus = cost?["bonus_action"]?.number ?? 0
    if let slot = cost?["spell_slot"], slot.truthy {
        return (bonus > 0 ? .bonus : .action, words.fill("ui.panel.slot", slot.number.map(numeral) ?? slot.string ?? ""))
    }
    if cost != nil, (cost?["action"]?.number ?? 0) > 0 { return (.action, words.text("ui.panel.action")) }
    if cost != nil, bonus > 0 { return (.bonus, words.text("ui.panel.bonusAction")) }
    let act = choice.act?["kind"]?.string
    if choice.id == "move" || act == "move" || act == "dash_move" { return (.path, words.text("ui.page.path")) }
    return (.free, nil)
}

/// The few moves the chips offer on a fight turn: a strike at a foe in reach first, then a bonus
/// action, then the rest in the engine's order.
func chipsOf(_ choices: [Choice], fight: Bool) -> [Choice] {
    let rest = choices.filter { $0.id != "end_turn" }
    guard fight else { return rest.count <= 4 ? rest : Array(rest.prefix(3)) }
    func rank(_ choice: Choice) -> Int {
        let id = choice.id ?? ""
        let direct = choice.act != nil
        let strike = ["melee_attack", "ranged_attack"].contains { id == $0 || id.hasPrefix("\($0)/") }
        if strike, direct, choice.body["target"]?["side"]?.string == "hostile" { return 0 }
        if choice.cost?["spell_slot"] != nil, direct { return 1 }
        if (choice.cost?["bonus_action"]?.number ?? 0) > 0 { return 2 }
        return id == "move" ? 4 : 3
    }
    let ranked = rest.enumerated().sorted { lhs, rhs in
        (rank(lhs.element), lhs.offset) < (rank(rhs.element), rhs.offset)
    }
    return ranked.prefix(3).map(\.element)
}

/// A person's initial: the first letter of the name the seat shows.
func initial(_ name: String) -> String {
    name.unicodeScalars.first { isLetter($0, marks: false) }.map { String($0).uppercased() } ?? "?"
}

extension PageView {
    /// A creature's name as the panel shows it: the seat's name for a foe, else the party's.
    func shownName(_ handle: String) -> String {
        let panel = self.panel
        if let name = panel?["shown"]?[handle]?.string { return name }
        let creature = (panel?["creatures"]?.array ?? []).first { $0["handle"]?.string == handle }
        return creature?["name"]?.string ?? named(handle)
    }

    /// What the capsule asks: the question of the open ask, or who the table waits on.
    func placeholder(_ words: Words) -> String {
        let name = named(me)
        switch dock {
        case .waiting(let on): return on ?? words.text("ui.tablePlays")
        case .answer: return words.text("ui.page.answer")
        case .input: return words.fill("ui.page.ask", name)
        case .reaction: return words.text("ui.page.orOwn")
        case .moves(_, let prompt, _):
            return prompt.kind == .combatTurn || prompt.kind == .surrender ? words.fill("ui.page.ask", name) : words.text("ui.page.orOwn")
        case .ended: return ""
        }
    }
}
