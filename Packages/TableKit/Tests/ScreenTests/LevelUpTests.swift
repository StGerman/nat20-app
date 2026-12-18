import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The level-up page (CON-88): the table's level-up list as the page shows it, its first line off.
@Suite struct LevelUpTests {
    private func screen(_ choices: [String], prompt: String = "level_up") throws -> Screen {
        let hello =
            #"{"handle":"ann","hash":"\#(Wire.hash)","language":"en","names":{"ann":"Ann"},"#
            + #""run":"r","title":"","type":"hello","wire":\#(Wire.version)}"#
        let list = #"{"kind":"options","title":"Level 2: Spell Selection","lines":[],"choices":["#
        let lines = [
            #"{"message":\#(hello)}"#,
            #"{"event":\#(list)\#(choices.joined(separator: ","))],"preset":1},"seat":"ann","seq":1}"#,
            #"{"message":{"id":"a1","prompt":{"kind":"\#(prompt)"},"type":"ask"},"seat":"ann"}"#,
        ]
        var view = PageView()
        for action in try Tape.read(Data(lines.joined(separator: "\n").utf8)).map(Action.init) { view = view.reduce(action) }
        return Screen(view)
    }

    private let suggestion = #"{"number":1,"label":"Take the recommended: Ice Knife (Enter)","about":{"id":"recommended"}}"#
    private let iceKnife =
        #"{"number":2,"label":"Ice Knife: A shard of ice.","name":"Ice Knife","#
        + #""about":{"id":"ice_knife","summary":"A shard of ice.","recommended":true}}"#
    private let longstrider =
        #"{"number":3,"label":"Longstrider: Walk farther.","name":"Longstrider","#
        + #""about":{"id":"longstrider","summary":"Walk farther."}}"#

    @Test func theSuggestedPickIsMarkedAndTheWholeSuggestionLineIsOff() throws {
        let page = try #require(try screen([suggestion, iceKnife, longstrider]).levelUp)
        #expect(page.hero == "Ann")
        // The table's title (level, what is chosen, picks left) leads the page.
        #expect(page.lead == "Level 2: Spell Selection")
        #expect(page.options.map(\.number) == [2, 3])
        #expect(page.options.map(\.name) == ["Ice Knife", "Longstrider"])
        #expect(page.options.map(\.line) == ["A shard of ice.", "Walk farther."])
        #expect(page.options.map(\.suggested) == [true, false])
    }

    @Test func aListWithoutNamesShowsItsLabels() throws {
        let athletics = #"{"number":2,"label":"Athletics","about":{"id":"athletics"}}"#
        let page = try #require(try screen([suggestion, athletics]).levelUp)
        #expect(page.options.map(\.name) == ["Athletics"])
        #expect(page.options.allSatisfy { !$0.suggested && $0.line == nil })
    }

    @Test func anotherAskHasNoLevelUpPage() throws {
        #expect(try screen([suggestion, iceKnife], prompt: "pick").levelUp == nil)
    }
}
