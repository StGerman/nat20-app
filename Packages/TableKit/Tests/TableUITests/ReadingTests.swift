import Foundation
import Testing

@testable import TableUI

/// The page that waits for the reader (design §7.2, decision 41), over rows of given heights.
@Suite struct ReadingTests {
    /// A story of rows 16 apart on a page 500 high, and the scroll view that goes where it is told.
    private struct Story {
        var rows: [CGFloat]
        var after: CGFloat?
        var writing = false
        var page: CGFloat = 500
        var top: CGFloat = 0
        var reading = Reading()

        init(_ rows: [CGFloat] = []) {
            self.rows = rows
            reading.answered(0, after: 0)
            lay()
        }

        var end: CGFloat { (rows + [after].compactMap(\.self)).reduce(16) { $0 + $1 + 16 } }

        func span(_ index: Int) -> Reading.Span? {
            let all = rows + [after].compactMap(\.self)
            guard all.indices.contains(index) else { return nil }
            let top = all[..<index].reduce(16) { $0 + $1 + 16 }
            return .init(top: top, foot: top + all[index])
        }

        /// Lays the story out and scrolls, until the page stands.
        mutating func lay() {
            for _ in 0..<9 {
                let rows = Reading.Rows(told: rows.count, writing: writing, more: after != nil, span: span)
                guard let step = reading.laid(.init(top: top, foot: top + page, end: max(end, top + page)), rows) else { return }
                go(step)
            }
            Issue.record("the page never stands")
        }

        private mutating func go(_ step: Reading.Step) {
            let last = max(0, end - page)
            switch step {
            case .row(let index): top = min(span(index)?.top ?? last, last)
            case .part(let index, let part):
                guard let row = span(index) else { return }
                top = min(row.top + part * (row.foot - row.top - page), last)
            case .foot: top = last
            }
        }

        mutating func tell(_ heights: CGFloat...) {
            rows += heights
            lay()
        }

        mutating func readOn() {
            if let step = reading.turn(span) { go(step) }
            lay()
        }

        mutating func drag(to place: CGFloat) {
            reading.taken()
            top = place
            lay()
            reading.released()
            lay()
        }

        mutating func answer() {
            reading.answered(rows.count, after: rows.count)
            lay()
        }
    }

    @Test func theStoryFollowsNewLinesUntilTheFirstUnreadOneIsAtTheTop() {
        var story = Story([100, 100])
        #expect(story.top == 0 && !story.reading.stand.waits)
        // Three answers on, the lines before them are read: new ones may push them off the page.
        story.answer()
        story.tell(200)
        #expect(!story.reading.stand.waits)
        story.tell(200)
        #expect(story.top == story.end - 500, "it stands at the foot")
        #expect(!story.reading.stand.waits)
        story.tell(200)
        #expect(story.top == story.span(2)?.top, "the first unread line is at the top")
        #expect(story.reading.stand.waits)
        let stood = story.top
        story.tell(80, 80, 300)
        #expect(story.top == stood, "and nothing told after moves it")
    }

    @Test func aBurstOfLinesNeverPushesTheFirstOfThemAway() {
        var story = Story([400])
        story.answer()
        story.tell(200, 200, 200, 200)
        #expect(story.top == story.span(1)?.top)
        #expect(story.reading.stand.waits)
    }

    @Test func readOnBringsTheFirstLineNotWhollySeenToTheTop() {
        var story = Story([200, 200, 200, 200, 200])
        #expect(story.top == 0 && story.reading.read == 2)
        story.readOn()
        #expect(story.top == story.span(2)?.top)
        #expect(story.reading.stand.waits, "the fifth is cut by the dock")
        story.readOn()
        #expect(story.top == story.end - 500, "as near to the top as the foot lets it")
        #expect(!story.reading.stand.waits && story.reading.stand.atFoot)
        // The story follows again, until the line he turned to is at the top.
        story.tell(100)
        #expect(!story.reading.stand.waits)
        story.tell(300)
        #expect(story.top == story.span(4)?.top)
        #expect(story.reading.stand.waits)
    }

    @Test func aRowTallerThanThePageIsReadByThePage() {
        var story = Story([1_200, 100])
        story.readOn()
        #expect(abs(story.top - 444) < 1, "a page less two lines")
        story.readOn()
        #expect(abs(story.top - 716) < 1, "its foot on the page")
        #expect(story.reading.read == 1 && story.reading.stand.waits)
        story.readOn()
        #expect(!story.reading.stand.waits)
    }

    @Test func aReaderWhoScrolledBackIsNeverMoved() {
        var story = Story([200, 200])
        story.answer()
        story.tell(200, 100)
        story.drag(to: 0)
        #expect(!story.reading.stand.waits, "all of it was read")
        #expect(!story.reading.stand.atFoot)
        story.tell(100)
        #expect(story.top == 0)
        #expect(story.reading.stand.waits)
        story.readOn()
        #expect(!story.reading.stand.waits)
        #expect(story.top == story.end - 500)
    }

    @Test func scrollingOnByHandTurnsThePage() {
        var story = Story([200, 200, 200, 200])
        #expect(story.reading.stand.waits)
        story.drag(to: story.end - 500)
        #expect(!story.reading.stand.waits)
        #expect(story.reading.from == 2)
        story.tell(40)
        #expect(story.top == story.end - 500, "the lines he read before go")
        story.tell(200)
        #expect(story.top == story.span(2)?.top, "the first he had not, never")
    }

    @Test func theRowHeldForWhoIsThinkingPushesNothingAway() {
        var story = Story([300])
        story.answer()
        story.tell(240, 230)
        #expect(story.top == story.span(1)?.top)
        story.after = 60
        story.lay()
        #expect(story.top == story.span(1)?.top)
        #expect(!story.reading.stand.waits, "a wait is not text")
        #expect(!story.reading.stand.atFoot, "so the dock names it")
        // The words written in its place are.
        (story.after, story.writing) = (120, true)
        story.lay()
        #expect(story.reading.stand.waits)
        #expect(story.reading.stand.unread == 622, "and the dock counts them before it opens")
        story.readOn()
        #expect(story.top == story.span(3)?.top || story.top == story.end - 500)
    }

    @Test func theAnswerLeadsToTheFootAndCountsAsRead() {
        var story = Story([200, 200, 200, 200])
        story.answer()
        #expect(story.top == story.end - 500)
        #expect(!story.reading.stand.waits)
        #expect(story.reading.stand.unread == 0)
        story.tell(50, 60)
        #expect(story.reading.stand.unread == 126)
    }

    @Test func aStoryOpenedAnewStandsAtItsFirstUnreadRow() {
        var story = Story([200, 200, 200, 200, 200, 200])
        story.readOn()
        story.top = 0
        story.reading.opened()
        story.lay()
        #expect(story.top == story.span(2)?.top)
        // With all of it read, at its foot.
        story.reading.readAll()
        story.top = 0
        story.reading.opened()
        story.lay()
        #expect(story.top == story.end - 500)
    }
}
