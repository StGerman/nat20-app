import ArtCache
import SwiftUI

/// A move's label as the table writes it, «Удар длинным мечом → гоблин 1 (подойти)», cut into the move,
/// its target and the walk note, so the tile can show each on its own line without the arrow.
struct MoveLabel: Equatable {
    var title: String
    var target: String?
    var note: String?

    init(_ label: String) {
        guard let arrow = label.range(of: " → ") else {
            title = label
            return
        }
        title = String(label[..<arrow.lowerBound])
        var target = String(label[arrow.upperBound...])
        if target.hasSuffix(")"), let open = target.range(of: " (", options: .backwards) {
            note = String(target[open.upperBound..<target.index(before: target.endIndex)])
            target = String(target[..<open.lowerBound])
        }
        self.target = target
    }

    init(title: String, target: String? = nil, note: String? = nil) {
        (self.title, self.target, self.note) = (title, target, note)
    }

    /// The target line: «гоблин 1 · подойти».
    var targetLine: String? {
        target.map { target in note.map { "\(target) · \($0)" } ?? target }
    }
}
