import Foundation
import Testing

@testable import Screen
@testable import Seat

/// "Who's where" as a model, with no picture (docs/who-is-where-design.md §4): the rules held over every
/// moment of the four recorded fights, on two iPhones and in the Mac's window, from the side and from above.
@Suite struct DioramaTests {
    static let fights = ["yard", "green", "narrated-fight-ru", "night-wolves-ru"]
    private static let pages = [CGSize(width: 430, height: 932), CGSize(width: 375, height: 667), CGSize(width: 1100, height: 760)]

    /// Each moment of a recording that moved somebody, with the yard it was made from.
    private static func moments(_ name: String) throws -> [(yard: Yard, diorama: Diorama)] {
        var view = PageView()
        let tape = try Data(contentsOf: Goldens.folder.appendingPathComponent("\(name).tape.jsonl"))
        return try Tape.read(tape).map(Action.init).reduce(into: []) { all, action in
            view = view.reduce(action)
            if case .yard(let yard) = view.lens(), let next = view.diorama(), all.last?.diorama != next { all.append((yard, next)) }
        }
    }

    private func openings(_ diorama: Diorama) -> [Eye] {
        Self.pages.flatMap { page in [1.0, 0].map { diorama.opening(page, top: 110, dock: 190, side: $0) } }
    }

    /// The same places looked at closer, farther and from the next spot over.
    private func wanderings(_ diorama: Diorama) -> [Eye] {
        openings(diorama).flatMap { eye in
            [(0.0, 0.0, 1.0), (0, 0, 2), (0, 0, 0.5), (20, 10, 1), (-30, -5, 1.3)].map { east, north, zoom in
                var eye = eye
                eye.target = GroundSpot(east: eye.target.east + east, north: eye.target.north + north)
                eye.zoom = min(eye.zoom * zoom, Eye.closest)
                eye.keep(inside: diorama.frame)
                return eye
            }
        }
    }

    private let lettering = Diorama.Lettering(size: 13, words: { $0.side == .you ? "you" : $0.name }, width: { Double($0.count) * 7.5 })

    @Test(arguments: fights) func everyoneStandsWhereTheEngineHasThem(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for token in diorama.tokens { #expect(token.stands.apart(token.lies) < 1.001) }
            for one in diorama.tokens {
                for other in diorama.tokens where other.handle != one.handle { #expect(keptSides(one, other)) }
            }
        }
    }

    private func keptSides(_ one: Diorama.Token, _ other: Diorama.Token) -> Bool {
        let was = (other.stands.east - one.stands.east, other.stands.north - one.stands.north)
        let now = (other.lies.east - one.lies.east, other.lies.north - one.lies.north)
        return was.0 * now.0 + was.1 * now.1 >= 0
    }

    @Test(arguments: fights) func nobodyNearIsCoveredByMoreThanALittle(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for token in diorama.tokens where token.standing && token.feet <= 25 { #expect(shown(token, in: diorama) >= 0.4) }
        }
    }

    /// How much of a token's face nobody who lies over it covers, as a share.
    private func shown(_ token: Diorama.Token, in diorama: Diorama) -> Double {
        let over = diorama.tokens.drop { $0.handle != token.handle }.dropFirst()
        let steps = stride(from: -1.8, through: 1.8, by: 0.2)
        let face = steps.flatMap { east in steps.map { GroundSpot(east: token.lies.east + east, north: token.lies.north + $0) } }
            .filter { $0.apart(token.lies) <= Diorama.reach }
        return Double(face.filter { spot in !over.contains { $0.lies.apart(spot) < Diorama.reach } }.count) / Double(face.count)
    }

    @Test(arguments: fights) func itOpensOnThePlayerAndWhoeverIsNear(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for eye in openings(diorama) {
                #expect(eye.zoom <= 1)
                for token in diorama.tokens where token.side == .you || (token.standing && token.feet <= 25) {
                    #expect(diorama.whole(token, from: eye), "\(token.name), \(token.feet) ft, \(eye.page)")
                }
            }
        }
    }

