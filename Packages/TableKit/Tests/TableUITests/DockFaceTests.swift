import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// What the dock shows while the player reads (design §7.1, decision 41): his turn never covers what
/// he has not read.
@MainActor @Suite struct DockFaceTests {
    private let state = TableViewState()

    /// The top bar ends at 100, and the dock's foot is at 760.
    init() { (state.topBarBottom, state.dockBottom) = (100, 760) }

    private func screen(_ messages: String...) throws -> Screen {
        let hello = Wire.HostMessage.HelloBody(
            handle: "bren", hash: Wire.hash, language: .en, names: ["bren": "Bren"], run: "r", seq: 0, title: "t", wire: Wire.version)
        let told = #"{"type":"event","seq":1,"event":{"kind":"narration","speaker":"dm","text":"The yard is quiet."}}"#
        return Screen(
            try ([told] + messages).reduce(PageView().reduce(.message(.hello(hello)))) { view, frame in
                view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8))))
            })
    }

    private static let ask = #"{"type":"ask","id":"a1","prompt":{"kind":"explore"}}"#
    private static let question = "a1 0"

    /// One row of the story, `tall`, laid out on a page that ends at the dock's one line.
    private func lay(_ screen: Screen, tall: CGFloat, page: CGFloat = 540) {
        state.reading.answered(0, after: 0)
        let rows = Reading.Rows(told: 1) { $0 == 0 ? .init(top: 16, foot: 16 + tall) : nil }
        _ = state.reading.laid(.init(top: 0, foot: page, end: max(page, tall + 32)), rows)
        state.told(upTo: screen.view.story.last?.id)
    }

    @Test func aQuestionOpensByItselfOverWhatItDoesNotCover() throws {
        let screen = try screen(Self.ask)
        #expect(state.face(screen) == .measuring(Self.question), "nothing is measured yet")
        lay(screen, tall: 200)
        #expect(state.face(screen) == .measuring(Self.question))
        state.whole = (Self.question, 400)
        // 760 - 400 leaves 360 to the foot of the page, less the bar and the gaps: 244.
        #expect(state.face(screen) == .whole(Self.question))
        state.whole = (Self.question, 450)
        #expect(state.face(screen) == .yourTurn(Self.question))
    }

    @Test func itStaysOpenForItsQuestion() throws {
        let screen = try screen(Self.ask)
        lay(screen, tall: 300)
        state.whole = (Self.question, 400)
        #expect(state.face(screen) == .yourTurn(Self.question))
        state.open(for: Self.question)
        #expect(state.face(screen) == .whole(Self.question))
        // More is told under it: his moves do not fold away from his hand.
        lay(screen, tall: 900)
        #expect(state.face(screen) == .whole(Self.question))
        // On another page the question is one line.
        state.page = .map
        #expect(state.face(screen) != .whole(Self.question))
    }

    @Test func unreadTextComesBeforeEverythingElse() throws {
        let asked = try screen(Self.ask)
        lay(asked, tall: 700)
        #expect(state.face(asked) == .readOn)
        state.heldFrom = 1
        #expect(state.face(asked) == .readOn)
        state.page = .place
        #expect(state.face(asked) == .readOn)
        let ended = try screen(#"{"type":"event","seq":2,"event":{"kind":"end","text":"The end."}}"#)
        (state.heldFrom, state.page) = (nil, .story)
        #expect(state.face(ended) == .readOn)
        state.toFoot()
        #expect(state.face(ended) == .leave)
        state.heldFrom = 1
        #expect(state.face(asked) == .turnPage)
    }

    /// The others' votes and the decision stay within reach: whole over nothing unread, one line else.
    @Test func anAnsweredCardGivesWayToWhatIsToldAndOpensOnATap() throws {
        var view = try screen().view
        let card = #"{"text":"Wolves.","choices":[{"id":"stand","text":"Stand."},{"id":"fire","text":"Build up the fire."}]}"#
        view.card = CardView(
            card: try JSONDecoder().decode(JSONValue.self, from: Data(card.utf8)),
            votes: [.init(who: "bren", name: "Bren", choice: "fire")])
        let (screen, question) = (Screen(view), "card 0")
        lay(screen, tall: 300)
        #expect(state.face(screen) == .whole(question), "it stands as it was until it is measured")
        state.whole = (question, 300)
        #expect(state.face(screen) == .whole(question))
        state.whole = (question, 400)
        #expect(state.face(screen) == .card(question))
        #expect(screen.chrome.dock.card?.line == "Build up the fire.")
        state.open(for: question)
        #expect(state.face(screen) == .whole(question))
        // What is told next comes first, and the card does not come back over it.
        let second = Reading.Rows(told: 2) { [.init(top: 16, foot: 316), .init(top: 332, foot: 632)][$0] }
        _ = state.reading.laid(.init(top: 0, foot: 300, end: 648), second)
        #expect(state.face(screen) == .readOn)
        state.opened(for: nil)
        _ = state.reading.laid(.init(top: 332, foot: 872, end: 872), second)
        #expect(state.face(screen) == .card(question))
    }

    @Test func aTapTurnsThePageOnTheStoryAndLeadsToItFromElsewhere() {
        state.page = .map
        state.readOn()
        #expect(state.page == .story && state.turnAsked == 0, "it shows the page he left")
        state.readOn()
        #expect(state.turnAsked == 1)
    }

    /// Whoever types has read.
    @Test func theKeyboardLeadsToTheFoot() throws {
        lay(try screen(Self.ask), tall: 700)
        #expect(state.stand.waits)
        state.keyboardUp = true
        #expect(state.footAsked == 1 && state.reading.from == 1)
    }

    @Test func theWordsAreInTheTablesLanguage() {
        let (en, ru) = (TableWords("en"), TableWords("ru"))
        #expect((en.readOn, en.yourTurn) == ("Read on", "Your turn"))
        #expect((ru.readOn, ru.yourTurn) == ("Читать дальше", "Твой ход"))
    }
}
