import Testing

@testable import Screen

/// The table's words as words.json carries them: plural forms by the language's own rule, a value
/// from a closed set, the words for a missing value. Every entry is checked against the table's
/// function by nat20-table `game/test/words-json.test.ts`; this checks the app reads each kind.
@Suite struct WordsTests {
    @Test func russianFeetTakeEachPluralForm() {
        let words = Words("ru")
        #expect(words.fill("ui.page.feet", "1") == "1 фут пути")
        #expect(words.fill("ui.page.feet", "2") == "2 фута пути")
        #expect(words.fill("ui.page.feet", "12") == "12 футов пути")
        #expect(words.fill("ui.page.feet", "22") == "22 фута пути")
        #expect(words.fill("ui.page.feet", "2.5") == "2.5 фута пути")
        #expect(words.fill("ui.page.feet", "7.5") == "7.5 футов пути")
        #expect(Words("en").fill("ui.page.feet", "2") == "2 ft to move")
    }

    @Test func aClosedSetAndAMissingValueHaveTheirWords() {
        let words = Words("ru")
        #expect(words.fill("ui.panel.condition", "prone") == "на земле")
        #expect(words.fill("ui.page.waiting", nil) == "Стол играет")
        #expect(words.fill("ui.page.waiting", "Торва") == "Торва")
        #expect(Words("fr").fill("ui.page.waiting", nil) == "The table plays")
    }
}
