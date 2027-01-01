import Foundation
import Testing

@testable import Screen
@testable import Seat

/// A game that another adventure follows at the same table (CON-156), on the table's own tape of the ways a
/// story ends (nat20-table CON-155).
@Suite struct FollowingTests {
    /// The tape's screens in order, after its greeting, and after these lines more.
    private func views(and more: String...) throws -> [PageView] {
        let lines = try [Self.hello] + Goldens.lines("stories-tape.jsonl") + more.map { Data($0.utf8) }
        var view = PageView()
        return try Tape.read(lines.reduce(into: Data()) { $0 += $1 + [10] }).map(Action.init).map { action in
            view = view.reduce(action)
            return view
        }
    }

    private static let hello = Data(
        #"{"message":{"type":"hello","wire":1,"hash":"\#(Wire.hash)","run":"r","language":"en","handle":"bren","title":""}}"#.utf8)

    @Test func whatFollowsIsKeptAndTheStoryIsNotSaidToBeOver() throws {
        let views = try views()
        let last = try #require(views.last)
        #expect(last.follows == "The Silent Mill")
        #expect(last.dock.isEnded)
        #expect(!last.story.contains { $0.text == "The road ends here." })
        let before = views.dropLast()
        #expect(before.allSatisfy { $0.follows == nil })
        #expect(before.last?.story.filter { $0.beat == .end }.count == 3, "the three that nothing follows are told")
    }

    /// The next adventure did not start: one more end says so, and is shown as any other.
    @Test func anEndThatNothingFollowsTakesItBack() throws {
        let last = try #require(try views(and: #"{"seq":6,"seat":"bren","event":{"kind":"end","text":"The mill is shut."}}"#).last)
        #expect(last.follows == nil)
        #expect(last.dock.isEnded)
        #expect(last.story.last?.text == "The mill is shut." && last.story.last?.beat == .end)
    }
}
