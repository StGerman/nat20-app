import Foundation
import Testing

@testable import Screen
@testable import Seat

/// What is left of the use a move spends, "2 left" on its line (table CON-115): its own, or the pool
/// its cost names.
@Suite struct UsesLeftTests {
    private func left(_ about: String) throws -> Double? {
        let pools = [("monk.focus_point", 2), ("fighter.second_wind", 1), ("sorcerer.sorcery_points", 3)]
        let uses = try pools.map { id, remaining in
            try JSONValue(parsing: Data(#"{"id":"\#(id)","name":"A pool","remaining":\#(remaining),"max":3}"#.utf8))
        }
        let choice = Choice(body: try JSONValue(parsing: Data(#"{"number":1,"label":"A move","about":\#(about)}"#.utf8)))
        return usesLeft(of: choice, in: uses)
    }

    @Test func aMovesOwnUse() throws {
        #expect(try left(#"{"id":"fighter/second_wind","cost":{"action":0,"bonus_action":1}}"#) == 1)
    }

    @Test func thePoolItsCostNames() throws {
        let cost = #"{"action":0,"bonus_action":1,"pool":{"id":"monk.focus_point","amount":1}}"#
        #expect(try left(#"{"id":"monk/flurry_of_blows","cost":\#(cost)}"#) == 2)
    }

    @Test func aSpellFromASlotKeepsItsSlot() throws {
        let cost = #"{"action":1,"bonus_action":0,"spell_slot":1,"pool":{"id":"sorcerer.sorcery_points","amount":1}}"#
        #expect(try left(#"{"id":"cast/magic_missile/1","cost":\#(cost)}"#) == nil)
    }

    @Test func aMoveThatSpendsNone() throws {
        #expect(try left(#"{"id":"melee_attack","cost":{"action":1,"bonus_action":0}}"#) == nil)
        #expect(try left(#"{"id":"end_turn"}"#) == nil)
    }
}
