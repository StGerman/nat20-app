import Foundation
import Testing

@testable import Screen
@testable import Seat

/// Swift's own opener fields (system design §6.3) on the table's AGT-159 tape (`place-pictures-ru`): a place opens with its
/// picture and `look`, and a person's first line is where the reader meets them.
@Suite struct OpenerTests {
    private func screen(_ name: String) throws -> PageView {
        let tape = try Goldens.lines("\(name).tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        return try Tape.read(tape).map(Action.init).reduce(PageView()) { $0.reduce($1) }
    }

    @Test func aPlaceOpensWithItsPictureAndLook() throws {
        let openers = try screen("place-pictures-ru").story.filter { $0.beat == .plate }
        let green = try #require(openers.first { $0.picture != nil })
        #expect(green.picture?.art == "places/wend/green.jpg")
        #expect(green.picture?.focusY == 0.4)
        #expect(openers.allSatisfy { $0.look?.isEmpty == false })
    }

    /// The Narrator's last words in a place stay on its page when the next place opens (Stas's phone run of 2026-12-23:
    /// they went behind "Turn the page"), and the new place's opening never shows before its place does.
    @Test func theLastWordsOfAPlaceStayOnItsPage() throws {
        let place = { (id: String) in
            #"{"kind":"situation","place":{"name":"\#(id)","plate":"\#(id)","plan":"\#(id)"}}"#
        }
        let told = { (text: String) in #"{"kind":"narration","speaker":"dm","text":"\#(text)"}"# }
        let events = [
            place("road"), told("The road."), #"{"kind":"said","intent":{"kind":"text","text":"We go round."},"text":"We go round."}"#,
            told("You go round the snare."), place("yard"), told("The yard."),
        ]
        var view = PageView().reduce(
            .message(.hello(.init(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version))))
        var pages: [[String]] = []
        for (seq, line) in events.enumerated() {
            let event = try Wire.TableEvent(json: JSONValue(parsing: Data(line.utf8)))
            view = view.reduce(.message(.event(.init(event: event, seq: seq + 1))))
            pages.append(view.story.map(\.text))
        }
        #expect(pages[4] == ["road", "The road.", "We go round.", "You go round the snare."])
        #expect(pages[5] == ["road", "The road.", "We go round.", "You go round the snare.", "yard", "The yard."])
    }

    @Test func aPersonIsMetOnTheirFirstLineOnly() {
        var view = PageView().reduce(
            .message(.hello(.init(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version))))
        for seq in 1...3 {
            let json = try? JSONValue(
                parsing: Data(#"{"kind":"speech","speaker":"\#(seq == 2 ? "bren" : "osric")","text":"Hi \#(seq)"}"#.utf8))
            if let json, let event = try? Wire.TableEvent(json: json) {
                view = view.reduce(.message(.event(.init(event: event, seq: seq))))
            }
        }
        #expect(view.story.map(\.meets) == [true, false, false])
    }
}

/// The painted plan under Who's where (MAP-39, nat20-table #590): the ground it covers, in the yard's feet.
@Test func theYardCarriesThePlanAndItsGround() throws {
    let tape = try Goldens.lines("place-pictures-ru.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
    var view = PageView()
    var plans: [Yard.Underlay] = []
    for action in try Tape.read(tape).map(Action.init) {
        view = view.reduce(action)
        if case .yard(let yard) = view.lens(), let plan = yard.underlay { plans.append(plan) }
    }
    let plan = try #require(plans.first)
    #expect(plan.light == "plans/wend/green-day-light.jpg")
    #expect(plan.width == 96 && plan.height == 53.5)
}
