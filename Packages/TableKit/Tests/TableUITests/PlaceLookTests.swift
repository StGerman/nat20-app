import SwiftUI
import Testing

@testable import Screen
@testable import TableUI

/// What slides on "Who's where" over a model (docs/who-is-where-design.md §3), halfway as SwiftUI sums it up.
@Suite struct PlaceLookTests {
    private func token(_ handle: String, _ east: Double, _ north: Double) -> Diorama.Token {
        let spot = GroundSpot(east: east, north: north)
        return Diorama.Token(handle: handle, name: handle, side: .foe, down: false, gone: false, stands: spot, lies: spot, feet: 0)
    }

    private func look(_ east: Double, _ tokens: [Diorama.Token]) -> PlaceLook {
        PlaceLook(Eye(target: GroundSpot(east: east, north: 0), page: CGSize(width: 430, height: 932)), tokens)
    }

    @Test func aTokenIsHalfwayWhenTheEyeIs() {
        let (from, to) = (look(0, [token("wolf", 10, 0)]), look(8, [token("wolf", 20, 6)]))
        var way = to - from
        way.scale(by: 0.5)
        for half in [from + way, to - way] {
            #expect(half.eye.x == 4)
            #expect(half.people["wolf"] == [15, 3])
        }
    }

    /// Who comes in while the view slides stands where they are at once, and who leaves is not sought.
    @Test func whoHasJustComeDoesNotFlyIn() {
        let (from, to) = (look(0, [token("goblin", 3, 3)]), look(8, [token("wolf", 20, 6)]))
        var way = to - from
        way.scale(by: 0.5)
        #expect((to - way).people == ["wolf": [20, 6]])
        #expect((to - way).eye.x == 4)
    }

    @Test func aRoofFadesApartFromItsWalls() {
        let whole = Gone(), open = Gone([0: .roof, 2: .body])
        var half = open - whole
        half.scale(by: 0.5)
        #expect(half.stays[0] == .init(roof: 0.5, body: 1))
        #expect(half.stays[2]?.roof == 1 && abs((half.stays[2]?.body ?? 0) - 0.61) < 0.001)
        #expect((open - open).stays.isEmpty)
    }

    @Test func aFoeIsDownAndAFriendUnconscious() {
        var wolf = token("wolf 2", 0, 0), kit = token("Kit", 0, 0)
        (wolf.down, kit.down, kit.side) = (true, true, .friend)
        #expect(PlaceWords("en").name(wolf) == "wolf 2, down" && PlaceWords("en").name(kit) == "Kit, unconscious")
        #expect(PlaceWords("ru").name(wolf) == "wolf 2, лежит" && PlaceWords("ru").name(kit) == "Kit, без сознания")
    }
}
