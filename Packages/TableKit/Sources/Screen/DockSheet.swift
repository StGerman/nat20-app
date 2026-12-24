import Seat

extension PageView {
    /// The sheet: every move by what it costs, a reaction's yes and no, or the Narrator's question.
    func sheetChrome(_ words: Words, listed: [Choice], closed: [JSONValue], fight: Bool) -> DockChrome.Sheet? {
        let forced = isForced(listed)
        switch dock {
        case .reaction(_, let reaction):
            let answers = (reaction?.body["options"]?.array ?? []).compactMap(\.string)
            var yesNo = DockChrome.Sheet.Reaction(yes: words.text("ui.yes"), no: words.text("ui.no"))
            if answers.count > 1 {
                yesNo.answers = answers.enumerated().map { .init(number: $0.offset + 1, label: $0.element) }
            } else {
                yesNo.what = spoken(answers.first)
            }
            return .init(forced: forced, lead: reaction?.body["summary"]?.string, reaction: yesNo)
        case .answer(_, let question):
            return question.map { .init(forced: forced, question: $0) }
        default:
            guard !listed.isEmpty || !closed.isEmpty else { return nil }
            let row = { (choice: Choice) in self.row(choice, words, fight: fight) }
            guard fight else {
                let body = dock.options?.body
                var sheet = DockChrome.Sheet(forced: forced, lead: spoken(body?["title"]?.string), groups: [.init(moves: listed.map(row))])
                sheet.pickBack = spoken(body?["back"]?.string)
                sheet.pickNote = spoken(body?["note"]?.string)
                return sheet
            }
            let groups: [(String, CostGroup)] = [
                (words.text("ui.panel.action"), .action), (words.text("ui.panel.bonusAction"), .bonus),
                (words.text("ui.page.path"), .path), (words.text("ui.page.free"), .free),
            ]
            var sheet = DockChrome.Sheet(forced: forced)
            sheet.groups = groups.map { title, which in
                let moves = listed.filter { costOf($0, words).group == which && (which != .free || $0.id != "end_turn") }
                return .init(title: title, moves: moves.map(row))
            }.filter { !$0.moves.isEmpty }
            if !closed.isEmpty {
                let rows = closed.map { DockChrome.Sheet.Row(name: $0["name"]?.string ?? "", message: $0["message"]?.string ?? "") }
                sheet.closed = .init(title: words.text("ui.page.notNow"), rows: rows)
            }
            return sheet
        }
    }

    /// The sheet is the ask itself and stands open: a pick, a road choice, a reaction, a question.
    private func isForced(_ listed: [Choice]) -> Bool {
        guard card == nil else { return false }
        switch dock {
        case .moves: return !dock.isChipForm && !listed.isEmpty
        case .reaction: return true
        case .answer(_, let question): return question != nil
        default: return false
        }
    }

    /// A road card: its choices and the table's word on them.
    func cardChrome() -> DockChrome.Card? {
        guard let card else { return nil }
        var asked = false
        if case .moves(_, let prompt, _) = dock { asked = prompt.isCard }
        let listed = (options?.body["choices"]?.array ?? []).map(Choice.init)
        let choices = (card.card["choices"]?.array ?? []).map { choice in
            let id = choice["id"]?.string ?? ""
            let votes = card.votes.filter { $0.choice == id }.map {
                DockChrome.Card.Vote(who: $0.who, name: $0.name, initial: initial($0.name), mine: $0.who == me)
            }
            let number = listed.first { $0.id == id }.map(\.number)
            return DockChrome.CardChoice(id: id, text: choice["text"]?.string ?? "", number: number, votes: votes)
        }
        var own: String?
        if let words = spoken(card.own?["words"]?.string) { own = "\(card.own?["name"]?.string ?? ""): «\(words)»" }
        return .init(asked: asked, decided: spoken(card.decided), choices: choices, own: own, fell: spoken(card.card["fell"]?.string))
    }
}
