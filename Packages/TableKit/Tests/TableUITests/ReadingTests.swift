import SwiftUI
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

        mutating func drag(to place: CGFloat, through phases: [ScrollPhase] = [.interacting, .decelerating]) {
            for phase in phases { reading.scrolled(phase) }
            top = place
            lay()
            reading.scrolled(.idle)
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

    /// The phone stood still for a moment, and the finger came and went between two frames.
    @Test func aFlickNobodySawBeginIsTheReadersToo() {
        var story = Story([200, 200])
        story.answer()
        story.tell(200, 100)
        story.drag(to: 0, through: [.decelerating])
        #expect(story.top == 0)
        story.tell(100)
        #expect(story.top == 0)
    }

    /// The player's words land while the page still runs from a flick. A touch after them is a new wish.
    @Test(arguments: [false, true]) func anAnswerDuringAFlickLeadsToTheFootAfterIt(touchedAgain: Bool) {
        var story = Story([200, 200])
        story.answer()
        story.tell(200, 100)
        story.reading.scrolled(.interacting)
        story.reading.scrolled(.decelerating)
        story.top = 0
        story.lay()
        story.rows.append(60)
        story.answer()
        #expect(story.top == 0, "the page is still the hand's")
        if touchedAgain { story.reading.scrolled(.interacting) }
        story.lay()
        story.reading.scrolled(.idle)
        story.lay()
        #expect(story.top == (touchedAgain ? 0 : story.end - 500))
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

    @Test func aPlaceToldPastTheStorysEndShowsNoRowUnderTheDock() {
        // The system's own words after a scroll to the foot: 208, the dock's room, past where the screen stands.
        let place = StoryLayout.Place(offset: 991, content: 1_451, top: 116, bottom: 206)
        let page = place.page(in: 874)
        #expect(page == .init(top: 899, foot: 1_451, end: 1_451))
        #expect(!page.shows(.init(top: 1_467, foot: 1_555)), "the next row is not there to be written")
        // A story shorter than the page stands as it is told.
        #expect(StoryLayout.Place(offset: -116, content: 300, top: 116, bottom: 206).page(in: 874) == .init(top: 0, foot: 552, end: 300))
    }

    @Test func aWayThatWasLostIsGoneAgain() {
        var reading = Reading()
        reading.answered(0, after: 0)
        let rows = Reading.Rows(told: 3) { .init(top: CGFloat($0) * 300, foot: CGFloat($0) * 300 + 284) }
        let page = Reading.Page(top: 0, foot: 500, end: 884)
        reading.answered(1, after: 1)
        let step1 = reading.laid(page, rows)
        #expect(step1 == .row(1))
        #expect(reading.going == 300)
        // The end of the glide before it does not send the page twice.
        reading.scrolled(.idle)
        let step2 = reading.laid(page, rows)
        #expect(step2 == nil)
        let (other, lost) = (reading.gaveUp(200), reading.gaveUp(300))
        #expect(!other, "another way took over")
        #expect(lost)
        let step3 = reading.laid(page, rows)
        #expect(step3 == .row(1))
        // The page is there: nothing is lost.
        let step4 = reading.laid(.init(top: 300, foot: 800, end: 884), rows)
        #expect(step4 == nil)
        let again = reading.gaveUp(300)
        #expect(!again)
    }
}
