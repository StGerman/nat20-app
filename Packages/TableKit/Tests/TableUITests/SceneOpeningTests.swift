import Foundation
import Seat
import Testing

@testable import Screen
@testable import TableUI

/// A chapter opens with the turn of the paper, and half a second later with the bass of the new place's own hour
/// (design §8.2, decision 64). The new place comes here as it does when the panel's refresh failed: without one, while
/// the screen still holds the old place's.
@MainActor @Test(arguments: [("day", "night", "theme-night"), ("night", "day", "theme-day"), ("night", nil, "theme-day")])
func aChapterOpensWithTheBassOfItsHour(before: String, now: String?, theme: String) async throws {
    let suite = "scene-opening-tests-\(UUID().uuidString)"
    let saved = try #require(UserDefaults(suiteName: suite))
    defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
    let takes = ["page", "theme-day", "theme-night"].map { ($0, [SoundShelf.Take(file: URL(filePath: "/\($0).wav"), lands: 0)]) }
    let tape = Listener()
    let state = TableViewState()
    state.sounds = Sounds(saved: saved, shelf: SoundShelf(takes: Dictionary(uniqueKeysWithValues: takes)), out: tape.out)

    let me = #"{"conditions":[],"effects":[],"handle":"bren","hp":20,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
    let panel = #","situation":{"creatures":[],"down":[],"me":\#(me),"mode":"explore","next":[]}"#
    let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
    let view = try PageView().reduce(.message(.hello(hello)))
        .arriving(at: "road", daylight: before, panel: panel, seq: 1)
        .arriving(at: "yard", daylight: now, seq: 2)
    let line = try #require(view.story.last { $0.beat == .plate })
    #expect(line.text == "yard" && view.situation?.body["place"]?["name"]?.string == "road")

    await state.open(line, asks: [], art: nil, quietly: true)
    #expect(tape.names == ["page"])
    #expect(tape.tunes.map { $0.take.file.lastPathComponent } == ["\(theme).wav"] && tape.tunes.first?.waits == 0.5)
    #expect(state.opening == nil)
}

extension PageView {
    fileprivate func arriving(at place: String, daylight: String?, panel: String = "", seq: Int) throws -> PageView {
        let hour = daylight.map { #""daylight":"\#($0)","# } ?? ""
        let place = #"{"kind":"situation","place":{\#(hour)"name":"\#(place)","plate":"\#(place)","plan":"\#(place)"}\#(panel)}"#
        let event = try Wire.TableEvent(json: JSONValue(parsing: Data(place.utf8)))
        return reduce(.message(.event(.init(event: event, seq: seq)))).reduce(.message(.unnarrated))
    }
}
