import Seat

/// What the hero can do, on «Лист» (table CHR-33): the spells and the features, each with what it does in
/// the table's words. The app only lays them out.
public struct PowersView: Equatable, Sendable, Encodable {
    public struct Power: Equatable, Sendable, Encodable {
        /// Its place in the list: a hero can have one spell from two sources.
        public var key: String
        public var name: String
        /// A levelled spell's circle, and whether it is held.
        public var side: String?
        /// What it does; nil for one the table has no words for.
        public var line: String?
    }

    public var cantrips: [Power]
    public var spells: [Power]
    public var features: [Power]
}

extension PageView {
    /// The powers of the sheet shown last; nil for a table that tells nothing of them.
    func powersView() -> PowersView? {
        guard let body = sheet?.powers, body["told"]?.object?.isEmpty == false else { return nil }
        let words = PowerWords(language)
        let row = { (index: Int, power: JSONValue) in
            let id = power["id"]?.string ?? ""
            let level = power["level"]?.int ?? 0
            let side = level > 0 ? [words.level(level), power["concentration"] == .bool(true) ? words.held : nil] : []
            return PowersView.Power(
                key: "\(index) \(id)", name: spoken(body["shown"]?[id]?.string) ?? power["name"]?.string ?? id,
                side: side.isEmpty ? nil : side.compactMap(\.self).joined(separator: ", "), line: spoken(body["told"]?[id]?.string))
        }
        let spells = body["sheet"]?["spells"]?.array ?? []
        let isCantrip = { (spell: JSONValue) in (spell["level"]?.int ?? 0) == 0 }
        return PowersView(
            cantrips: spells.filter(isCantrip).enumerated().map(row), spells: spells.filter { !isCantrip($0) }.enumerated().map(row),
            features: (body["sheet"]?["features"]?.array ?? []).enumerated().map(row))
    }
}

/// How the table's `/sheet` text heads its lines of spells and features, in its two languages: the rows
/// that open stand in their place.
let powerLabels: Set<String> = ["Cantrips", "Spells", "Features", "Простые заклинания", "Заклинания", "Умения"]

/// The words on a levelled spell's row, as the table's own `/sheet` text has them.
private struct PowerWords {
    let language: String
    var held: String { language == "ru" ? "удерживать" : "concentration" }
    func level(_ level: Int) -> String { language == "ru" ? "круг \(level)" : "level \(level)" }

    init(_ language: String) { self.language = language }
}

extension DockChrome.Sheet.Group {
    /// What `move` does, on the first row of its kind: a spell stands here once for each target.
    public func told(_ move: Chrome.Move) -> String? {
        moves.first { $0.id == move.id }?.number == move.number ? move.summary : nil
    }
}
