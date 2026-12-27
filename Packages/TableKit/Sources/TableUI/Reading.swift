import SwiftUI

/// How far the player has read, and where the story's page goes next (design §7.2, decision 41). It
/// follows new rows to the story's foot only until the first unread one stands at the page's top. Rows
/// are counted from the story's first; positions are points in the story, never on the screen.
struct Reading: Equatable {
    /// Where a row stands in the story.
    struct Span: Equatable {
        var top: CGFloat
        var foot: CGFloat
    }

    /// What of the story is clear of the bars, and where the story ends.
    struct Page: Equatable {
        var top: CGFloat = 0
        var foot: CGFloat = 0
        var end: CGFloat = 0

        /// The row can be read where it stands: whole, or from its top when it is taller than the page.
        func shows(_ row: Span) -> Bool { row.foot <= foot + 12 || row.top <= top + 24 }
    }

    /// The rows as they are laid out: those told, with one after them while the next is awaited or
    /// written. A row far off the page has no span.
    struct Rows {
        var told: Int
        /// The Narrator's words as they come stand after the last told row.
        var writing = false
        /// Any row after the last told one.
        var more = false
        var span: (Int) -> Span?
    }

    /// Where the page goes.
    enum Step: Equatable {
        /// This row at the top, or as near to it as the story's foot lets it.
        case row(Int)
        /// A row taller than the page: this part of it on the page, 0 its top and 1 its foot.
        case part(Int, CGFloat)
        case foot
    }

    /// What the dock and the rest of the screen need to know of it.
    struct Stand: Equatable {
        /// Text the player has not read waits under the dock.
        var waits = false
        /// The story's foot is on the page, or on its way there.
        var atFoot = true
        /// How tall everything since the first unread row is, with the words being written; nil while it
        /// is not known.
        var unread: CGFloat? = 0
    }

    /// The first unread row, and how many rows from the first have been whole on the page.
    private(set) var from = 0
    private(set) var read = 0
    private(set) var stand = Stand()
    private var told = 0
    /// The line that follows the player's last answer.
    private var fresh: Int?
    private var page = Page()
    /// The player's hand left the page somewhere other than where the story keeps it.
    private var away = false
    /// How much was read when the player's hand took the page; nil with no hand on it.
    private var hand: Int?
    /// The player's answer came while the hand was on the page: the page goes to it once the hand is off.
    private var called = false
    /// Where the page is going, so the same way is not started twice.
    private(set) var going: CGFloat?

    /// A page turned by a tap keeps this much of a row taller than the page: two lines of narration.
    private static let kept: CGFloat = 56
    /// The foot counts as reached a waiting row's height before the end.
    private static let near: CGFloat = 44

    /// The story was laid out or the page moved: what is read now, and where the page goes, if anywhere.
    mutating func laid(_ page: Page, _ rows: Rows) -> Step? {
        (self.page, told) = (page, rows.told)
        (from, read) = (min(from, told), min(read, told))
        let shown = stride(from: told - 1, through: read, by: -1).first { rows.span($0).map { $0.foot <= page.foot + 1 } ?? false }
        if let shown { read = shown + 1 }
        let left = page.end - page.foot
        if hand != nil {
            away = !called && !(read == told && left < Self.near)
        } else if left <= 1 {
            away = false
        }
        let room = rows.span(from).map { top($0) - page.top }
        let full = from < told + (rows.more ? 1 : 0) && (room.map { $0 < left - 1 } ?? false)
        let cut = rows.writing && (rows.span(told).map { $0.foot > page.foot + 1 } ?? false)
        stand = Stand(waits: (away || full) && (read < told || cut), atFoot: !(away || full) || left < Self.near, unread: unread(rows))
        guard hand == nil, !away else { return nil }
        guard from < told || rows.more else { return go(left, .foot) }
        // The row has just come, or the story was opened anew far from it.
        guard let room else { return .row(from) }
        return go(min(room, left), .row(from))
    }

    private mutating func go(_ way: CGFloat, _ step: Step) -> Step? {
        guard way > 1 else {
            going = nil
            return nil
        }
        let to = page.top + way
        if let going, abs(going - to) < 1 { return nil }
        going = to
        return step
    }

    private func unread(_ rows: Rows) -> CGFloat? {
        // The words being written count too: a dock that opened over them would have to give way at once,
        // and open again.
        let end = rows.writing ? told : told - 1
        guard from <= end else { return 0 }
        guard let first = rows.span(from), let last = rows.span(end) else { return nil }
        return last.foot - first.top
    }

    /// "Read on": the first row not wholly seen goes to the top. The step is for a row already there and
    /// taller than the page; for any other the next `laid` gives it.
    mutating func turn(_ span: (Int) -> Span?) -> Step? {
        (from, away, going) = (read, false, nil)
        guard let row = span(from), top(row) <= page.top + 1, row.foot > page.foot + 1 else { return nil }
        let height = page.foot - page.top
        let next = min(page.top + max(height - Self.kept, height / 2), row.foot - height)
        return .part(from, (next - row.top) / (row.foot - row.top - height))
    }

    /// Where the first unread row begins: the story's first takes the margin over it with it.
    private func top(_ row: Span) -> CGFloat { from == 0 ? 0 : row.top }

    /// All that is told is read, and the page goes to the foot.
    mutating func readAll() {
        (from, read, away, going, stand) = (told, told, false, nil, Stand())
    }

    /// The player's answer `count` rows into the story, told apart by the id of the line that follows it:
    /// what came before is read, and the page follows what comes of it.
    mutating func answered(_ fresh: Int, after count: Int) {
        guard fresh != self.fresh else { return }
        (self.fresh, from, read, told) = (fresh, count, max(read, count), max(told, count))
        (away, going, stand, called) = (false, nil, Stand(), hand != nil)
    }

    /// The page was sent to `to` and is not there: the next `laid` may send it again.
    mutating func gaveUp(_ to: CGFloat) -> Bool {
        guard going == to, hand == nil else { return false }
        going = nil
        return true
    }

    /// The player's hand is on the page.
    var held: Bool { hand != nil }

    /// The story comes back on the screen: at the first unread row, or at its foot.
    mutating func opened() {
        if read == told { from = told }
        (away, hand, going, called) = (false, nil, nil, false)
    }

    /// The page's scroll went into this phase. The app's own moves are `.animating`. When the phone stands
    /// still for a moment a whole flick lands between two frames, and SwiftUI goes from `.idle` straight to
    /// `.decelerating`: that is the player's hand too.
    mutating func scrolled(_ phase: ScrollPhase) {
        switch phase {
        case .interacting:
            // A touch after the answer is the reader's own wish.
            called = false
            taken()
        case .decelerating: taken()
        case .idle: released()
        default: break
        }
    }

    private mutating func taken() {
        if hand == nil { hand = read }
        going = nil
    }

    /// The page stands, and no hand is on it. Scrolled on past what was unread, the player turned the
    /// page as "Read on" does; it stays where they left it.
    private mutating func released() {
        // The end of a glide, or of one that another took over: the page is still on its way.
        guard let hand else { return }
        if hand < read { from = max(from, hand) }
        (self.hand, going, called) = (nil, nil, false)
    }
}
