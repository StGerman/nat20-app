import Testing

@testable import Screen
@testable import TableUI

/// When the hero's health moves in the dock, and how (design §8.1, decision 56).
@Suite struct HealthShownTests {
    private func hero(_ hp: Double, of max: Double = 20) -> Chrome.Hero {
        let text = "\(Int(hp)) of \(Int(max))"
        return Chrome.Hero(name: "Bren", initial: "B", hp: hp, hpMax: max, low: hp * 2 <= max, health: "Health", hpText: text)
    }

    private func shown(_ moments: HealthShown.Moment...) -> HealthShown {
        moments.reduce(into: HealthShown()) { $0.see($1) }
    }

    @Test func theFirstHealthIsSimplyThere() {
        let shown = shown(.init(hero: hero(12), writes: true))
        #expect(shown.hero?.hp == 12)
        #expect(shown.change == .none)
    }

    /// The table's frame lands with the first word of the blow, and the bar moves after its last.
    @Test func aBlowIsShownAfterItsLastWord() {
        var shown = shown(.init(hero: hero(20), writes: false), .init(hero: hero(17), writes: true))
        #expect(shown.hero?.hp == 20)
        #expect(shown.change == .none)
        shown.see(.init(hero: hero(17), writes: false))
        #expect(shown.hero?.hp == 17)
        #expect(shown.change == .blow(from: 1))
    }

    @Test func twoBlowsCloseTogetherDrainAsOne() {
        var shown = shown(.init(hero: hero(20), writes: false), .init(hero: hero(17), writes: false), .init(hero: hero(10), writes: false))
        #expect(shown.change == .blow(from: 1))
        #expect(shown.changes == 2)
        shown.drained(1)
        #expect(shown.change == .blow(from: 1), "the first blow's end is not the second's")
        shown.drained(2)
        #expect(shown.change == .none)
        shown.see(.init(hero: hero(3), writes: false))
        #expect(shown.change == .blow(from: 0.5), "drained: the next one starts from where the bar stands")
    }

    @Test func aHealingFillsTheBar() {
        let shown = shown(.init(hero: hero(7), writes: false), .init(hero: hero(15), writes: false))
        #expect(shown.hero?.hp == 15)
        #expect(shown.change == .healing)
    }

    /// Away while two blows fell: back at the table, the health is as it is and nothing drains.
    @Test func whatWasToldBeforeThePhoneCaughtUpIsSimplyThere() {
        let shown = shown(.init(hero: hero(20), writes: false), .init(hero: hero(8), writes: true, toldBefore: 9))
        #expect(shown.hero?.hp == 8)
        #expect(shown.change == .none)
    }

    @Test func aNewMaximumIsNoHealing() {
        let shown = shown(.init(hero: hero(20), writes: false), .init(hero: hero(28, of: 28), writes: false))
        #expect(shown.hero?.hp == 28)
        #expect(shown.change == .none)
    }

    /// The design's times are those of "medium", and the app is set to "fast" (decision 62).
    @Test(arguments: [(.slow, 1.6), (.medium, 0.8), (.fast, 0.4), (.atOnce, nil)] as [(AnimationSpeed, Double?)])
    func theSpeedSetsHowLongAMotionTakes(_ speed: AnimationSpeed, _ time: Double?) {
        #expect(speed.time(0.8) == time)
        #expect(AnimationSpeed.usual == .fast)
    }
}
