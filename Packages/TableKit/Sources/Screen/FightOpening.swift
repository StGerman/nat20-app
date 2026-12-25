import Seat

/// A fight as it opens (design §7.2, decision 42): who stands against the player, by the place they
/// stand at, and who goes first. It stays in the story after the row `after`. No feet and nothing of
/// the foes' health (Rule 3).
public struct FightOpening: Equatable, Sendable, Encodable {
    /// Where foes stand, for the words the views say it in.
    public enum Spot: Hashable, Sendable, Encodable {
        /// By a landmark, as the table names it.
        case by(String)
        /// Within the player's reach.
        case beside
        /// Near nothing that has a name.
        case open
    }

    public struct Foe: Equatable, Sendable, Encodable {
        public var handle: String
        public var name: String
    }

    /// The foes at one place.
    public struct Foes: Equatable, Sendable, Encodable {
        public var each: [Foe]
        /// Nil when the table has not said where they stand.
        public var spot: Spot?

        /// "Goblin 1, 2": the names, one word for those who differ only by number.
        public var names: String { together(each.map(\.name)) }
    }

    /// The line that opened the fight, and the panels the table had sent by then.
    struct Start: Equatable, Sendable, Encodable {
        var event: TableEvent
        var panels: [TableEvent]
    }

    /// The story row it follows; nil when the fight opens the story.
    public var after: Int?
    /// Only those the table has shown: whose side a stranger is on is not known before that.
    public var foes: [Foes]
    /// Who goes first, as a name in the middle of a sentence; nil when it is the player.
    public var first: String?
    /// Someone came with the fight, and no panel has shown them yet.
    var start: Start?
}

/// Closer than this two creatures stand next to each other, and a creature is by a landmark (the
/// table's `NEXT_TO_FT` and `BY_FT`, `go_menu.rs`).
private let (nextTo, near) = (7.5, 15.0)

/// One foe on the ground: how far from the player, and by what.
private struct Standing {
    var handle: String
    var spot: FightOpening.Spot?
    var apart = Double.infinity
}

extension PageView {
    /// The story takes the fight's opening when the engine starts one.
    func fought(_ event: TableEvent) -> PageView {
        guard event.body["event"]?["kind"]?.string == "combat_started" else { return self }
        // The shown panel, then the one still waiting for its narration: the first knows where they stood
        // before anybody moved, the second everyone who has come since.
        let start = FightOpening.Start(event: event, panels: [situation, frame].compactMap(\.self))
        let strangers = fighters(event).filter { isStranger($0) && side($0, start.panels) == nil }
        var page = self
        page.fights.append(
            FightOpening(
                after: story.last?.id, foes: foes(start) { $0 == "hostile" },
                first: fighters(event).first.flatMap { goesFirst($0, event) }, start: strangers.isEmpty ? nil : start))
        return page
    }

    /// The first panel after a fight opened shows who came with it, and where: a card's wolves, and the
    /// merchant's horse, who is nobody's foe. One it does not show either is a foe with no place.
    func met(_ panel: TableEvent) -> PageView {
        guard panel.body["situation"]?.truthy == true, let last = fights.indices.last, var start = fights[last].start else { return self }
        start.panels.append(panel)
        var page = self
        page.fights[last].foes = foes(start) { $0 == nil || $0 == "hostile" }
        page.fights[last].start = nil
        return page
    }

    private func fighters(_ event: TableEvent) -> [String] {
        (event.body["event"]?["participants"]?.array ?? []).compactMap(\.string)
    }

    /// The foes by their side, grouped by where they stand, the nearest group first.
    private func foes(_ start: FightOpening.Start, against: (String?) -> Bool) -> [FightOpening.Foes] {
        let standing = fighters(start.event).filter { isStranger($0) && against(side($0, start.panels)) }
            .map { standing($0, start.panels) }.sorted { ($0.apart, $0.handle) < ($1.apart, $1.handle) }
        var spots: [FightOpening.Spot?] = []
        for foe in standing where !spots.contains(foe.spot) { spots.append(foe.spot) }
        return spots.map { spot in
            let handles = standing.filter { $0.spot == spot }.map(\.handle).sorted()
            return FightOpening.Foes(each: handles.map { .init(handle: $0, name: fighter($0, start.event)) }, spot: spot)
        }
    }

    /// Neither the player nor one of the party.
    private func isStranger(_ handle: String) -> Bool { handle != me && hello?.hello.names?[handle] == nil }

    /// Their side by the last panel that shows them; nil while none does.
    private func side(_ handle: String, _ panels: [TableEvent]) -> String? {
        panels.compactMap { panel in
            panel.body["situation"]?["creatures"]?.array?.first { $0["handle"]?.string == handle }?["side"]?.string
        }.last
    }

    private func standing(_ handle: String, _ panels: [TableEvent]) -> Standing {
        guard let positions = panels.compactMap({ $0.body["positions"] }).first(where: { $0["creatures"]?[handle] != nil }) else {
            return Standing(handle: handle)
        }
        let at = Feet(positions["creatures"]?[handle])
        let apart = at.apart(Feet(positions["me"]))
        if apart <= nextTo { return Standing(handle: handle, spot: .beside, apart: apart) }
        let marks = (positions["anchors"]?.array ?? []).map { (name: $0["name"]?.string ?? "", far: at.apart(Feet($0["position_ft"]))) }
        let nearest = marks.filter { $0.far <= near && !$0.name.isEmpty }.min { $0.far < $1.far }
        return Standing(handle: handle, spot: nearest.map { .by($0.name) } ?? .open, apart: apart)
    }

    /// A fighter as the fight's own line names them.
    private func fighter(_ handle: String, _ event: TableEvent) -> String {
        event.body["names"]?[handle]?.string ?? shownName(handle)
    }

    /// Nil for the player. "goblin 2" is a word, "Torva" and a foe the party knows by name are names.
    private func goesFirst(_ handle: String, _ event: TableEvent) -> String? {
        guard handle != me else { return nil }
        let name = fighter(handle, event)
        let known = hello?.hello.names?[handle] != nil || people.contains { $0["id"]?.string == handle }
        return known ? name : name.prefix(1).lowercased() + name.dropFirst()
    }
}

/// "Goblin 1", "Goblin 2" and "Boss" as "Goblin 1, 2, Boss".
func together(_ names: [String]) -> String {
    var said: [String] = []
    var stem: Substring?
    for name in names {
        let parts = name.split(separator: " ")
        let number = parts.count > 1 && parts.last.map { $0.allSatisfy(\.isNumber) } == true ? parts.last : nil
        let word = number.map { name.dropLast($0.count + 1) }
        said.append(word != nil && word == stem ? number.map(String.init) ?? name : name)
        stem = word
    }
    return said.joined(separator: ", ")
}
