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

    @Test func aPersonIsMetOnTheirFirstLineOnly() {
        var view = PageView().reduce(
            .message(.hello(.init(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version))))
        for seq in 1...3 {
            let json = try? JSONValue(
                parsing: Data(#"{"kind":"speech","speaker":"\#(seq == 2 ? "bren" : "osric")","text":"Hi \#(seq)"}"#.utf8))
            if let json, let event = try? TableEvent(json: json) {
                view = view.reduce(.message(.event(.init(event: event.event, seq: seq))))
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
