import Foundation
import Seat

/// The facts a roll joins: an action and its attack and damage, a fight's start and its turn order.
private let joinsTo: Set<String> = ["action", "combat_started"]
/// The beats whose rows tell a death.
private let telling: Set<Beat> = [.narration, .speech, .fact, .place, .end]

extension PageView {
    /// A message: no second name over it when the speaker is the same as the row above's.
    func message(_ event: TableEvent, rolls: [String]) -> PageView {
        let speaker = speakerOf(event)
        guard var row = row(event) else { return self }
        row.rolls = rolls
        if speaker == self.speaker { row.cont = true }
        var next = printed([row])
        next.speaker = speaker
        return next
    }

    /// Rows that are not a message's: they end the message above.
    func add(_ rows: [StoryLine]) -> PageView {
        guard !rows.isEmpty else { return self }
        var next = printed(rows)
        next.speaker = nil
        return next
    }

    private func printed(_ rows: [StoryLine]) -> PageView {
        guard !rows.isEmpty else { return self }
        // A roll line joins the line above it, already drawn or not.
        let tail = story.last.map { [$0] } ?? []
        var out = self
        var next = self.next
        let numbered = joined(tail, rows, rolls).map { row -> StoryLine in
            guard row.id == nil else { return row }
            var row = row
            row.id = next
            next += 1
            return row
        }
        out.story = Array(story.dropLast(tail.count)) + numbered
        out.next = next
        // A row that names a dead person after the death tells it: their card says so from now on.
        if !untold.isEmpty {
            let people = panel?["people"]?.array ?? []
            let told = untold.filter { id in people.first { $0["id"]?.string == id }.map { tells(rows, $0) } ?? false }
            out.told += told
            out.untold.removeAll { told.contains($0) }
        }
        out.people = out.peopleNow()
        return out
    }

    /// Shows the held engine lines as they are, and the panel frame held with them. `openedBy`: where the narration
    /// that released it stands in the story, when one did.
    func released(openedBy at: Int? = nil) -> PageView {
        var out = self
        if !held.isEmpty {
            out.held = []
            out = out.add(held)
        }
        if let frame {
            out.frame = nil
            out = out.situated(frame, openedBy: at)
        }
        return out
    }

    private func situated(_ event: TableEvent, openedBy at: Int?) -> PageView {
        mapped(event).placed(event, openedBy: at)
    }

    private func placed(_ event: TableEvent, openedBy at: Int?) -> PageView {
        let since = Array(story.dropFirst(looked))
        let people = event.body["situation"]?["people"]?.array ?? []
        let first = !sawPeople && !people.isEmpty
        var next = self
        for person in people {
            let id = person["id"]?.string ?? ""
            guard person["state"]?.string == "dead" else {
                next.alive[id] = person
                continue
            }
            if next.told.contains(id) { continue }
            if first || tells(since, person) {
                next.told.append(id)
            } else if !next.untold.contains(id) {
                next.untold.append(id)
            }
        }
        if endsTurn(event) { next.options = nil }
        next.situation = event.body["situation"] != nil ? event : (situation ?? event)
        for creature in next.panel?["creatures"]?.array ?? [] {
            guard let handle = creature["handle"]?.string else { continue }
            next.met[handle] = Met(name: next.shownName(handle), kind: creature["kind"]?.string)
        }
        next.looked = story.count
        next.sawPeople = sawPeople || first
        next.people = next.peopleNow()
        guard let place = event.body["place"], let plate = place["plate"]?.string, plate != self.plate else { return next }
        return next.opened(place, plate: plate, since: looked, openedBy: at)
    }

    /// A new place opens with its picture, above the narration that told it, as in a book (CON-27). The table names
    /// the place before it tells its opening, so that narration is `openedBy`; a place named after its opening goes
    /// above every paragraph told since the player last spoke.
    private func opened(_ place: JSONValue, plate: String, since: Int, openedBy: Int?) -> PageView {
        var at = openedBy ?? story.count
        while openedBy == nil, at > since, story[at - 1].beat == .narration, (story[at - 1].id ?? 0) >= fresh { at -= 1 }
        var row = StoryLine(.plate, place["name"]?.string ?? "")
        row.id = next
        row.title = plate
        row.picture = PlacePicture(place["picture"])
        row.look = place["look"]?.string.flatMap { $0.isEmpty ? nil : $0 }
        row.chapterDrawing = PlaceDrawing(place["drawing"])
        row.daylight = place["daylight"]?.string
        var page = self
        page.story.insert(row, at: at)
        page.next += 1
        page.looked = story.count + 1
        page.plate = plate
        return page
    }

