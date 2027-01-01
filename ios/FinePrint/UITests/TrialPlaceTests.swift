import XCTest

/// Only on the trial's branch: the mill yard with its own pictures, for a person to look at.
@MainActor
final class TrialPlaceTests: AppTestCase {
    func testTheYard() throws {
        let world = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "world", withExtension: nil))
        let art = URL.temporaryDirectory.appending(path: "art-\(UUID().uuidString)", directoryHint: .isDirectory)
        for kind in ["ground", "skins"] {
            try FileManager.default.createDirectory(at: art.appending(path: kind), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: world.appending(path: "places/\(kind)"), to: art.appending(path: "\(kind)/wend"))
        }
        try FileManager.default.copyItem(at: world.appending(path: "places/portraits"), to: art.appending(path: "portraits"))
        let model = try JSONSerialization.jsonObject(with: Data(contentsOf: world.appending(path: "models/mill_yard.json")))
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "yard.tape", withExtension: "jsonl"))
        let tape = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
        for (at, hour, appearance) in [(127, "day", "light"), (205 - 4, "evening", "light"), (127, "night", "dark"), (402, "morning", "light")] {
            var line = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(tape[at].utf8)) as? [String: Any])
            var event = try XCTUnwrap(line["event"] as? [String: Any])
            event["place"] = ["id": "mill_yard", "name": "The mill yard", "plan": "wend/mill_yard", "plate": "wend/yard.jpg", "daylight": "day", "hour": hour, "model": model]
            line["event"] = event
            let told = String(bytes: try JSONSerialization.data(withJSONObject: line), encoding: .utf8) ?? ""
            let ask = try XCTUnwrap(tape[at...].first { $0.contains("\"ask\"") && $0.contains("combat_turn") })
            let table = try FakeTable(party: ["bren": "Bren", "torva": "Torva", "ilsa": "Ilsa", "maren": "Maren"], [told, ask])
            defer { table.stop() }
            let app = launch(
                "-uitest-signed-in", "-uitest-last", try table.start(), "-uitest-art", art.path(percentEncoded: false), "-appearance",
                appearance)
            app.buttons["link.last"].tap()
            XCTAssertTrue(app.buttons["bar.land-plot"].waitForExistence(timeout: patience))
            _ = readToTheMoves(app)
            app.buttons["bar.land-plot"].tap()
            XCTAssertTrue(app.buttons["where.view"].waitForExistence(timeout: patience))
            sleep(2)
            keep(app, "\(at)-\(hour)-side")
            app.buttons["where.view"].tap()
            sleep(3)
            keep(app, "\(at)-\(hour)-above")
            app.buttons["where.view"].tap()
            sleep(2)
            app.swipeDown()
            sleep(2)
            keep(app, "\(at)-\(hour)-moved")
            app.terminate()
        }
    }
}
