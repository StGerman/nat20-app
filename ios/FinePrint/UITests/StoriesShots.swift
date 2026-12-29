import XCTest

/// Pictures for the PR, not for merge.
@MainActor
final class StoriesShots: AppTestCase {
    func testPictures() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "shots-seed")
        let link = "fineprint://table?host=127.0.0.1&port=9&token=0123456789abcdef0123456789abcdef"
        let links = "{" + ["mill", "fair", "board"].map { "\"\($0)\":\"\(link)\"" }.joined(separator: ",") + "}"
        for (lang, count, look) in [("en", 3, "light"), ("en", 3, "dark"), ("en", 1, "light"), ("ru", 3, "light"), ("ru", 1, "dark")] {
            let app = XCUIApplication()
            app.launchArguments = [
                "-uitest", "-AppleLanguages", "(\(lang))", "-AppleLocale", lang == "en" ? "en_US" : "ru_RU", "-uitest-signed-in",
                "-appearance", look, "-uitest-stories", root.appending(path: "\(lang)-\(count)").path(), "-uitest-links", links,
            ]
            app.launch()
            XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
            keep(app, "shot \(lang) \(count) \(look)")
            app.buttons["stories.continue"].tap()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            keep(app, "shot \(lang) \(count) \(look) opening")
            XCTAssertTrue(app.buttons["stories.off"].waitForExistence(timeout: patience))
            keep(app, "shot \(lang) \(count) \(look) no answer")
            app.terminate()
        }
    }
}