    @Test(arguments: fights) func everyoneStandingIsWholeOrNamedAtTheEdge(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for eye in openings(diorama) + wanderings(diorama) {
                let chips = diorama.chips(from: eye)
                for token in diorama.tokens where token.standing {
                    let count = chips.filter { $0.handles.contains(token.handle) }.count
                    #expect(count == (diorama.whole(token, from: eye) ? 0 : 1), "\(token.name)")
                }
                #expect(chips.allSatisfy { (0..<8).contains($0.way) && !$0.names.isEmpty })
            }
        }
    }

    /// A chip as wide as its names, over the button at the page's bottom right.
    private func posted(_ diorama: Diorama, _ eye: Eye) -> (chips: [Diorama.Posted], button: CGRect) {
        let button = CGRect(x: eye.page.width - 132, y: eye.clear.maxY - 52, width: 120, height: 44)
        let names = diorama.names(from: eye, lettering, taken: [button])
        let chips = diorama.posted(diorama.chips(from: eye), from: eye, keeps: [button], names: names) {
            CGSize(width: Double($0.names.count) * 7 + 90, height: 32)
        }
        return (chips, button)
    }

    @Test(arguments: fights) func aChipLiesOverNoOther(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for eye in openings(diorama) + wanderings(diorama) {
                let (chips, button) = posted(diorama, eye)
                #expect(chips.map(\.chip) == diorama.chips(from: eye))
                for (index, one) in chips.enumerated() {
                    #expect(eye.clear.contains(one.box) && !one.box.intersects(button), "\(one)")
                    #expect(!chips.dropFirst(index + 1).contains { $0.box.intersects(one.box) }, "\(one)")
                }
            }
        }
    }

    @Test(arguments: fights) func aNameStandsAtItsOwnTokenAndOnNobodyElse(_ fight: String) throws {
        for (_, diorama) in try Self.moments(fight) {
            for eye in openings(diorama) {
                let (chips, button) = posted(diorama, eye)
                let taken = chips.map(\.box) + [button]
                let names = diorama.names(from: eye, lettering, taken: taken)
                for (index, name) in names.enumerated() {
                    for token in diorama.tokens where token.handle != name.id { #expect(!eye.disc(token.lies).touches(name.box)) }
                    #expect(eye.clear.contains(name.box) && !taken.contains { $0.intersects(name.box) })
                    #expect(!names.dropFirst(index + 1).contains { $0.box.intersects(name.box) })
                }
                // On the page it opens on there is room for everyone who stands there.
                for token in diorama.tokens where token.standing && diorama.whole(token, from: eye) {
                    #expect(names.contains { $0.id == token.handle }, "\(token.name), \(eye.page)")
                }
            }
        }
    }

    /// Rule W9. The panel drops a foe who is down, and the body keeps the name and the face last sent (CON-85).
    @Test(arguments: fights) func itHoldsNothingTheSeatWasNotSent(_ fight: String) throws {
        var met: [String: YardToken] = [:]
        for (yard, diorama) in try Self.moments(fight) {
            #expect(diorama.tokens.count == yard.who.count + 1)
            for token in diorama.tokens {
                let seen = try #require(([yard.me] + yard.who).first { $0.handle == token.handle })
                if !token.gone { met[token.handle] = seen }
                let sent = met[token.handle] ?? seen
                #expect(token.name == sent.name && token.kind == sent.kind, "\(token.name), sent as \(sent.name)")
            }
        }
    }

    @Test func aFallenGoblinIsStillAGoblin() throws {
        let fallen = try Self.moments("yard").flatMap(\.diorama.tokens).filter { $0.gone && $0.handle.hasPrefix("goblin") }
        #expect(!fallen.isEmpty)
        for token in fallen { #expect(token.name == "Goblin Warrior") }
    }

    @Test func theRingsWordsStandOnTheRing() throws {
        let walking = try Self.moments("yard").map(\.diorama).filter { $0.walk > 0 }
        #expect(!walking.isEmpty)
        for diorama in walking {
            let eye = diorama.opening(Self.pages[0], top: 110, dock: 190)
            let names = diorama.names(from: eye, lettering)
            let size = CGSize(width: 150, height: 18)
            let at = try #require(diorama.ringWords(from: eye, size: size, names: names))
            let (you, spot) = try (#require(diorama.you), #require(eye.spot(at)))
            #expect(abs(spot.apart(you.lies) - diorama.walk) < 0.01)
            let box = CGRect(x: at.x - 75, y: at.y - 9, width: 150, height: 18)
            #expect(eye.clear.contains(box) && !names.contains { $0.box.intersects(box) })
        }
    }
}
