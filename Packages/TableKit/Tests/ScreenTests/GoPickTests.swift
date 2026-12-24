import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The "Go" pick on the table's own tape (`contract/seat/go-tape.jsonl`, design §7.1, decision 37):
/// what for, then where.
@Suite struct GoPickTests {
    /// The dock at each open pick of the tape, in order. The tape holds no `hello` of its own, so the
    /// yard's opens it.
    private func picks() throws -> [DockChrome] {
        let hello = try Goldens.lines("yard.tape.jsonl").prefix(1)
        let tape = try (hello + Goldens.lines("go-tape.jsonl")).reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        return try Tape.read(tape).map(Action.init).compactMap { action in
            view = view.reduce(action)
            return view.ask?.prompt == .pick ? Screen(view).chrome.dock : nil
        }
    }

    private func lines(_ dock: DockChrome) -> [Chrome.Move] { dock.sheet?.groups.flatMap(\.moves) ?? [] }

    @Test func theFirstStepAsksWhatFor() throws {
        let first = try #require(try picks().first)
        #expect(first.sheet?.lead == "Go. What for?")
        #expect(first.sheet?.pickBack == nil)
        let foe = try #require(lines(first).first { $0.going?.purpose == "foe" })
        #expect(foe.moveName == "At a foe")
        #expect(foe.opensPick)
        #expect(foe.going?.reach == nil)
        #expect(foe.going?.faces.first?.handle == "goblin_2")
        // One friend in the yard: the line goes to her at once, with her face and how far it is.
        let friend = try #require(lines(first).first { $0.going?.purpose == "friend" })
        #expect(friend.targetHandle == "torva")
        #expect(friend.going?.faces.map(\.name) == ["Torva"])
        #expect(!friend.opensPick)
        #expect(friend.going?.reach == "running")
    }

    @Test func theSecondStepSaysWhereAndHowAndNamesItsWayBack() throws {
        let second = try #require(try picks().first { $0.sheet?.lead == "Which one?" })
        #expect(second.sheet?.pickBack == "What for")
        #expect(second.sheet?.pickNote?.hasPrefix("Next to you already: goblin 3") == true)
        let first = try #require(lines(second).first)
        #expect(first.moveName == "Goblin 2")
        #expect(first.going?.under == "by the woodpile")
        #expect(first.going?.reach == "on_foot")
        #expect(first.going?.reachLine == "on foot")
    }

    /// A pick from a table before CON-111 keeps its plain lines.
    @Test func anOlderTablesPickHasNoGoing() throws {
        let tape = try Goldens.lines("yard.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        for action in try Tape.read(tape).map(Action.init) {
            view = view.reduce(action)
            for line in lines(Screen(view).chrome.dock) { #expect(line.going == nil) }
        }
    }
}
