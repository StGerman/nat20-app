import Foundation
import Seat

extension PageView {
    /// The controls as one value (`page/chrome.ts` `chromeOf`).
    public func chrome() -> Chrome {
        let words = Words(language)
        let panel = self.panel
        let name = named(me)
        let pill = self.pill(words)
        var chrome = Chrome(
            seq: seq, language: language, title: hello?.hello.title ?? "", dock: dockChrome(words),
            tabs: Chrome.Tabs(
                story: words.text("ui.page.story"), where: words.text("ui.page.where"), sheet: words.text("ui.page.sheet"),
                people: words.text("people.title"),
                canWhere: situation?.body["positions"] != nil || !(panel?["road"]?["map"]?.array ?? []).isEmpty),
            stage: stage != nil, sheetStale: sheet == nil || sheet?.me != meMark || sheet?.at != happened)
        chrome.where = spoken(panel?["road"]?["where"]?.string)
        chrome.pill = pill.flatMap { $0.text.isEmpty ? nil : $0 }
        if let panel, let mine = panel["me"] {
            let (hp, max) = (mine["hp"]?.number ?? 0, mine["hp_max"]?.number ?? 0)
            chrome.me = Chrome.Hero(
                name: name, initial: initial(name), hp: hp, hpMax: max, low: max > 0 && hp * 4 <= max, health: words.text("ui.page.health"),
                hpText: words.fill("ui.page.hp", numeral(hp), numeral(max)))
        }
        if let panel { chrome.fight = panel["mode"]?.string == "combat" }
        if let place = situation?.body["place"], place.truthy { chrome.place = place }
        return chrome
    }

    /// The turn pill: the round and whose turn, or the calm word out of a fight.
    private func pill(_ words: Words) -> Chrome.Pill? {
        guard let panel else { return nil }
        let mine = panel["mode"]?.string == "combat" && panel["turn"]?.string == me
        guard panel["mode"]?.string == "combat" else { return Chrome.Pill(text: words.text("ui.panel.explore"), mine: mine) }
        var parts: [String] = []
        if let round = panel["round"] { parts.append(words.fill("ui.panel.round", round.number.map(numeral) ?? "")) }
        if mine {
            parts.append(words.text("ui.panel.yourTurn"))
        } else if let turn = spoken(panel["turn"]?.string) {
            parts.append(words.fill("ui.panel.turnOf", shownName(turn)))
        }
        return Chrome.Pill(text: parts.filter { !$0.isEmpty }.joined(separator: " · "), mine: mine)
    }

    private func dockChrome(_ words: Words) -> DockChrome {
        let listed = (dock.options?.body["choices"]?.array ?? []).map(Choice.init)
        let chipForm = dock.isChipForm
        let endTurn = chipForm ? listed.first { $0.id == "end_turn" } : nil
        let closed = dock.options?.body["unavailable"]?.array ?? []
        let fight = dock.isFight
        var out = DockChrome(
            form: dock.form, ask: dock.ask, placeholder: placeholder(words), open: ask != nil, refusal: spoken(refusal),
            spent: chipForm ? spentLines() : [], chips: chipForm ? chipsOf(listed, fight: dock.form == "moves").map { chip($0, words) } : []
        )
        out.endTurn = endTurn.map { chip($0, words) }
        if chipForm, !listed.isEmpty || !closed.isEmpty { out.more = words.text("ui.page.allMoves") }
        out.sheet = sheetChrome(words, listed: listed, closed: closed, fight: fight)
        if chipForm, dock.form == "moves", dock.options?.body["budget"]?.truthy == true {
            (out.fightLines, out.mainMade, out.bonusLeft) = fightLines(listed, words: words)
        }
        out.card = cardChrome()
        out.search = searchLine()
        if case .moves(_, let prompt, let options) = dock, prompt == .combatTurn, let budget = options?.body["budget"], budget.truthy {
            let feet = budget["movement_ft"]?.number ?? 0
            let walk = words.fill("ui.page.feet", numeral(feet)).replacingOccurrences(
                of: #"^\d+\s*"#, with: "", options: .regularExpression)
            out.budget = [
                .init(label: words.text("ui.panel.action"), spent: (budget["action"]?.number ?? 0) <= 0),
                .init(label: words.text("ui.panel.bonusAction"), spent: (budget["bonus_action"]?.number ?? 0) <= 0),
                .init(label: walk, spent: feet <= 0, value: feet),
            ]
        }
        return out
    }

    func chip(_ choice: Choice, _ words: Words) -> Chrome.Move {
        var move = Chrome.Move(
            number: choice.number, id: choice.id ?? "", label: choice.label, cost: costOf(choice, words).label?.lowercased(),
            summary: choice.summary)
        move.targetHandle = choice.body["target"]?["handle"]?.string
        move.moveName = spoken(choice.body["name"]?.string)
        move.targetName = spoken(choice.body["target"]?["name"]?.string)
        if let target = choice.body["target"], target != .null { move.targetInReach = target["in_range"] == .bool(true) }
        move.moveKind = choice.id
        move.opensPick = choice.body["next"]?.array?.isEmpty == false
        move.moveHeals = choice.body["about"]?["heals"] == .bool(true)
        return move
    }

    func row(_ choice: Choice, _ words: Words, fight: Bool) -> Chrome.Move {
        let key = choice.id.map { id in id.firstRange(of: "/").map { id.replacingCharacters(in: $0, with: ".") } ?? id }
        let use = (dock.options?.body["uses"]?.array ?? []).first { $0["id"]?.string == key }
        let side =
            use.map { words.fill("ui.panel.left", $0["remaining"]?.number.map(numeral) ?? "") }
            ?? (fight ? nil : costOf(choice, words).label)
        var move = Chrome.Move(number: choice.number, id: choice.id ?? "", label: choice.label, summary: choice.summary, side: spoken(side))
        if let going = going(choice) {
            move.going = going
            move.moveName = spoken(choice.body["name"]?.string).map(capitalized)
            move.targetHandle = choice.body["target"]?["handle"]?.string
            move.opensPick = choice.body["next"]?.array?.isEmpty == false
        }
        return move
    }

    /// The engine's why for the moves spent since the last list, each with who it was.
    private func spentLines() -> [String] {
        var order: [String] = []
        var names: [String: [String]] = [:]
        for spent in self.spent {
            let message = spent["message"]?.string ?? ""
            if names[message] == nil { order.append(message) }
            names[message, default: []].append(spent["name"]?.string ?? "")
        }
        return order.map { message in
            "\(names[message, default: []].joined(separator: ", ")): \(message.prefix(1).lowercased())\(message.dropFirst())"
        }
    }
}

extension Dock {
    /// The chips stand on a fight turn and out of a fight; the other forms show the sheet.
    var isChipForm: Bool {
        switch self {
        case .moves(_, let prompt, _): prompt == .combatTurn
        case .input: true
        default: false
        }
    }

    /// The list is a fight turn's (it carries a budget), and not a pick inside one.
    var isFight: Bool {
        guard options?.body["budget"] != nil else { return false }
        if case .moves(_, let prompt, _) = self { return prompt != .pick }
        return true
    }
}
