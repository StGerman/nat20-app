import Foundation
import Seat
import Testing

@testable import TableUI

/// What the player is about to say (docs/dock-field-state-design.md §4.1): each cell of its table.
@MainActor @Suite struct DraftTests {
    private func own(_ text: String) -> Draft {
        var draft = Draft()
        draft.text = text
        return draft
    }

    private func suggested(_ text: String = "Ask Bertil", line: Int = 2) -> Draft {
        var draft = Draft()
        draft.take(text, line: line)
        return draft
    }

    private func said(_ text: String, _ suggestion: Wire.SuggestionUsed? = nil) -> Wire.PlayerIntent {
        .text(.init(suggestion: suggestion, text: text))
    }

    @Test func typingMakesTheWordsThePlayersOwn() {
        #expect(own("I knock").words == .own("I knock", from: nil))
        var draft = suggested()
        draft.text = "Ask Bertil"
        #expect(draft.words == .suggested(line: 2, text: "Ask Bertil"), "the field wrote back what it was given")
        draft.text = "Ask Bertil again"
        draft.text = "Ask Bertil twice"
        #expect(draft.words == .own("Ask Bertil twice", from: 2))
    }

    @Test func anEmptiedFieldForgetsWhereItsWordsCameFrom() {
        var draft = suggested()
        draft.text = "Ask"
        draft.text = ""
        #expect(draft.words == .none)
        draft.text = "Ask"
        #expect(draft.words == .own("Ask", from: nil))
    }

    @Test func aTappedLineNeverTakesThePlayersWords() {
        var draft = own("I knock")
        draft.take("Ask Bertil", line: 1)
        #expect(draft.words == .own("I knock", from: nil))
        draft = suggested()
        draft.take("Go to the mill", line: 3)
        #expect(draft.words == .suggested(line: 3, text: "Go to the mill"))
        draft = own(" \n")
        draft.take("Ask Bertil", line: 1)
        #expect(draft.words == .suggested(line: 1, text: "Ask Bertil"), "blank text is no words")
    }

    @Test func theArrowSendsAndEmptiesTheField() {
        var draft = own("  I knock.\n")
        #expect(draft.send() == said("I knock."))
        #expect(draft.words == .none)
        draft = suggested()
        #expect(draft.send() == said("Ask Bertil", .init(edited: false, n: 2)))
        draft = suggested()
        draft.text = "Ask Bertil twice"
        #expect(draft.send() == said("Ask Bertil twice", .init(edited: true, n: 2)))
    }

    @Test func blankTextSendsNothing() {
        var draft = own(" \n ")
        #expect(!draft.hasWords)
        #expect(draft.send() == nil)
        #expect(draft.sent == nil)
        #expect(draft.text == " \n ", "what stands in the field stays")
    }

    @Test func wordsNotTakenComeBackAsTheyWere() {
        for draft in [own(" I knock"), suggested()] {
            var sent = draft
            _ = sent.send()
            sent.comeBack()
            #expect(sent == draft)
        }
    }

    @Test func wordsNotTakenNeverCoverNewerOnes() {
        var draft = own("I knock")
        _ = draft.send()
        draft.text = "I wait"
        draft.comeBack()
        #expect(draft == own("I wait"))
        draft.text = ""
        draft.comeBack()
        #expect(draft == Draft(), "they come back once")
    }

    @Test func theNextQuestionForgetsTheLineAndWhatWasSent() {
        var draft = suggested()
        draft.nextQuestion()
        #expect(draft.words == .own("Ask Bertil", from: nil))
        draft = suggested()
        draft.text = "Ask Bertil twice"
        draft.nextQuestion()
        #expect(draft.words == .own("Ask Bertil twice", from: nil))
        draft = own("I knock")
        _ = draft.send()
        draft.nextQuestion()
        draft.comeBack()
        #expect(draft == Draft())
    }

    /// The run's record (§6): every tap in order, and the lines seen at this question and at no other.
    @Test func theSuggestedLinesAreCountedForTheirQuestion() {
        var draft = suggested(line: 2)
        draft.take("Go to the mill", line: 1)
        #expect(draft.met(at: "a1") == .init(seen: false, tapped: [2, 1]))
        draft.see(at: "a1")
        #expect(draft.met(at: "a1") == .init(seen: true, tapped: [2, 1]))
        draft.text = "Go to the mill at dusk"
        draft.take("Ask Bertil", line: 3)
        #expect(draft.met(at: "a1").tapped == [2, 1], "nothing to tap over the player's own words")
        draft.nextQuestion()
        #expect(draft.met(at: "a2") == .init(seen: false, tapped: []))
    }

    // What the table sends, and what becomes of the words.

    private func heard(_ frame: String, by state: TableViewState) throws {
        state.heard(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8)))
    }

    private func sentAtTheFirstQuestion() -> TableViewState {
        let state = TableViewState()
        state.asked("a1")
        state.draft.text = "I knock"
        _ = state.draft.send()
        return state
    }

    @Test func aRefusalGivesTheWordsBack() throws {
        let state = sentAtTheFirstQuestion()
        try heard(#"{"type":"refused","why":"That is closed."}"#, by: state)
        #expect(state.draft == own("I knock"))
    }

    /// The socket dropped with the answer on its way: after `resume` the table asks the same again.
    @Test func theSameQuestionAgainGivesTheWordsBack() throws {
        let state = sentAtTheFirstQuestion()
        try heard(#"{"type":"ask","id":"a1","prompt":{"kind":"explore"}}"#, by: state)
        #expect(state.draft == own("I knock"))
    }

    @Test func theNextQuestionOpensOnAnEmptyField() throws {
        let state = sentAtTheFirstQuestion()
        try heard(#"{"type":"ask","id":"a2","prompt":{"kind":"explore"}}"#, by: state)
        state.asked("a2")
        #expect(state.draft == Draft())
    }
}
