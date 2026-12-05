import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The dock's lines on a fight turn (design §7.1, decisions 32 and 33), on the table's yard tape: a line
/// needs a reason.
@Suite struct FightLinesTests {
    private func docks() throws -> [DockChrome] {
        let tape = try Goldens.lines("yard.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        return try Tape.read(tape).map(Action.init).map { action in
            view = view.reduce(action)
            return Screen(view).chrome.dock
        }
    }

    private func healing(_ move: Chrome.Move) -> Bool {
        ["potion", "second_wind", "heal"].contains { move.id.contains($0) }
    }

    @Test func afterTheMainMoveOnlyAStrikeOrHealingForSomeoneHurt() throws {
        let after = try docks().filter(\.mainMade)
        #expect(!after.isEmpty)
        for dock in after {
            for line in dock.fightLines ?? [] {
                let strike = line.id.hasPrefix("melee_attack") || line.id.hasPrefix("ranged_attack")
                #expect(strike || healing(line), "\(line.id) after the main move")
                if healing(line) { #expect(["bloodied", "down"].contains(line.healthBand ?? "")) }
            }
        }
    }

    @Test func healingStandsOnlyForSomeoneHurtBeforeTheMainMoveToo() throws {
        let lines = try docks().filter { !$0.mainMade }.flatMap { $0.fightLines ?? [] }.filter(healing)
        for line in lines { #expect(["bloodied", "down"].contains(line.healthBand ?? ""), "\(line.id) for someone unhurt") }
    }
}
