import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// When the turn has come to the player (design §8.2): not at every question the table asks.
@MainActor @Suite struct KnockTests {
    private static let told = #"{"event":{"kind":"narration","speaker":"dm","text":"The yard is quiet."}}"#

    private static func round(_ round: Int) -> String {
        let hero = #"{"conditions":[],"effects":[],"handle":"bren","hp":20,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let at = #"{"creatures":[],"down":[],"me":\#(hero),"mode":"combat","next":[],"round":\#(round),"turn":"bren"}"#
        return #"{"event":{"kind":"situation","situation":\#(at)}}"#
    }

    /// The questions that knock, of a table that sends these lines: an event, or the kind of a question.
    private func knocks(_ lines: [String], toldBefore: Int = 0) throws -> [String] {
        let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
        var (view, knock, heard) = (PageView().reduce(.message(.hello(hello))), Knock(), [String]())
        for (number, line) in lines.enumerated() {
            let asks = !line.hasPrefix("{")
            let frame =
                asks
                ? #"{"type":"ask","id":"a\#(number)","prompt":{"kind":"\#(line)"}}"#
                : #"{"type":"event","seq":\#(number + 1),"#
                    + line.dropFirst()
            view = view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8))))
            if asks, knock.comes(Screen(view, toldBefore: toldBefore)) { heard.append("\(line) \(number)") }
        }
        return heard
    }

    /// The strike, the walk and its pick are one turn; the next round is another.
    @Test func aTurnOfAFightKnocksOnce() throws {
        let first = [Self.told, Self.round(1), "combat_turn", "combat_turn", "pick", Self.told, "combat_turn"]
        #expect(try knocks(first + [Self.round(2), "combat_turn"]) == ["combat_turn 2", "combat_turn 8"])
    }

    /// A question that follows the player's own tap, such as the list of moves asked for, calls nobody.
    @Test func aQuestionKnocksWhenSomethingWasTold() throws {
        #expect(try knocks([Self.told, "explore", "explore", Self.told, "card"]) == ["explore 1", "card 4"])
    }

    @Test func aReactionAlwaysKnocks() throws {
        #expect(try knocks([Self.told, Self.round(1), "combat_turn", "reaction", "reaction"]).count == 3)
    }

    /// The question that waited for the phone to come back is on the screen already.
    @Test func whatWasToldBeforeThePhoneCaughtUpIsSilent() throws {
        #expect(try knocks([Self.told, "explore"], toldBefore: 1).isEmpty)
        #expect(try knocks([Self.told, Self.told, "explore"], toldBefore: 1) == ["explore 2"])
    }
}
