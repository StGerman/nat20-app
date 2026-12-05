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

/// One move of a fight turn: every tile the same size, the move on top, its target with a face under
/// it, and what it costs last; "What else" is a tile of the same size with a hairline.
struct MoveTile: View {
    let label: String
    let cost: String?
    var target: String?
    var quiet = false
    let art: ArtCache?
    let action: () -> Void

    static let height: CGFloat = 80

    var body: some View {
        let parts = MoveLabel(label)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(parts.title).font(.subheadline.weight(quiet ? .regular : .semibold)).lineLimit(1).truncationMode(.tail)
                if let line = parts.targetLine {
                    HStack(spacing: 5) {
                        if let target { Portrait(handle: target, name: parts.target ?? "", size: 16, art: art) }
                        Text(line).font(.caption).lineLimit(1).truncationMode(.tail)
                    }
                }
                Spacer(minLength: 0)
                if let cost { Text(cost).font(.caption).foregroundStyle(Theme.ink2).lineLimit(1) }
            }
            .foregroundStyle(quiet ? Theme.ink2 : Theme.ink)
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .topLeading)
            .background(quiet ? .clear : Theme.fill, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                if quiet { RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.rule) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([parts.title, parts.targetLine, cost].compactMap(\.self).joined(separator: ", "))
    }
}
