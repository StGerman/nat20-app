import Foundation
import Testing

@testable import Screen
@testable import Seat

/// Who is thinking and whose line comes next, on the table's own tape (`contract/seat/thinking-tape.jsonl`,
/// design §7.1 and §7.2, decision 38).
@Suite struct WaitingTests {
    private let hello = Wire.HostMessage.HelloBody(
        handle: "bren", hash: Wire.hash, language: .en, names: ["bren": "Bren", "torva": "Torva", "kit": "Kit", "ilsa": "Ilsa"], run: "r",
        title: "t", wire: Wire.version)

    private func greeted() -> PageView { PageView().reduce(.message(.hello(hello))) }

    /// The table after each message of the tape, in order.
    private func screens() throws -> [Screen] {
        let tape = try Goldens.lines("thinking-tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        var view = greeted()
        return try Tape.read(tape).map(Action.init).map { action in
            view = view.reduce(action)
            return Screen(view)
        }
    }

    private func thinking(_ screen: Screen) -> [String] {
        (screen.waiting?.companions ?? []).filter(\.thinking).map(\.name)
    }

    @Test func everyCompanionKeepsTheirPlaceAndOnlyThoseThinkingAreMarked() throws {
        let screens = try screens()
        for screen in screens.prefix(8) { #expect(screen.waiting?.companions.map(\.name) == ["Ilsa", "Kit", "Torva"]) }
        #expect(screens.prefix(5).map(thinking) == [["Kit"], ["Kit", "Torva"], ["Torva"], ["Torva"], []])
        #expect(screens.prefix(8).map { $0.waiting?.narrator } == [false, false, false, false, false, true, true, false])
    }

    @Test func theStoryWaitsOnlyForALineThatWillCome() throws {
        let rows = try screens().prefix(8).map { $0.waiting?.row }
        let torva = WaitingScreen.Row.companion(handle: "torva", name: "Torva")
        // Kit decides whether to speak up: no row. Torva has the floor: hers, until her line lands.
        #expect(rows == [nil, torva, torva, nil, nil, .narrator, nil, nil])
    }

    @Test func aQuestionToThePlayerTakesTheRowsPlace() throws {
        let last = try screens().suffix(2)
        #expect(last.allSatisfy { $0.view.ask != nil && $0.waiting == nil })
        // Answered, the table is waited on again, with those who were thinking all along.
        let answered = try #require(last.last).view.reduce(.answered)
        #expect(thinking(Screen(answered)) == ["Ilsa", "Kit"])
    }

    @Test func theNarratorsWordsReplaceHisRow() {
        let waits = greeted().reduce(.message(.busy(.init(lands: "dm", on: "The Narrator is thinking", who: ["dm"]))))
        #expect(Screen(waits).waiting?.row == .narrator)
        let writes = Screen(waits.reduce(.message(.preview(.init(text: "The door")))))
        #expect(writes.waiting?.row == nil)
        #expect(writes.waiting?.narrator == true)
    }

    /// The line that opens a new place stands under the place's picture, which comes with it (decision 46).
    @Test func theLineThatOpensAPlaceWaitsForItsEnd() throws {
        let place = #"{"type":"event","seq":1,"event":{"kind":"situation","place":{"name":"The yard","plate":"yard","plan":"yard"}}}"#
        let said = #"{"type":"event","seq":2,"event":{"kind":"narration","speaker":"dm","text":"The yard is dark."}}"#
        var view = greeted().reduce(.message(.busy(.init(lands: "dm", on: "The Narrator is thinking", who: ["dm"]))))
        view = view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(place.utf8))))
        view = view.reduce(.message(.preview(.init(text: "The yard is"))))
        #expect(view.coming == nil && Screen(view).waiting?.row == .narrator)
        view = view.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(said.utf8))))
        #expect(view.story.map(\.beat) == [.plate, .narration])
        #expect(view.reduce(.message(.preview(.init(text: "A dog barks.")))).coming?.text == "A dog barks.")
    }

    @Test func aWaitThatEndsWithNoLineLeavesNothing() {
        let waits = greeted().reduce(.message(.busy(.init(lands: "kit", on: "Kit is thinking", who: ["kit"]))))
        let done = Screen(waits.reduce(.message(.busy(.init()))))
        #expect(done.waiting?.row == nil)
        #expect(done.view.story.isEmpty)
    }

    /// An older table, and another phone in the seat, send one line of text: it stands as it did.
    @Test func aLineWithNoNamesHasNoRow() {
        let old = Screen(greeted().reduce(.message(.busy(.init(on: "Torva is thinking")))))
        #expect(old.waiting == nil)
        #expect(old.chrome.dock.placeholder == "Torva is thinking")
        let busy = greeted().reduce(.message(.busy(.init(lands: "kit", on: "Kit is thinking", who: ["kit"]))))
        #expect(Screen(busy.reduce(.replaced("The game is open on another phone."))).waiting == nil)
        // A new connection hears who is thinking from the table again.
        #expect(busy.reduce(.message(.hello(hello))).thinking == nil)
    }
}
