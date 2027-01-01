import Seat

/// The kinds that show the held engine lines above them; a narration tells them instead.
private let releases: Set<TableEvent.Kind> = [.options, .reaction, .question, .end]
/// Engine lines the screen leaves out: the turn pill shows whose turn it is, and each word on a card lands on the card.
private let unshown: Set<String> = ["turn_start", "turn_end", "card_advice"]

extension PageView {
    /// One seat event applied (`reduce.ts` `shown`).
    func shown(_ event: TableEvent) -> PageView {
        var page = self
        if let kind = event.kind, releases.contains(kind) { page = page.released() }
        let body = event.body
        switch event.kind {
        case .said: return page.said(body["intent"] ?? .null)
        case .situation:
            // The panel frame waits for the narration of the step before it, or for the next decision.
            if page.endsTurn(event) { page.options = nil }
            page.frame = page.frame.flatMap { carryingMap(from: $0, to: event) } ?? event
            return page.met(event)
        case .options:
            page.spent = spentMoves(page.options, event)
            page.options = event
            page.refusal = nil
            if let card = body["card"], card.truthy { page.card = cardOf(page.card, card) }
            page.dock = page.dockFor()
            return page
        case .engine: return page.fought(event).engine(event)
        case .book: return page.booked(event)
        case .narration: return page.narrated(event)
        case .info:
            if let shown = page.info(event) { return shown }
            if let card = body["card"], card.truthy { page.card = cardOf(page.card, card) }
        case .reaction:
            page.reaction = event
            page.dock = page.dockFor()
            return page
        case .question:
            page.question = body["text"]?.string
            page = page.message(event, rolls: [])
            page.dock = page.dockFor()
            return page
        case .end: return page.ended(event)
        default: break
        }
        return speakerOf(event) != nil ? page.message(event, rolls: []) : page.add(page.others(event))
    }

    /// The game is over. When another adventure follows, the table's word that it is over is left out.
    private func ended(_ event: TableEvent) -> PageView {
        var page = self
        (page.overlay, page.reaction, page.question, page.ask) = (nil, nil, nil, nil)
        page.follows = event.body["then"]?.string
        if page.follows == nil { page = page.add(page.others(event)) }
        let left = event.body["story"]?.string.map(Wire.StoryLeft.init(rawValue:))
        page.dock = .ended(text: event.body["text"]?.string ?? "", left: left)
        return page
    }

    /// What the human said: what it settles leaves the dock; only words show in the story.
    private func said(_ intent: JSONValue) -> PageView {
        let kind = intent["kind"]?.string
        let done =
            options != nil && options?.body["budget"]?.truthy != true && ask?.prompt != .pick
            && (kind == "option" || kind == "text")
        var page = self
        if kind != "command" {
            (page.reaction, page.question, page.refusal, page.overlay) = (nil, nil, nil, nil)
            page.fresh = page.next
        }
        if done { page.options = nil }
        if kind == "text" {
            var row = StoryLine(.words, intent["text"]?.string ?? "")
            row.who = named(me)
            row.person = me
            page = page.add([row])
        }
        page = page.answered()
        page.sent = nil
        return page
    }

    private func engine(_ event: TableEvent) -> PageView {
        var page = self
        if let card = page.card { page.card = onCard(card, event) }
        let roll = rollOf(event)
        if let roll {
            page.rolls[roll.id] = roll
            // `own` is the human's turn in a fight. A check out of one and a saving throw are the hero's too.
            // Not Initiative: it comes before the fight it opens, and its die would tell of the fight first.
            let heros = roll.own || roll.by == me && roll.kind != "initiative"
            if heros, !roll.d20.isEmpty { page.stage = roll.id }
        }
        let row = factOf(event)
        // The human's own line shows at once, its roll on the stage first; others' wait for their narration.
        if event.body["own"]?.truthy == true { return page.add(row.map { [$0] } ?? []) }
        if let row { page.held = joined(page.held, [row], page.rolls) }
        return page
    }

    private func narrated(_ event: TableEvent) -> PageView {
        // The lines it narrates go nowhere: the narration tells them, and their rolls are its tokens.
        var told: [String] = []
        for id in (event.body["rolls"]?.array ?? []).compactMap(\.string) + held.flatMap(\.rolls) where !told.contains(id) {
            told.append(id)
        }
        var page = self
        page.held = []
        page.preview = nil
        // The arrivals book's clerk: his line also stands under the form (CON-88).
        if event.body["speaker"]?.string == clerk { page = page.clerkSaid(event.body["text"]?.string ?? "") }
        let before = page.story.count
        page = page.message(event, rolls: told.filter { rolls[$0] != nil })
        // A place that came before this narration is the one it opens: what was told before stays on the page before.
        return page.released(openedBy: page.story.count > before ? before : nil)
    }

