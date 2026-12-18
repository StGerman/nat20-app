import Foundation
import Launcher
import Testing

@testable import TableMenu

#if os(macOS)
    /// The menu's pieces that need no window: the code, the mark, the small print's words.
    @MainActor
    struct TableMenuTests {
        @Test func theCodeIsASquareOfTheLink() throws {
            let link = "fineprint://table?host=192.168.1.20&port=4100&token=abc&table=t1"
            let code = try #require(QRCode.image(link, scale: 4))
            #expect(code.width == code.height)
            #expect(code.width >= 25 * 4)
            let png = try #require(QRCode.png(link))
            #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
            #expect(CodeScreen.host(link) == "192.168.1.20")
        }

        @Test func theMarkSaysTheStateByShape() {
            #expect(MenuMark.shape(.idle) == .outline)
            #expect(MenuMark.shape(.opening(.building, .arrivals(.en), line: nil)) == .opening)
            #expect(MenuMark.shape(.failed(.cancelled)) == .needsYou)
            let image = MenuMark.image(.filled)
            #expect(image.isTemplate)
            #expect(image.size == NSSize(width: 18, height: 18))
        }

        @Test func theDayAHeroWasWrittenReadsAsADay() {
            #expect(WhoYouPlay.day("2026-12-18").hasPrefix("18 "))
            #expect(WhoYouPlay.day("someday") == "someday")
        }

        @Test func theStepsAreNamedAsTheWindowSaysThem() {
            #expect(Step.allCases.map(OpeningScreen.words) == ["Pulled", "Building", "Starting the server", "Opening the table"])
        }
    }
#endif
