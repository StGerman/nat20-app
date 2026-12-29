import Foundation
import Testing

@testable import Screen
@testable import TableUI

/// What the hand feels, and that two at once are one (design §8.1, decision 59).
@MainActor @Suite struct VibrationTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func felt(_ moments: (Vibration, Double)...) -> [Vibration] {
        var (felt, played) = (Felt(), [Vibration]())
        for (what, after) in moments {
            let before = felt
            felt.feel(what, at: start + after)
            if felt != before, let what = felt.what { played.append(what) }
        }
        return played
    }

    @Test func aWoundAndTheQuestionAfterItAreOne() {
        #expect(felt((.wound, 0), (.question, 0.1)) == [.wound])
        #expect(felt((.wound, 0), (.question, 0.6)) == [.wound, .question])
    }

    @Test func aHeavierOneIsNotLost() {
        #expect(felt((.question, 0), (.wound, 0.01)) == [.question, .wound])
    }

    @Test func twoOfAKindApartAreTwo() {
        #expect(felt((.question, 0), (.question, 2)) == [.question, .question])
    }

    /// The question and the wound of one frame: the app hears the state once, after both.
    @Test func theStateHoldsTheHeavierOfOneFrame() {
        let state = TableViewState()
        #expect(state.felt.what == nil)
        state.asked("a1")
        state.feel(.wound)
        #expect(state.felt.what == .wound)
    }

    @Test func theSameQuestionAndTheSameDieAreFeltOnce() {
        let state = TableViewState()
        state.asked("a1")
        let once = state.felt
        state.asked("a1")
        #expect(state.felt == once)
        state.dieStopped(on: "r7")
        let stopped = state.felt
        #expect(stopped.what == .die)
        state.dieStopped(on: "r7")
        #expect(state.felt == stopped)
    }

    /// On in a fresh install; and who had turned "Vibrate when it is your turn" off feels none of the five.
    @Test func oneSwitchSilencesAllFive() throws {
        let name = "vibration-tests-\(UUID().uuidString)"
        let saved = try #require(UserDefaults(suiteName: name))
        defer { saved.removePersistentDomain(forName: name) }
        let all: [Vibration] = [.question, .die, .wound, .signed, .code]
        var played: [Vibration] = []
        let hand = Hand(saved: saved) { played.append($0) }
        all.forEach(hand.feel)
        #expect(hand.on && played == all)
        saved.set(false, forKey: "vibrate")
        all.forEach(hand.feel)
        #expect(!hand.on && played == all)
        saved.set(true, forKey: "vibrate")
        hand.feel(.wound)
        #expect(played == all + [.wound])
    }

    @Test func onlyABlowIsFelt() {
        func hero(_ hp: Double) -> Chrome.Hero {
            .init(name: "Bren", initial: "B", hp: hp, hpMax: 20, low: hp <= 10, health: "Health", hpText: "\(hp)")
        }
        var shown = HealthShown()
        let blows = [
            (12.0, false), (9, true), (9, false), (9, false), (15, false),
        ].map { shown.see(.init(hero: hero($0.0), writes: $0.1)) }
        #expect(blows == [false, false, true, false, false])
    }
}
