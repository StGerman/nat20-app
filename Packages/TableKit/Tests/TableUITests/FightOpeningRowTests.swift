import Testing

@testable import Screen
@testable import TableUI

/// The words of the stop before a fight (design §7.2, decision 42).
@Suite struct FightOpeningRowTests {
    @Test func aPlaceIsSaidAsTheGoMenuSaysIt() {
        let (en, ru) = (FightWords("en"), FightWords("ru"))
        #expect(en.place(.by("the woodpile")) == "by the woodpile")
        #expect(ru.place(.by("поленница")) == "рядом поленница")
        // A name that already says it is said once.
        #expect(en.place(.by("by the wagon")) == "by the wagon")
        #expect(ru.place(.by("у фургона")) == "у фургона")
        #expect([en.place(.beside), en.place(.open)] == ["beside you", "in the open"])
        #expect([ru.place(.beside), ru.place(.open)] == ["вплотную к тебе", "на открытом месте"])
    }

    @Test func theLineSaysWhoGoesFirst() {
        let (en, ru) = (FightWords("en"), FightWords("ru"))
        #expect(en.first("goblin 2") == "Goblin 2 goes first.")
        #expect(ru.first("гоблин 2") == "Начинает гоблин 2.")
        #expect(ru.first("Торва") == "Начинает Торва.")
        #expect([en.first(nil), ru.first(nil)] == ["You go first.", "Начинаешь ты."])
    }

    /// With no picture a face is its name's initial, so a wolf beside a goblin is not drawn as a second goblin.
    @MainActor @Test func eachFaceStandsUnderItsOwnName() {
        let pack = FightOpening.Foes(
            each: [.init(handle: "goblin_1", name: "Goblin"), .init(handle: "wolf_1", name: "Wolf")], spot: .open)
        let row = FightOpeningRow(fight: FightOpening(foes: [pack]), words: FightWords("en"), art: nil, read: false)
        #expect(row.portraits(pack).map(\.name) == ["Goblin", "Wolf"])
        #expect(row.portraits(pack).map(\.handle) == ["goblin_1", "wolf_1"])
    }
}
