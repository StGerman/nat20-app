import CoreImage
import Foundation
import Launcher
import Testing

@testable import TableMenu

#if os(macOS)
    /// The menu's pieces that need no window: the code, the mark, the small print's words.
    @MainActor
    struct TableMenuTests {
        /// As long as a real one: two 128-bit tokens.
        private let link =
            "fineprint://table?host=192.168.1.20&port=4100&token=0123456789abcdef0123456789abcdef"
            + "&relay=fedcba9876543210fedcba9876543210&table=t1"

        /// What Apple's own reader finds in a picture of the code.
        private func read(_ code: CGImage) -> [String] {
            let reader = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
            let found = reader?.features(in: CIImage(cgImage: code)) ?? []
            return found.compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        }

        /// A head darker than any the studio has: every other line of the middle is ink.
        private func head() throws -> CGImage {
            let context = try #require(
                CGContext(
                    data: nil, width: 320, height: 320, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            for line in stride(from: 0, to: 320, by: 16) { context.fill(CGRect(x: 0, y: line, width: 320, height: 8)) }
            return try #require(context.makeImage())
        }

        @Test(arguments: [600, 1200]) func theRoundCodeReadsWithAnFOrAHeadInTheMiddle(pixels: Int) throws {
            let plain = try #require(QRCode.image(link, pixels: pixels))
            #expect(read(plain) == [link])
            let headed = try #require(QRCode.image(link, doodle: head(), pixels: pixels))
            #expect(read(headed) == [link])
            #expect((plain.width, plain.height) == (pixels, pixels))
        }

        @Test func theCodeForClaudeIsAPNGThatReads() throws {
            let png = try #require(QRCode.png(link))
            #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
            #expect(read(try #require(QRCode.picture(png))) == [link])
        }

        @Test func theSquaresAreTheWholeCode() throws {
            let modules = try #require(Modules(link))
            #expect((modules.side - 17) % 4 == 0)
            // The timing row between the two upper eyes alternates, dark first.
            #expect((8..<modules.side - 8).allSatisfy { modules.isDark($0, 6) == ($0 % 2 == 0) })
            #expect(modules.isDark(0, 0) && modules.isDark(modules.side - 1, 0) && !modules.isDark(1, 1))
        }

        @Test func theLinkNamesItsHost() {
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
