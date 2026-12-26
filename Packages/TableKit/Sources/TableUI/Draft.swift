import Foundation
import Seat

/// What the player is about to say, and where the words came from (docs/dock-field-state-design.md §4.1):
/// one for the dock and the arrivals book. Pure: the views draw it, the tests walk it.
public struct Draft: Equatable, Sendable {
    enum Words: Equatable {
        case none
        /// One of the table's suggested lines, untouched.
        case suggested(line: Int, text: String)
        /// The player's own; `from` is the suggested line they changed, if any.
        case own(String, from: Int?)
    }

    private(set) var words = Words.none
    /// Sent, and not yet taken by the table.
    private(set) var sent: Words?
    /// The suggested lines tapped at this question, in order (§6).
    private(set) var tapped: [Int] = []
    /// The last question whose lines themselves, not only the bars that hold their places, were on the screen.
    private var seen: String?

    /// The field's text. A view writes the same text again when nothing was typed: that changes nothing.
    var text: String {
        get {
            switch words {
            case .none: ""
            case .suggested(_, let text), .own(let text, _): text
            }
        }
        set {
            guard newValue != text else { return }
            words = newValue.isEmpty ? .none : .own(newValue, from: line)
        }
    }

    /// Something to send: blank text counts as empty.
    var hasWords: Bool { !said.isEmpty }

    /// The words are the player's own, or a line they changed.
    var isOwn: Bool { if case .own = words { hasWords } else { false } }

    /// The question's suggested lines stood on the screen.
    mutating func see(at question: String) { if seen != question { seen = question } }

    /// What the player did with the question's suggested lines, for the run's record.
    func met(at question: String) -> Wire.SuggestionsMet { .init(seen: seen == question, tapped: tapped) }

    /// A suggested line is tapped: it takes the field, but never from the player's own words.
    mutating func take(_ text: String, line: Int) {
        if isOwn { return }
        tapped.append(line)
        words = .suggested(line: line, text: text)
    }

    /// The arrow: what goes to the table, and the field is empty. Nothing with no words.
    mutating func send() -> Wire.PlayerIntent? {
        guard hasWords else { return nil }
        let edited = if case .own = words { true } else { false }
        let intent = Wire.PlayerIntent.text(.init(suggestion: line.map { .init(edited: edited, n: $0) }, text: said))
        (sent, words) = (words, .none)
        return intent
    }

    /// The table did not get the words, or would not take them: they return, unless others are written by now.
    public mutating func comeBack() {
        if let sent, !hasWords { words = sent }
        sent = nil
    }

    /// The next question: what was sent is taken. Words still here are the player's own, because a
    /// line's number means nothing at another question.
    mutating func nextQuestion() {
        (sent, tapped) = (nil, [])
        if words != .none { words = .own(text, from: nil) }
    }

    /// The suggested line the words are, or came from.
    private var line: Int? {
        switch words {
        case .none: nil
        case .suggested(let line, _): line
        case .own(_, let from): from
        }
    }

    private var said: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
}
