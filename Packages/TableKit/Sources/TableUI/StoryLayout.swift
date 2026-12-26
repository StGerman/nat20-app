import CoreGraphics

/// Where the rows and the page stand, as they were last laid out. Drawing never reads it, so a scroll
/// redraws nothing.
@MainActor
final class StoryLayout {
    /// The scroll as the system tells it: the bars' room is part of the insets.
    struct Place: Equatable {
        var offset: CGFloat = 0
        var content: CGFloat = 0
        var top: CGFloat = 0
        var bottom: CGFloat = 0

        /// `height` is the whole scroll view's: the system's `containerSize` leaves the insets out.
        /// The system can tell of a place past the story's end where the screen never goes: no row is seen there.
        func page(in height: CGFloat) -> Reading.Page {
            let (from, room) = (offset + top, height - top - bottom)
            let over = max(0, from + room - max(content, room))
            return .init(top: from - over, foot: from + room - over, end: content)
        }

        /// The bars' room is measured, and the system has it.
        func holds(_ margins: (top: CGFloat, bottom: CGFloat)) -> Bool {
            margins.bottom > 0 && top > margins.top - 1 && bottom > margins.bottom - 1
        }
    }

    var spans: [StoryItem.Key: Reading.Span] = [:]
    var place = Place()
    /// When the first rows were put at their place, since the story is on the screen.
    var opened: ContinuousClock.Instant?
    /// Where the page is about to set off to, and whether `Reading` knew the exact place.
    var next: (step: Reading.Step, items: [StoryItem], placed: Bool)?
    /// Setting off there, and looking whether the page arrived.
    var start, check: Task<Void, Never>?
    /// When a line last came, or a row last changed its height.
    var stirred = ContinuousClock.now
    /// The story stands at its place at once, and does not run there while the table tells it from the start.
    var fresh: Bool { opened.map { $0.duration(to: .now) < .seconds(1) } ?? true }

    /// The story left the screen: nothing of it moves the page any more, and it opens anew when it is back.
    func leave() {
        start?.cancel()
        check?.cancel()
        (next, opened) = (nil, nil)
    }

    func put(_ span: Reading.Span, at row: StoryItem.Key) {
        // A row that only rises with the page is no new layout.
        let tall = spans[row].map { $0.foot - $0.top }
        if tall.map({ abs($0 - (span.foot - span.top)) > 0.5 }) ?? true { stirred = .now }
        spans[row] = span
    }

    func span(_ items: [StoryItem], _ index: Int) -> Reading.Span? {
        items.indices.contains(index) ? spans[items[index].id] : nil
    }
}
