import Seat

/// The bag on «Лист» (docs/inventory-design.md §4.3): what the hero has on them and in the pack, as the
/// table's sheet names it. Every line and every button's words are the table's; the app only lays them out.
public struct BagView: Equatable, Sendable, Encodable {
    /// One button of a thing, and the hero's words it sends.
    public struct Move: Equatable, Sendable, Encodable {
        public var line: String
        public var says: String
    }

    public struct Thing: Equatable, Sendable, Encodable {
        /// Its place among the hero's things: the same item can be both in hand and in the pack.
        public var key: String
        public var name: String
        /// What it is for, whom it was taken from, what is in it now: each a line.
        public var lines: [String]
        /// The closed row's own word, for a thing slime or rust has worn: "damaged".
        public var worn: String?
        /// None in a fight: there a thing's use is one of the dock's moves (R7).
        public var moves: [Move]
        /// The words that hand it over, `{who}` for the name; nil for what does not change hands.
        public var give: String?
    }

    /// Someone of the party who stands here, whom a thing can be handed to.
    public struct Friend: Equatable, Sendable, Encodable {
        public var handle: String
        public var name: String
        /// How they stand, in the table's word for the health band.
        public var health: String
        public var hurt: Bool
    }

    public var onYou: [Thing]
    public var inPack: [Thing]
    /// What is in the purse, without the word «Кошелёк», which heads it.
    public var purse: String?
    public var friends: [Friend]
    /// The table waits for the hero's own words, so a button can be pressed.
    public var open: Bool
}

/// The search line after a fight (docs/inventory-design.md §4.2), and the words it sends.
public struct SearchLine: Equatable, Sendable, Encodable {
    public var line: String
    public var says: String
}

extension BagView.Thing {
    /// The hero's words that hand it to `friend`.
    public func handed(to friend: BagView.Friend) -> String? {
        give?.replacingOccurrences(of: "{who}", with: friend.name)
    }
}

extension PageView {
    private var fighting: Bool { panel?["mode"]?.string == "combat" }

    /// The table asked what the hero does, out of a fight: words sent now are the hero's own.
    private var takesWords: Bool {
        if case .input = dock { return ask != nil && !fighting }
        return false
    }

    /// The things of the sheet shown last; nil for a table that sends none.
    func bagView() -> BagView? {
        guard let sheet, sheet.things != nil || sheet.purse != nil else { return nil }
        let rows = (sheet.things ?? []).enumerated().map { index, thing in
            (thing["group"]?.string, row(thing, key: "\(index) \(thing["id"]?.string ?? "")"))
        }
        return BagView(
            onYou: rows.filter { $0.0 == "on_you" }.map(\.1),
            // A group this app does not know is still something the hero carries.
            inPack: rows.filter { $0.0 != "on_you" }.map(\.1),
            purse: spoken(sheet.purse).map { match(#"^[^:]{1,40}:\s+(.+)$"#, $0)?[1] ?? $0 },
            friends: friends(), open: takesWords)
    }

    private func row(_ thing: JSONValue, key: String) -> BagView.Thing {
        let count = thing["quantity"]?.int ?? 1
        let moves = (thing["moves"]?.array ?? []).compactMap { move in
            spoken(move["line"]?.string).flatMap { line in spoken(move["says"]?.string).map { BagView.Move(line: line, says: $0) } }
        }
        return BagView.Thing(
            key: key, name: (thing["name"]?.string ?? "") + (count > 1 ? " ×\(count)" : ""),
            lines: ["from", "line", "state"].compactMap { spoken(thing[$0]?.string) }, worn: spoken(thing["worn"]?.string),
            moves: fighting ? [] : moves, give: fighting ? nil : spoken(thing["give"]?.string))
    }

    /// The party members the panel shows here, the fallen too: a potion may be for them.
    private func friends() -> [BagView.Friend] {
        let words = Words(language)
        return (panel?["creatures"]?.array ?? []).filter { $0["side"]?.string == "party" }.compactMap { creature in
            guard let handle = creature["handle"]?.string, handle != me else { return nil }
            let band = creature["health"]?.string ?? ""
            let health = band == "down" ? words.text("ui.page.unconscious") : words.text("ui.panel.health.\(band)")
            let name = panel?["shown"]?[handle]?.string ?? creature["name"]?.string ?? named(handle)
            return BagView.Friend(handle: handle, name: capitalized(name), health: health, hurt: band != "unhurt")
        }
    }

    /// The search line, while the table offers it and waits for the hero's words.
    func searchLine() -> SearchLine? {
        guard takesWords, let search = situation?.body["search"], let line = spoken(search["line"]?.string),
            let says = spoken(search["says"]?.string)
        else { return nil }
        return SearchLine(line: line, says: says)
    }

    /// A thing came into the hero's own pack, taken from the fallen or picked up.
    func isFound(_ event: JSONValue?) -> Bool {
        switch event?["kind"]?.string {
        case "ledger": event?["reason"]?.string == "loot" && event?["to"]?.string == me && event?["what"]?["kind"]?.string == "item"
        case "item_picked_up": event?["actor"]?.string == me
        default: false
        }
    }
}

extension SheetView {
    /// The rows under the bag and the powers: the text's own lines of what those two show stay out.
    public var rest: [Row] {
        rows.filter { row in
            guard case .parts(let label, let parts) = row else { return false }
            if let label { return !(bag != nil && bagLabels.contains(label)) && !(powers != nil && powerLabels.contains(label)) }
            // An empty purse is a sentence with no label.
            return bag == nil || parts.joined(separator: " · ") != bag?.purse
        }
    }

    /// The stats, which stand over the bag (question 5: the things right under the health).
    public var stats: [Row] { rows.filter(\.isTiles) }
}

extension SheetView.Row {
    var isTiles: Bool {
        if case .tiles = self { return true }
        return false
    }
}

/// How the table's `/sheet` text heads its lines of things and of coins, in its two languages.
private let bagLabels: Set<String> = ["Equipment", "Снаряжение", "Purse", "Кошелёк"]
