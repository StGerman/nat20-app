import Testing

@testable import TableUI

/// The ink hand of the arrivals book (design §8.1, decision 58).
@Suite struct HandWorkTests {
    /// Line after line: the second one starts when the first is done.
    @Test func thePenGoesLineAfterLine() {
        #expect(HandRenderer.reach(0, along: [200, 100]) == [0, 0])
        #expect(HandRenderer.reach(0.5, along: [200, 100]) == [150, 0])
        #expect(HandRenderer.reach(0.8, along: [200, 100]) == [200, 40])
        #expect(HandRenderer.reach(1, along: [200, 100]) == [200, 100])
        #expect(HandRenderer.reach(1, along: []) == [])
    }

    @Test func theQuillGoesAcrossAndBack() {
        #expect(WritingFeather.stroke(after: 0) == .init())
        #expect(WritingFeather.stroke(after: 0.7 * 0.65).across > 5.99)
        for step in 0...600 {
            let stroke = WritingFeather.stroke(after: Double(step) / 30)
            #expect((0...6).contains(stroke.across) && (-1...1).contains(stroke.down) && (-7...4).contains(stroke.turn))
        }
    }

    /// After 8 s a stroke takes 1.2 s: it slows, and does not jump as it does.
    @Test func aLongWaitIsSlower() {
        let (before, after) = (WritingFeather.stroke(after: 7.999), WritingFeather.stroke(after: 8.001))
        #expect(abs(before.across - after.across) < 0.1)
        let again = WritingFeather.stroke(after: 9 + 1.2)
        #expect(abs(again.across - WritingFeather.stroke(after: 9).across) < 0.001)
    }
}
