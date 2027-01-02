import XCTest

/// "Who's where" over a place that has a model (docs/who-is-where-design.md): the table's own example of a
/// model under the recorded yard, with pictures of one colour for the table's.
@MainActor
final class PlaceTests: AppTestCase {
    /// The model stands with everyone on it, the button changes the view and back, a finger moves the place,
    /// and who leaves the view is named at its edge.
    func testAPlaceWithAModelIsSeenFromTheSideAndFromAbove() throws {
        let table = try FakeTable(party: ["bren": "Bren", "kit": "Kit"], try yard())
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-uitest-art", try pictures())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        app.buttons["bar.land-plot"].tap()
        let wolf = app.buttons["where.token.wolf_1"]
        XCTAssertTrue(wolf.waitForExistence(timeout: patience))
        XCTAssertEqual(wolf.value as? String, "21 ft north, went to: a hare's squeal")
        XCTAssertEqual(app.descendants(matching: .any)["where.mark.squeal"].label, "Sound: a hare's squeal")
        keep(app, "the place from the side")
        let view = app.buttons["where.view"]
        XCTAssertEqual(view.label, "From above")
        view.tap()
        XCTAssertTrue(settles { view.label == "From the side" })
        keep(app, "the place from above")
        view.tap()
        XCTAssertTrue(settles { view.label == "From above" })
        // The third wolf stands 44 feet off: a tap on its name at the edge goes there.
        let chips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'where.chip.'"))
        XCTAssertTrue(chips.firstMatch.waitForExistence(timeout: patience))
        XCTAssertTrue(chips.firstMatch.label.contains("3, 44 ft"), chips.firstMatch.label)
        chips.firstMatch.tap()
        XCTAssertTrue(settles { inView(app.buttons["where.token.wolf_3"]) })
        app.buttons["where.token.wolf_3"].tap()
        keep(app, "the third wolf, tapped")
    }

    /// The yard of the marks' tape as far as the wolves' run, its place with the model.
    private func yard() throws -> [String] {
        let (marks, model) = (try lines("marks-tape"), try lines("model-tape"))
        func place(_ line: String) throws -> [String: Any] {
            try XCTUnwrap(try XCTUnwrap(try object(line)["event"] as? [String: Any])["place"] as? [String: Any])
        }
        let modelled = try place(model[0])
        var here = try place(marks[0])
        (here["model"], here["hour"]) = (modelled["model"], modelled["hour"])
        return try marks.prefix(3).map { line in
            var line = try object(line)
            // A table names the place with every situation; the tape only with its first.
            guard var event = line["event"] as? [String: Any], event["positions"] != nil else { return line }
            event["place"] = here
            line["event"] = event
            return line
        }.map { String(bytes: try JSONSerialization.data(withJSONObject: $0), encoding: .utf8) ?? "" } + marks.suffix(1)
    }

    private func lines(_ name: String) throws -> [String] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jsonl"))
        return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
    }

    private func object(_ line: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
    }

    /// A folder with one plain picture for each the model names.
    private func pictures() throws -> String {
        let folder = URL.temporaryDirectory.appending(path: "art-\(UUID().uuidString)", directoryHint: .isDirectory)
        let colors: [String: UIColor] = [
            "ground/wend/mill-yard": .init(white: 0.72, alpha: 1), "skins/wend/hedge": .init(red: 0.35, green: 0.5, blue: 0.25, alpha: 1),
            "skins/wend/logs": .brown, "skins/wend/planks": .init(red: 0.6, green: 0.45, blue: 0.3, alpha: 1),
            "skins/wend/plaster": .init(red: 0.9, green: 0.87, blue: 0.78, alpha: 1), "skins/wend/shingles": .darkGray,
        ]
        for (name, color) in colors {
            let file = folder.appending(path: "\(name).webp")
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let size = CGSize(width: 64, height: 64)
            try UIGraphicsImageRenderer(size: size).pngData { page in
                color.setFill()
                page.fill(CGRect(origin: .zero, size: size))
            }.write(to: file)
        }
        return folder.path(percentEncoded: false)
    }
}
