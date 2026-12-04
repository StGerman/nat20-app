import Foundation
import Seat

/// The table's words the screen reads (nat20-table `game/test/goldens/words.json`, made into
/// `Words.generated.swift` by ci/pull-goldens.sh): never a hand-copied table word. A word that takes
/// values is a template, `{0}` and `{1}` standing for them.
public struct Words: Sendable {
    private let tree: JSONValue
    private static let all = (try? JSONDecoder().decode(JSONValue.self, from: Data(table.utf8))) ?? .null

    /// The words of a language the table plays in; English for any other.
    public init(_ language: String) {
        tree = Self.all[language] ?? Self.all["en"] ?? .null
    }

    /// The word at a dotted path, such as `ui.page.story`; empty when the table has none there.
    public func text(_ path: String) -> String {
        node(path)?.string ?? ""
    }

    /// The template at `path` with its values put in.
    public func fill(_ path: String, _ values: String...) -> String {
        var out = node(path)?["template"]?.string ?? ""
        for (index, value) in values.enumerated() { out = out.replacingOccurrences(of: "{\(index)}", with: value) }
        return out
    }

    private func node(_ path: String) -> JSONValue? {
        path.split(separator: ".").reduce(Optional(tree)) { at, key in at?[String(key)] }
    }
}

/// A number as JavaScript writes it in a string: `20`, `7.5`.
func numeral(_ number: Double) -> String {
    if number == number.rounded(), abs(number) < 1e15 { return String(Int(number)) }
    return String(number)
}