    /// A fresh frame shows the human's fight turn over while its turn block stands.
    func endsTurn(_ event: TableEvent) -> Bool {
        guard options?.body["budget"] != nil, let panel = event.body["situation"] else { return false }
        return panel["mode"]?.string != "combat" || panel["turn"]?.string != me
    }

    /// The panel's line on the human's character, to tell whether a sheet still holds.
    var meMark: String {
        let now = (frame ?? situation).map { $0.body["situation"]?["me"] ?? .null } ?? .null
        return (try? Tape.encoder.encode(now)).flatMap { String(bytes: $0, encoding: .utf8) } ?? "null"
    }

    /// How much has happened at the table: the story's lines, shown or held for their narration.
    var happened: Int { story.count + held.count }

    private func peopleNow() -> [JSONValue] {
        asTold(panel?["people"]?.array ?? [], told: told, alive: alive)
    }
}

/// `rows` after `before`, each roll line joined to the line it belongs to.
func joined(_ before: [StoryLine], _ rows: [StoryLine], _ rolls: [String: RollToken]) -> [StoryLine] {
    var out = before
    for row in rows {
        if let last = out.last, joins(last, row, rolls) {
            out[out.count - 1].rolls += row.rolls
        } else {
            out.append(row)
        }
    }
    return out
}

private func joins(_ last: StoryLine, _ row: StoryLine, _ rolls: [String: RollToken]) -> Bool {
    guard last.beat == .fact, row.beat == .fact, row.event == "roll", row.rolls.count == 1, let roll = rolls[row.rolls[0]],
        joinsTo.contains(last.event ?? "")
    else { return false }
    if last.event == "combat_started" { return roll.kind == "initiative" }
    return roll.kind != "initiative" && last.actor != nil && last.actor == roll.by
}

func tells(_ rows: [StoryLine], _ person: JSONValue) -> Bool {
    let forms = (person["forms"]?.array ?? []).compactMap(\.string)
    return rows.contains { telling.contains($0.beat) && names($0.text, forms) }
}

/// The card the seat sent, keeping what the table already said on it when it is the same card.
func cardOf(_ before: CardView?, _ card: JSONValue) -> CardView {
    let same = before.map { $0.card["text"] == card["text"] } ?? false
    let votes = (card["said"]?.array ?? []).map {
        CardView.Vote(who: $0["who"]?.string ?? "", name: $0["name"]?.string ?? "", choice: $0["choice"]?.string ?? "")
    }
    var view = CardView(card: card, votes: votes)
    if same, let before {
        if before.votes.count > votes.count { view.votes = before.votes }
        view.own = before.own
        view.decided = before.decided
    }
    if let own = card["own_move"], own.truthy { view.own = own }
    return view
}

/// The engine's record of the table's word on the card: a choice said, an own move, the decision.
func onCard(_ view: CardView, _ event: TableEvent) -> CardView {
    let detail = event.body["event"]
    let actor = detail?["actor"]?.string ?? ""
    let choice = detail?["choice"]?.string ?? ""
    let name = event.body["names"]?[actor]?.string ?? actor
    var view = view
    switch detail?["kind"]?.string {
    case "card_advice":
        // One word per person: a later round's advice replaces the earlier one.
        guard !view.votes.contains(where: { $0.who == actor && $0.choice == choice }) else { return view }
        view.votes = view.votes.filter { $0.who != actor } + [CardView.Vote(who: actor, name: name, choice: choice)]
    case "card_own_move":
        var own: [String: JSONValue] = ["who": .string(actor), "name": .string(name)]
        own["words"] = detail?["words"]
        view.own = .object(own)
    case "card_resolved": view.decided = choice
    default: break
    }
    return view
}

/// The options of `before` that `now` lists as not open, each with the engine's why.
func spentMoves(_ before: TableEvent?, _ now: TableEvent) -> [JSONValue] {
    guard let choices = before?.body["choices"]?.array, let unavailable = now.body["unavailable"]?.array else { return [] }
    let had = Set(choices.compactMap { $0["about"]?["id"]?.string })
    return unavailable.filter { had.contains($0["option"]?.string ?? "") }
}
