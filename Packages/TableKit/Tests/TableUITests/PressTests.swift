import SwiftUI
import Testing

@testable import TableUI

/// How a button answers a finger (design §8.1, decision 54). That every button does is `button_answers` in
/// `.swiftlint.yml`.
@MainActor @Suite struct PressTests {
    @Test func aButtonShrinksUnderTheFinger() {
        #expect(PressLook.size(down: true, shrinks: true, still: false) == 0.97)
        #expect(PressLook.size(down: false, shrinks: true, still: false) == 1)
    }

    @Test func aRowAndReduceMotionStayTheirSize() {
        #expect(PressLook.size(down: true, shrinks: false, still: false) == 1)
        #expect(PressLook.size(down: true, shrinks: true, still: true) == 1)
        #expect(!PressStyle<RoundedRectangle>.pressRow.shrinks)
    }

    /// A quick tap is down for a tenth of a second all the same; a long press lets go at once.
    @Test func theShortestTapIsStillSeen() {
        #expect(abs(PressLook.wait(after: 0.02) - 0.08) < 0.0001)
        #expect(PressLook.wait(after: 0.1) == 0)
        #expect(PressLook.wait(after: 3) == 0)
    }

    /// In a list the press of a short tap comes and goes unseen: the tap itself shows it then, and never twice.
    @Test func aTapWhosePressWasNotSeenShowsItItself() {
        #expect(PressLook.missed(held: false, sinceLifted: nil))
        #expect(PressLook.missed(held: false, sinceLifted: 4))
        #expect(!PressLook.missed(held: true, sinceLifted: 4))
        #expect(!PressLook.missed(held: false, sinceLifted: 0.01))
    }

    /// A list sends such a press down and up within a thousandth of a second, and that is no press seen.
    @Test func aPressInsideOneFrameWasNotDrawn() {
        #expect(!PressLook.drawn(after: 0.0008))
        #expect(PressLook.drawn(after: 0.02))
    }

    /// `fill` darkens to `fill-2`; what stands on ink or on the accent takes another step, or the press would
    /// not show there.
    @Test func theStepShowsOnWhatItStandsOn() {
        let steps = [PressGround.fill, .other, .ink].map(\.step)
        #expect(steps[0] != steps[1] && steps[1] != steps[2] && steps[0] != steps[2])
    }
}
