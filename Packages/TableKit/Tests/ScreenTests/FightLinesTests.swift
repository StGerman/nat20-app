import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The dock's lines on a fight turn (design §7.1, decisions 32 and 33), on the table's yard tape: a line
/// needs a reason.
@Suite struct FightLinesTests {
    private func docks(_ change: (Data) throws -> Data = { $0 }) throws -> [DockChrome] {
        let tape = try Goldens.lines("yard.tape.jsonl").reduce(into: Data()) { $0 += try change($1) + [10] }
        var view = PageView()
        return try Tape.read(tape).map(Action.init).map { action in
            view = view.reduce(action)
            return Screen(view).chrome.dock
        }
    }

    private func healing(_ move: Chrome.Move) -> Bool { move.moveHeals }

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

    /// The line of the tape with every foe of its panel among the fallen.
    private func foesFallen(_ line: Data) throws -> Data {
        guard var tape = try JSONSerialization.jsonObject(with: line) as? [String: Any],
            var event = tape["event"] as? [String: Any], var panel = event["situation"] as? [String: Any],
            let creatures = panel["creatures"] as? [[String: Any]]
        else { return line }
        let foes = creatures.filter { $0["side"] as? String == "hostile" }.compactMap { $0["handle"] as? String }
        panel["creatures"] = creatures.filter { $0["side"] as? String != "hostile" }
        panel["down"] = foes
        event["situation"] = panel
        tape["event"] = event
        return try JSONSerialization.data(withJSONObject: tape)
    }

    @Test func aStrikeAtAFoeWhoLiesUnconsciousSaysSo() throws {
        let strikes = { (docks: [DockChrome]) in
            docks.flatMap { $0.fightLines ?? [] }.filter { $0.id.hasPrefix("melee_attack") || $0.id.hasPrefix("ranged_attack") }
        }
        let fallen = strikes(try docks(foesFallen))
        #expect(!fallen.isEmpty)
        for line in fallen { #expect(line.healthBand == "down", "\(line.id)") }
        for line in strikes(try docks()) { #expect(line.healthBand == nil, "\(line.id)") }
    }
}
