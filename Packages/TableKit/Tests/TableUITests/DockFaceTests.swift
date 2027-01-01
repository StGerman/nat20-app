import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// What the dock shows while the player reads (design §7.1, decision 41): his turn never covers what
/// he has not read.
@MainActor @Suite struct DockFaceTests {
    private let state = TableViewState()

    /// The top bar ends at 100, and the dock's foot is at 760. Rows land whole but where a test says otherwise.
    init() { (state.topBarBottom, state.dockBottom, state.wholeRows) = (100, 760, true) }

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
        state.tell(StoryItem.all(screen, heldFrom: state.heldFrom))
        state.reading.answered(0, after: 0)
        let rows = Reading.Rows(told: 1) { $0 == 0 ? .init(top: 16, foot: 16 + tall) : nil }
        _ = state.reading.laid(.init(top: 0, foot: page, end: max(page, tall + 32)), rows)
        state.told(upTo: screen.view.story.last?.id)
    }

    @Test func aQuestionOpensByItselfOverWhatItDoesNotCover() throws {
        let screen = try screen(Self.ask)
        state.tell(StoryItem.all(screen, heldFrom: nil))
        #expect(state.face(screen) == .measuring(Self.question), "nothing is measured yet")
        lay(screen, tall: 200)
        #expect(state.face(screen) == .measuring(Self.question))
        state.whole = (Self.question, 400)
        // 760 - 400 leaves 360 to the foot of the page, less the bar and the gaps: 228.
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
        state.tell(StoryItem.all(ended, heldFrom: nil))
        #expect(state.face(ended) == .readOn)
        state.toFoot()
        #expect(state.face(ended) == .leave)
        for (story, face) in [("waits", DockFace.leave), ("lost", .newStory)] {
            let stopped = try screen(#"{"type":"event","seq":2,"event":{"kind":"end","text":"The end.","story":"\#(story)"}}"#)
            #expect(state.face(stopped) == face)
        }
        state.heldFrom = 1
        state.tell(StoryItem.all(asked, heldFrom: 1))
        #expect(state.face(asked) == .turnPage)
    }

    /// Another adventure follows at this table: the way on, on every page, and never the way out (CON-156).
    @Test func theLastPageTurnsWhenAnotherAdventureFollows() throws {
        let end = { (more: String) in #"{"type":"event","seq":2,"event":{"kind":"end","text":"The end."\#(more)}}"# }
        let (followed, over) = (try screen(end(#","then":"The Silent Mill""#)), try screen(end("")))
        #expect(state.face(followed) == .waiting(WaitingScreen(narrator: false, companions: [])), "after the last word")
        for (screen, face, elsewhere) in [(followed, DockFace.turnPage, DockFace.turnPage), (over, .leave, .folded)] {
            state.page = .story
            state.tell(StoryItem.all(screen, heldFrom: nil))
            #expect(state.face(screen) == face)
            state.page = .map
            #expect(state.face(screen) == elsewhere)
        }
    }

    /// Decision 46: the moves, the way into a new place and the way out all wait for the last word.
    @Test func nothingOpensBeforeTheLastWord() throws {
        let (now, party) = (Date(timeIntervalSinceReferenceDate: 0), WaitingScreen(narrator: false, companions: []))
        let asked = try screen(Self.ask)
        #expect(state.face(asked) == .waiting(party), "the pen has not heard of it yet")
        state.wholeRows = false
        state.tell(StoryItem.all(asked, heldFrom: nil), at: now)
        #expect(state.face(asked) == .waiting(party))
        state.write(at: now)
        #expect(state.face(asked) == .waiting(party))
        state.turnToNext(at: now + 9)
        #expect(state.face(asked) == .measuring(Self.question))
        // On the map all of it has landed.
        state.page = .map
        let ended = try screen(#"{"type":"event","seq":2,"event":{"kind":"narration","speaker":"dm","text":"A wolf howls."}}"#)
        state.tell(StoryItem.all(ended, heldFrom: nil), at: now + 9)
        #expect(!state.writes(ended))
    }

    /// A card the player has said a word to, and is not asked any more.
    private func answered() throws -> Screen {
        var view = try screen().view
        let card = #"{"text":"Wolves.","choices":[{"id":"stand","text":"Stand."},{"id":"fire","text":"Build up the fire."}]}"#
        view.card = CardView(
            card: try JSONDecoder().decode(JSONValue.self, from: Data(card.utf8)),
            votes: [.init(who: "bren", name: "Bren", choice: "fire")])
        return Screen(view)
    }

    /// The dock's height moves the page's foot, and the page's foot decides the dock: whatever is told or
    /// being written, they settle. A card over a long paragraph went back and forth for good.
    @Test(arguments: ["told", "being written", "told, and the next is thinking"]) func theDockAndThePageSettle(_ last: String) throws {
        let (screen, question) = (try answered(), "card 0")
        for tall in stride(from: CGFloat(20), through: 900, by: 1) {
            state.reading = Reading()
            state.reading.answered(0, after: 0)
            state.opened(for: nil)
            state.told(upTo: screen.view.story.last?.id)
            state.tell(StoryItem.all(screen, heldFrom: nil))
            state.whole = (question, 400)
            // Forty points told, and `tall` more told or being written.
            var spans = [Reading.Span(top: 16, foot: 56), .init(top: 72, foot: 72 + tall)]
            if last.hasSuffix("thinking") { spans.append(.init(top: 88 + tall, foot: 148 + tall)) }
            let (writing, end) = (last == "being written", 16 + (spans.last?.foot ?? 0))
            let told = writing ? 1 : 2
            let rows = Reading.Rows(told: told, writing: writing, more: spans.count > told) { [spans] in
                spans.indices.contains($0) ? spans[$0] : nil
            }
            var (top, goal, faces) = (CGFloat(0), CGFloat?.none, [DockFace]())
            for _ in 0..<40 {
                let face = state.face(screen)
                if face == .readOn { state.opened(for: nil) }
                faces.append(face)
                let height = 760 - (face == .whole(question) ? 400 : 130) - 100 - CGFloat(16)
                let page = Reading.Page(top: top, foot: top + height, end: max(end, top + height))
                if let step = state.reading.laid(page, rows) {
                    goal = if case .row(let row) = step { row == 0 ? 0 : spans[row].top } else { end }
                }
                // Half of the way each time: the page is under way for a while.
                if let goal { top += (max(0, min(goal, end - height)) - top) / 2 }
            }
            #expect(Set(faces.suffix(8).map { "\($0)" }).count == 1, "\(tall): \(faces.suffix(8))")
        }
    }

    /// The others' votes and the decision stay within reach: whole over nothing unread, one line else.
    @Test func anAnsweredCardGivesWayToWhatIsToldAndOpensOnATap() throws {
        let (screen, question) = (try answered(), "card 0")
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
