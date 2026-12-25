import Foundation
import SwiftUI
import Testing

@testable import Screen
@testable import TableUI

/// Who is thinking, as the story's row and the dock's row say it (design §7.1 and §7.2, decision 38).
@Suite struct WaitingRowTests {
    private func waiting(narrator: Bool = false, _ thinking: String...) -> WaitingScreen {
        let party = [("ilsa", "Ilsa"), ("kit", "Kit"), ("torva", "Torva")]
        return WaitingScreen(
            narrator: narrator,
            companions: party.map { .init(handle: $0.0, name: $0.1, thinking: thinking.contains($0.0)) })
    }

    @Test func theDocksRowIsHeardAsOneSentence() {
        let (en, ru) = (WaitingWords("en"), WaitingWords("ru"))
        #expect(en.spoken(waiting()) == "Not your turn yet")
        #expect(en.spoken(waiting(narrator: true, "torva")) == "Not your turn yet. Thinking: The Narrator, Torva")
        #expect(ru.spoken(waiting("torva")) == "Пока не твой ход. Думает: Torva")
        #expect(ru.spoken(waiting("kit", "torva")) == "Пока не твой ход. Думают: Kit, Torva")
        #expect(en.spoken(.companion(handle: "kit", name: "Kit")) == "Kit is thinking")
        #expect(ru.spoken(.narrator) == "Рассказчик думает")
    }

    /// With the story's foot in sight the row there names the wait; out of sight the dock does.
    @Test func theDockNamesTheWaitOnlyWhileTheStorysFootIsOutOfSight() {
        let words = WaitingWords("en")
        #expect(words.line(waiting("torva"), on: "Torva is thinking", footInSight: true) == "Not your turn yet")
        #expect(words.line(waiting("torva"), on: "Torva is thinking", footInSight: false) == "Torva is thinking")
        #expect(words.line(waiting(), on: nil, footInSight: false) == "Not your turn yet")
    }

    /// Three dots light in turn, 1.5 s a round, 2.6 s once the wait is 8 s long.
    @Test func theDotsLightInTurnAndSlowOnALongWait() {
        #expect(ThinkingDots.light(0, after: 0) == 0.22)
        #expect(abs(ThinkingDots.light(0, after: 0.525) - 1) < 0.001)
        #expect(abs(ThinkingDots.light(1, after: 0.775) - 1) < 0.001)
        #expect(abs(ThinkingDots.light(2, after: 1.025) - 1) < 0.001)
        let lit = stride(from: 0.0, to: 40, by: 0.005).filter { ThinkingDots.light(0, after: $0) > 0.999 }
        let peaks = zip(lit, lit.dropFirst()).filter { $1 - $0 > 0.5 }.map(\.1)
        #expect(abs(peaks[1] - peaks[0] - 1.5) < 0.05)
        #expect(abs((peaks.last ?? 0) - peaks[peaks.count - 2] - 2.6) < 0.05)
    }

    /// The dock's room under the last line is part of the way down, never a reason to be away from the foot.
    @Test func theStoryIsAtItsFootWithTheDocksRoomUnderIt() {
        func scrolled(to y: CGFloat) -> ScrollGeometry {
            ScrollGeometry(
                contentOffset: CGPoint(x: 0, y: y), contentSize: CGSize(width: 390, height: 2_000),
                contentInsets: EdgeInsets(top: 60, leading: 0, bottom: 200, trailing: 0),
                containerSize: CGSize(width: 390, height: 800))
        }
        #expect(storyAtFoot(scrolled(to: 1_400)))
        #expect(storyAtFoot(scrolled(to: 1_370)))
        #expect(!storyAtFoot(scrolled(to: 1_300)))
        #expect(!storyAtFoot(scrolled(to: -60)))
    }

    @MainActor @Test func aTapOnTheWaitReturnsToTheFootOfTheStory() {
        let state = TableViewState()
        state.page = .map
        state.atFoot = false
        state.toFoot()
        #expect(state.page == .story && state.atFoot && state.footAsked == 1)
        // People stands in the story's place, so the story comes back opened at its foot.
        state.atFoot = false
        state.page = .people
        #expect(state.atFoot)
    }
}
