import Screen
import SwiftUI
import Testing

@testable import TableUI

/// What VoiceOver hears of a sound in the yard, and the arrow that points at it (design §7.3, decision 68).
@MainActor @Suite struct YardSignsTests {
    private func token(_ name: String, _ cls: String, heed: Heed? = nil, way: WayTo? = nil) -> YardToken {
        YardToken(
            handle: name, name: name, kind: nil, x: 10, y: name == "Bren" ? 10 : 0, cls: cls, title: name,
            label: .init(x: 0, y: 0, anchor: "middle", text: nil), heed: heed, way: way)
    }

    @Test func aTokenSaysWhatItLooksToward() {
        let hero = token("Bren", "me")
        let heed = Heed(mark: "a hare's squeal", dx: 1, dy: 0)
        let way = WayTo(mark: "a hare's squeal", x: 0, y: 0)
        let says = { (token: YardToken) in TableWords("en").onTheYard(token, from: hero, reach: 0) }
        #expect(says(token("Wolf", "hostile")) == "10 ft north")
        #expect(says(token("Wolf", "hostile", heed: heed)) == "looking toward: a hare's squeal, 10 ft north")
        #expect(says(token("Wolf", "hostile", heed: heed, way: way)) == "looking toward: a hare's squeal, close to it, 10 ft north")
        #expect(says(token("Wolf", "hostile", way: way)) == "standing by: a hare's squeal, 10 ft north")
        #expect(says(hero).isEmpty)
        let ru = Heed(mark: "заячий визг", dx: 1, dy: 0)
        let told = TableWords("ru").onTheYard(token("Волк", "hostile", heed: ru), from: hero, reach: 0)
        #expect(told == "смотрит туда, где заячий визг, 10 фт, север")
    }

    @Test func aMarkSaysWhetherItIsHeardOrSeen() {
        let mark = { (heard: Bool) in
            YardMark(
                handle: "a", name: "a glove", heard: heard, x: 0, y: 0, label: .init(x: 0, y: 0, anchor: "middle", text: nil))
        }
        #expect(TableWords("en").sign(mark(false)) == "Seen here: a glove")
        #expect(TableWords("en").sign(mark(true)) == "Heard here: a glove")
        #expect(TableWords("ru").sign(mark(true)) == "Здесь слышно: a glove")
    }

    /// The arrow stands past the rim on the side of the mark, and nowhere else.
    @Test func theArrowPointsAtTheMark() {
        let box = HeedArrow.path(Heed(mark: "", dx: 0, dy: 1), rim: 20).boundingRect
        #expect(abs(box.midX - 40) < 0.01)
        #expect(box.minY > 40 + 18 && box.maxY < 40 + 34)
    }

    /// The way ends at the face's rim, so it never runs under a letter.
    @Test func theWayEndsAtTheRim() {
        let way = YardDrawing.dashes(from: .zero, to: CGPoint(x: 100, y: 0), rim: 20).boundingRect
        #expect(abs(way.maxX - 80) < 0.01)
        #expect(YardDrawing.dashes(from: .zero, to: CGPoint(x: 15, y: 0), rim: 20).isEmpty)
    }
}
