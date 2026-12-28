import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// When "End turn" lights up, and what the dock says over it (design §8.1, decision 57).
@Suite struct EndTurnTests {
    private static let end = #"{"about":{"id":"end_turn"},"act":{"kind":"end_turn"},"label":"End turn","number":1}"#
    private static let strike =
        #"{"about":{"id":"melee_attack"},"act":{"decision":{"option_id":"melee_attack","targets":["wolf_1"]},"kind":"submit"},"#
        + #""label":"Strike","number":2,"target":{"handle":"wolf_1","in_range":true,"name":"Wolf 1","side":"hostile"}}"#
    private static let dash =
        #"{"about":{"id":"dash"},"act":{"decision":{"option_id":"dash"},"kind":"submit"},"label":"Dash","number":3}"#

    /// The dock on the hero's own turn, with what is left of it.
    private func dock(action: Int, bonus: Int, _ choices: String...) throws -> DockChrome {
        try screen(action: action, bonus: bonus, choices).chrome.dock
    }

    private func screen(action: Int, bonus: Int, _ choices: [String], after earlier: [String] = []) throws -> Screen {
        let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
        let budget = #"{"action":\#(action),"bonus_action":\#(bonus),"movement_ft":30,"reaction":1,"speed_ft":30}"#
        let options = #"{"kind":"options","lines":[],"budget":\#(budget),"choices":[\#(choices.joined(separator: ","))]}"#
        let events = (earlier + [options]).enumerated().map { #"{"type":"event","seq":\#($0.offset + 1),"event":\#($0.element)}"# }
        let frames = events + [#"{"type":"ask","id":"a1","prompt":{"kind":"combat_turn"}}"#]
        let view = try frames.reduce(PageView().reduce(.message(.hello(hello)))) { view, frame in
            view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8))))
        }
        return Screen(view)
    }

    @Test func itIsQuietUntilTheMainMoveIsMade() throws {
        let dock = try dock(action: 1, bonus: 1, Self.end, Self.strike)
        #expect(dock.endTurn != nil)
        #expect(!dock.nothingOffered)
    }

    /// The Bonus Action is unspent, and nothing in the dock answers to it: "What else" does not count.
    @Test func itLightsWhenTheDockHasNoLineToOffer() throws {
        let dock = try dock(action: 0, bonus: 1, Self.end, Self.dash)
        #expect(dock.nothingOffered)
        #expect(!dock.saysMore(true), "a lit button and \"you still have time\" are two answers")
        #expect(dock.saysMore(false), "with the light turned off the line is as it was")
    }

    @Test func aStrikeStillOpenKeepsItQuiet() throws {
        let dock = try dock(action: 0, bonus: 1, Self.end, Self.strike)
        #expect(!dock.nothingOffered)
        #expect(dock.saysMore(true))
        #expect(try !self.dock(action: 0, bonus: 0, Self.end, Self.strike).saysMore(true))
    }

    /// The strike's own die is still turning when the table's next options come.
    @Test @MainActor func itLightsOnceTheDieHasStoppedAndOnlyWhenThePlayerWantsIt() throws {
        let roll =
            #"{"advantage":"normal","dice":[{"dice":"1d20","kept":9,"results":[9],"source":"d20"}],"id":"r7","kind":"attack","#
            + #""label":"an attack","outcome":"hit","roller":"bren","total":14,"view":"player"}"#
        let event =
            #"{"event":{"kind":"roll","roll":\#(roll),"seq":1,"text":"Bren strikes.","visibility":{"scope":"public"}},"#
            + #""kind":"engine","names":{"bren":"Bren"},"own":true,"roll":"r7","seq":1,"text":"Bren strikes."}"#
        let screen = try screen(action: 0, bonus: 1, [Self.end, Self.dash], after: [event])
        let state = TableViewState()
        #expect(!state.endTurnLights(screen, on: true), "the die still turns")
        state.dieStopped(on: "r7")
        #expect(state.endTurnLights(screen, on: true))
        #expect(!state.endTurnLights(screen, on: false), "the player turned it off")
    }
}
