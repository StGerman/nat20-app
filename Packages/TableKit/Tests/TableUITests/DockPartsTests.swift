import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// What stands in the whole dock (docs/dock-field-state-design.md §4.2).
@Suite struct DockPartsTests {
    private func screen(_ prompt: String, _ events: String..., card: String? = nil) throws -> Screen {
        let hello = Wire.HostMessage.HelloBody(
            handle: "bren", hash: Wire.hash, language: .en, names: ["bren": "Bren"], run: "r", seq: 0, title: "t", wire: Wire.version)
        let told = events.enumerated().map { #"{"type":"event","seq":\#($0.offset + 1),"event":\#($0.element)}"# }
        let ask = #"{"type":"ask","id":"a1","prompt":{"kind":"\#(prompt)"}}"#
        var view = try (told + [ask]).reduce(PageView().reduce(.message(.hello(hello)))) { view, frame in
            view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8))))
        }
        if let card { view.card = CardView(card: try JSONDecoder().decode(JSONValue.self, from: Data(card.utf8)), votes: []) }
        return Screen(view)
    }

    private func parts(_ screen: Screen, _ words: String = "", typing: Bool = false, health: Bool = false) -> DockParts {
        var draft = Draft()
        draft.text = words
        return DockParts(screen, draft: draft, typing: typing, healthStands: health)
    }

    private static let turn =
        #"{"kind":"options","lines":[],"budget":{"action":1,"bonus_action":1,"movement_ft":30,"reaction":1,"speed_ft":30},"choices":"#
        + #"[{"about":{"id":"dodge"},"act":{"decision":{"option_id":"dodge"},"kind":"submit"},"label":"Dodge","number":1}]}"#
    private static let pick =
        #"{"kind":"options","lines":[],"choices":[{"about":{"id":"wolf"},"act":{"kind":"choose"},"label":"The wolf","number":1}]}"#
    private static let card = #"{"text":"Wolves.","choices":[{"id":"stand","text":"Stand."}]}"#

    private static func panel(_ mode: String, hp: Int) -> String {
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":\#(hp),"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        return #"{"kind":"situation","situation":{"creatures":[],"down":[],"mode":"\#(mode)","next":[],"me":\#(me)}}"#
    }

    @Test func aQuietQuestionIsTheFieldAlone() throws {
        let screen = try screen("explore")
        #expect(parts(screen).lines == .none)
        #expect(parts(screen).field == .init(alone: false, orOwn: false))
        #expect(parts(screen, typing: true).field == .init(alone: true, orOwn: false))
    }

    /// While the player types the moves fold away, and the glass is the field.
    @Test func aFightsMovesFoldWhileTyping() throws {
        let screen = try screen("combat_turn", Self.turn)
        #expect(parts(screen).lines == .fight)
        #expect(parts(screen).field == .init(alone: false, orOwn: true))
        #expect(parts(screen, typing: true).lines == .none)
        #expect(parts(screen, typing: true).field?.alone == true)
    }

    /// A card's choices and a reaction's answers are the question being answered: they stay.
    @Test func aCardAndAReactionStayWhileTyping() throws {
        for (screen, lines) in [(try screen("card", card: Self.card), DockParts.Lines.card), (try screen("reaction"), .reaction)] {
            for typing in [false, true] {
                #expect(parts(screen, typing: typing).lines == lines)
                #expect(parts(screen, typing: typing).field?.alone == false)
            }
        }
    }

    @Test func aPickIsAnsweredFromItsListOnly() throws {
        let parts = parts(try screen("pick", Self.pick))
        #expect(parts.lines == .pick)
        #expect(parts.field == nil)
    }

    /// The hero beside an empty field, the arrow inside one with words, and blank text is no words.
    @Test func theHeroOrTheArrow() throws {
        let screen = try screen("explore")
        #expect(parts(screen).side == .hero)
        #expect(parts(screen, " \n").side == .hero)
        #expect(parts(screen, "I knock").side == .send)
    }

    @Test func theHealthLineFoldsWithTheMoves() throws {
        let screen = try screen("explore", Self.panel("explore", hp: 17))
        #expect(parts(screen, health: true).health)
        #expect(!parts(screen).health)
        #expect(!parts(screen, typing: true, health: true).health)
        #expect(!parts(try self.screen("explore"), health: true).health, "no hero yet")
    }

    @Test func healthIsNeededInAFightAndWhileHurt() throws {
        for (mode, hp, needed) in [("explore", 20, false), ("explore", 19, true), ("combat", 20, true)] {
            #expect(HealthStand.Moment(try screen("explore", Self.panel(mode, hp: hp))) == .init(needed: needed, question: "a1"))
        }
    }

    /// Whether the line stands at each moment in turn.
    private func stands(_ moments: (needed: Bool, question: String?)...) -> [Bool] {
        var stand = HealthStand()
        return moments.map {
            let moment = HealthStand.Moment(needed: $0.needed, question: $0.question)
            defer { stand.see(moment) }
            return stand.stands(at: moment)
        }
    }

    @Test func aWholeHeroOutOfAFightHasNoLine() {
        #expect(stands((false, nil), (false, "a1"), (false, nil)) == [false, false, false])
    }

    /// Healed while the question is open, then told; the next question takes the line away.
    @Test func aHealingIsSeenUntilTheNextQuestion() {
        #expect(stands((true, "a1"), (false, "a1"), (false, nil), (false, "a2")) == [true, true, true, false])
        #expect(stands((true, nil), (false, nil), (false, "a1"), (false, nil)) == [true, true, false, false])
    }

    @Test func aNewWoundBringsItBack() {
        #expect(stands((true, "a1"), (false, "a2"), (true, nil), (true, "a3")) == [true, false, true, true])
    }
}
