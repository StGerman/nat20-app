import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The hero's health line (design §7.1, decision 40): it turns at half of the Hit Points, where the
/// table says "bloodied" and the dock begins to offer healing.
@Suite struct HealthTests {
    private func hero(hp: Int) throws -> Chrome.Hero {
        let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":\#(hp),"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let event = #"{"kind":"situation","situation":{"creatures":[],"down":[],"me":\#(me),"mode":"explore","next":[]}}"#
        let body = Wire.HostMessage.EventBody(event: try Wire.TableEvent(json: try JSONValue(parsing: Data(event.utf8))), seq: 1)
        let view = PageView().reduce(.message(.hello(hello))).reduce(.message(.event(body))).reduce(.message(.unnarrated))
        return try #require(Screen(view).chrome.me)
    }

    @Test(arguments: [(20, false), (11, false), (10, true), (5, true), (1, true), (0, true)])
    func theLineTurnsAtHalf(_ hp: Int, _ low: Bool) throws {
        let hero = try hero(hp: hp)
        #expect(hero.low == low)
        #expect(hero.hpText == "\(hp) of 20")
    }
}
