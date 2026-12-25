import Screen

/// One row of the story as it is drawn, in reading order: what was told, then the row held open for
/// what comes next. Rows are added at the end, so a row keeps its place in the count; only a place's
/// opener goes above its narration, and the reader is then taken to be a row further back, never on.
enum StoryItem: Identifiable {
    case line(StoryLine, look: RowLook, key: Int)
    /// New ink on the map (design §6.1).
    case note(MapNote, key: Int)
    /// The stop before a fight; `read` once the player has answered after something was told of it.
    case fight(FightOpening, read: Bool, key: Int)
    /// The narration as it is written.
    case preview(String)
    /// Whose line the story is held open for.
    case waiting(WaitingScreen.Row)

    enum Key: Hashable {
        case line(Int), note(Int), fight(Int), preview, waiting
    }

    var id: Key {
        switch self {
        case .line(_, _, let key): .line(key)
        case .note(_, let key): .note(key)
        case .fight(_, _, let key): .fight(key)
        case .preview: .preview
        case .waiting: .waiting
        }
    }

    var told: Bool {
        switch self {
        case .line, .note, .fight: true
        case .preview, .waiting: false
        }
    }

    /// A place's picture, which rises into the top bar's room when it opens the story.
    var picture: Bool {
        if case .line(let line, _, _) = self { line.picture != nil } else { false }
    }

    /// The line's own id in the story; nil for a held one and for every other row.
    var line: Int? {
        if case .line(let line, _, _) = self { line.id } else { nil }
    }

    /// A new place waiting for the reader (`heldFrom`, decision 34) holds back its line and all after it.
    static func all(_ screen: Screen, heldFrom: Int?) -> [StoryItem] {
        let view = screen.view
        var story = view.story
        if let heldFrom, let at = story.firstIndex(where: { $0.id == heldFrom }) { story = Array(story[..<at]) }
        var items = fights(after: nil, view)
        for (index, line) in story.enumerated() {
            let before = index > 0 ? story[index - 1].beat : nil
            let look = RowLook(
                read: (line.id ?? .max) < view.fresh, capped: line.beat == .narration && (before == .place || before == .plate))
            // A held line has no id yet: its key is below 0.
            items.append(.line(line, look: look, key: line.id ?? -index - 1))
            guard let id = line.id else { continue }
            for (key, note) in view.mapNotes.enumerated() where note.after == id { items.append(.note(note, key: key)) }
            items += fights(after: id, view)
        }
        guard heldFrom == nil else { return items }
        if let text = view.preview, !text.isEmpty {
            items.append(.preview(text))
        } else if let row = screen.waiting?.row {
            items.append(.waiting(row))
        }
        return items
    }

    private static func fights(after id: Int?, _ view: PageView) -> [StoryItem] {
        view.fights.enumerated().filter { $0.element.after == id }
            .map { .fight($0.element, read: (id ?? -1) < view.fresh - 1, key: $0.offset) }
    }
}

/// How a row is drawn, apart from what it says: read before the last answer, or the first paragraph of a place.
struct RowLook: Equatable {
    /// Read before the player last answered: narration drops to `ink-2`.
    var read: Bool
    /// The first narration after a place or its opener takes the drop cap (design §7.2).
    var capped: Bool
}
