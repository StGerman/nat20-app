import Foundation
import Seat

/// «Лист»: the character sheet the seat showed last, read into its parts (`page/screen.ts` `sheetOf`).
public struct SheetView: Equatable, Sendable, Encodable {
    /// A row: the stats line as tiles (a word over its number), or a label over its parts.
    public enum Row: Equatable, Sendable, Encodable {
        case tiles([Tile])
        case parts(label: String?, parts: [String])

        private enum Keys: String, CodingKey { case tiles, label, parts }

        public func encode(to encoder: Encoder) throws {
            var out = encoder.container(keyedBy: Keys.self)
            switch self {
            case .tiles(let tiles): try out.encode(tiles, forKey: .tiles)
            case .parts(let label, let parts):
                try out.encodeIfPresent(label, forKey: .label)
                try out.encode(parts, forKey: .parts)
            }
        }
    }

    public struct Tile: Equatable, Sendable, Encodable {
        public var label: String
        public var value: String
    }

    /// The seat's first line, cut into the name and who the character is.
    public var title: String?
    public var sub: String?
    /// No sheet yet, or one older than the character: «Лист» says a fresh one comes later.
    public var later: Bool
    public var rows: [Row]
    /// Swift's own (CON-59): the hero's things, nil while the table has sent none.
    public var bag: BagView?
    /// Swift's own: the hero's spells and features, nil while the table says nothing of what they do.
    public var powers: PowersView?
}

extension PageView {
    public func sheetView() -> SheetView {
        let lines = (sheet?.text ?? "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let old = sheet != nil && sheet?.me != meMark
        // The seat's first line is the name, then who the character is: «Брен: человек, воин, уровень 2».
        let head = lines.first
        let cut = head.flatMap { match(#"^(.+?)(?::|,)\s+(.+)$"#, $0) }
        var view = SheetView(title: cut?[1] ?? head, sub: cut?[2], later: sheet == nil || old, rows: [])
        guard sheet != nil else { return view }
        view.bag = bagView()
        view.powers = powersView()
        let words = Words(language)
        let mine = panel?["me"]
        view.rows = lines.dropFirst().map { line in
            // "Label: value" rows read as a label over their parts; the stats line is parts alone.
            let labelled = match(#"^([^:·]{1,40}):\s+(.*)$"#, line)
            let parts = (labelled?[2] ?? line).components(separatedBy: " · ")
            // The stats line («Здоровье 20 из 20 · Защита 19 · …») reads as tiles: a word over its number.
            let tiles = labelled == nil && parts.count > 1 ? parts.map { match(#"^(\D+?)\s+([-+]?\d.*)$"#, $0) } : []
            guard !tiles.isEmpty, tiles.allSatisfy({ $0 != nil }) else { return .parts(label: labelled?[1], parts: parts) }
            // On an old sheet the health is the panel's, as the capsule shows it: never two healths at once.
            return .tiles(
                tiles.enumerated().map { index, tile in
                    let hp = mine.map { words.fill("ui.page.hp", numeral($0["hp"]?.number ?? 0), numeral($0["hp_max"]?.number ?? 0)) }
                    return SheetView.Tile(label: tile?[1] ?? "", value: index == 0 && old && hp != nil ? hp ?? "" : tile?[2] ?? "")
                })
        }
        return view
    }
}

/// The groups of the first match of `pattern` in the whole of `text`, as JavaScript's `exec` gives them.
func match(_ pattern: String, _ text: String) -> [String]? {
    guard let regex = try? NSRegularExpression(pattern: pattern),
        let found = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    else { return nil }
    return (0..<found.numberOfRanges).map { group in Range(found.range(at: group), in: text).map { String(text[$0]) } ?? "" }
}