    /// A command's answer: a sheet, an overlay or a refusal; nil for any other info.
    private func info(_ event: TableEvent) -> PageView? {
        let title = event.body["title"]?.string ?? ""
        let text = event.body["text"]?.string ?? ""
        let either = { (path: String) in [Words("en").text(path), Words("ru").text(path)] }
        var page = self
        if either("seat.sheet").contains(title) {
            page.overlay = nil
            var mark = SheetMark(title: title, text: text, number: (sheet?.number ?? 0) + 1, me: meMark, at: happened)
            mark.things = event.body["sheet"]?["things"]?.array
            mark.purse = event.body["sheet"]?["purse"]?.string
            mark.powers = event.body["sheet"]
            page.sheet = mark
        } else if ["seat.where", "seat.log", "seat.usage", "seat.options"].flatMap(either).contains(title) {
            page.overlay = Overlay(title: title, text: text, data: event, number: (overlay?.number ?? 0) + 1)
        } else if either("seat.notAccepted").contains(title) {
            page.refusal = text
        } else {
            return nil
        }
        return page
    }

    /// The row a message makes: the Narrator's paragraph, a character's words, a declared intent, a question.
    func row(_ event: TableEvent) -> StoryLine? {
        let body = event.body
        let text = body["text"]?.string ?? ""
        let speaker = body["speaker"]?.string ?? ""
        var row: StoryLine
        switch event.kind {
        case .narration where speaker == "dm": row = StoryLine(.narration, text)
        case .narration, .speech:
            row = StoryLine(.speech, text)
            (row.who, row.person) = (named(speaker), speaker)
        case .intent:
            row = StoryLine(.act, text)
            (row.who, row.person) = (named(speaker), speaker)
            return row
        case .question:
            row = StoryLine(.narration, text)
            row.asks = true
            return row
        default: return nil
        }
        if let to = body["to"]?.string, !to.isEmpty { row.to = named(to) }
        return row
    }

    /// The rows that are not messages: a status, an info, the end.
    func others(_ event: TableEvent) -> [StoryLine] {
        let text = event.body["text"]?.string ?? ""
        switch event.kind {
        case .status:
            // "Your turn: pick a number…" is the terminal's prompt: the turn pill and the dock say it here.
            return text == Words(language).text("seat.yourTurn") ? [] : [StoryLine(.place, text)]
        case .info:
            var row = StoryLine(.info, text)
            row.title = spoken(event.body["title"]?.string)
            return [row]
        case .end: return [StoryLine(.end, text)]
        default: return []
        }
    }

    /// An engine line's row, or none for the lines the screen leaves out.
    func factOf(_ event: TableEvent) -> StoryLine? {
        let text = event.body["text"]?.string ?? ""
        let detail = event.body["event"]
        let kind = detail?["kind"]?.string
        if let kind, unshown.contains(kind) { return nil }
        if kind == "round" { return StoryLine(.place, text) }
        let roll = event.body["roll"]?.string ?? ""
        var row = StoryLine(.fact, text, rolls: roll.isEmpty ? [] : [roll])
        row.event = kind
        if isFound(detail) { row.found = true }
        if let actor = detail?["actor"]?.string, !actor.isEmpty { row.actor = actor }
        return row
    }

    func rollOf(_ event: TableEvent) -> RollToken? {
        let detail = event.body["event"]
        guard event.body["roll"]?.truthy == true, detail?["kind"]?.string == "roll", let roll = detail?["roll"],
            roll["view"]?.string == "player"
        else { return nil }
        let roller = roll["roller"]?.string ?? ""
        let dice = (roll["dice"]?.array ?? []).filter { $0["dice"]?.string?.hasSuffix("d20") == true }
        return RollToken(
            id: roll["id"]?.string ?? "", roller: event.body["names"]?[roller]?.string ?? named(roller), by: roller,
            label: roll["label"]?.string ?? "", kind: roll["kind"]?.string ?? "",
            d20: dice.flatMap { ($0["results"]?.array ?? []).compactMap(\.number) }, kept: dice.first?["kept"]?.number,
            total: roll["total"]?.number ?? 0,
            outcome: roll["outcome"]?.string ?? "", text: event.body["text"]?.string ?? "", own: event.body["own"] == .bool(true))
    }
}

/// Who a message is from, so a second line by the same speaker takes no second name (`ui/lines.ts`).
func speakerOf(_ event: TableEvent) -> String? {
    let speaker = event.body["speaker"]?.string ?? ""
    switch event.kind {
    case .narration, .speech:
        guard let to = event.body["to"]?.string, !to.isEmpty else { return speaker }
        return "\(speaker)>\(to)"
    case .intent: return speaker
    case .question: return "dm?"
    default: return nil
    }
}
