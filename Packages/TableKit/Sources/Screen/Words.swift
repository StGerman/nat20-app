import Foundation
import Seat

/// The table's words the screen reads (nat20-table `contract/seat/goldens/words.json`, made into
/// `Words.generated.swift` by ci/pull-goldens.sh): never a hand-copied table word. A word that takes
/// values is a template, `{0}` and `{1}` standing for them; one whose words follow a number has a
/// template per plural form, one that takes a value from a closed set has the words of each, and one
/// that can be missing its value has the words for that (`none`).
public struct Words: Sendable {
    private let tree: JSONValue
    private let language: String
    private static let all = (try? JSONDecoder().decode(JSONValue.self, from: Data(table.utf8))) ?? .null

    /// The words of a language the table plays in; English for any other.
    public init(_ language: String) {
        self.language = Self.all[language] == nil ? "en" : language
        tree = Self.all[self.language] ?? .null
    }

    /// The word at a dotted path, such as `ui.page.story`; empty when the table has none there.
    public func text(_ path: String) -> String {
        node(path)?.string ?? ""
    }

    /// The word at `path` with its values put in; `nil` as the first value is the missing one.
    public func fill(_ path: String, _ values: String?...) -> String {
        guard let entry = node(path) else { return "" }
        if let byValue = entry["by"] { return byValue[values.first.flatMap { $0 } ?? ""]?.string ?? "" }
        if values.first.flatMap({ $0 }) == nil, let none = entry["none"]?.string { return none }
        var out = entry["template"]?.string ?? ""
        if let plural = entry["plural"], let arg = plural["arg"]?.int, arg < values.count {
            out = plural[form(Double(values[arg] ?? "") ?? 0)]?.string ?? ""
        }
        for (index, value) in values.enumerated() { out = out.replacingOccurrences(of: "{\(index)}", with: value ?? "") }
        return out
    }

    /// The plural form a number takes, as the table's `plural.ts` reckons it on any number (2.5 is
    /// «фута»): Russian one, few or many; English one or many.
    func form(_ count: Double) -> String {
        guard language == "ru" else { return count == 1 ? "one" : "many" }
        let ten = count.truncatingRemainder(dividingBy: 10), hundred = count.truncatingRemainder(dividingBy: 100)
        if ten == 1, hundred != 11 { return "one" }
        return ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14) ? "few" : "many"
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
