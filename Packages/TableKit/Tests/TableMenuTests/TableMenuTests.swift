import CoreImage
import Foundation
import Launcher
import TableLink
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
        /// The same table, open from any network.
        private var roadLink: String {
            link + "&peer=\(String(repeating: "ea4a6c63", count: 8))&via=https%3A%2F%2Fnat20-relay.fly.dev%2F"
                + "&pass=\(String(repeating: "0f1e2d3c", count: 6))"
        }

        /// What Apple's own reader finds in a picture of the code.
        private func read(_ code: CGImage) -> [TableLink] {
            let reader = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
            let found = reader?.features(in: CIImage(cgImage: code)) ?? []
            return found.compactMap { ($0 as? CIQRCodeFeature)?.messageString }.compactMap(TableLink.init)
        }

        /// A figure as the studio draws them, 396 high: a hatched body, and a staff held off it.
        private func hero(width: Int = 240) throws -> CGImage {
            let context = try #require(
                CGContext(
                    data: nil, width: width, height: 396, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            for line in stride(from: 0, to: 320, by: 16) { context.fill(CGRect(x: 80, y: line, width: width - 90, height: 8)) }
            context.fill(CGRect(x: 6, y: 0, width: 10, height: 390))
            context.fill(CGRect(x: 6, y: 160, width: 80, height: 10))
            return try #require(context.makeImage())
        }

        @Test(arguments: [600, 1200]) func theRoundCodeReadsWithAnFOrAHeroInTheMiddle(pixels: Int) throws {
            let plain = try #require(QRCode.image(link, pixels: pixels))
            let table = try #require(TableLink(link))
            #expect(read(plain) == [table])
            for width in [160, 240, 420] {
                let code = try #require(QRCode.image(link, doodle: hero(width: width), pixels: pixels))
                #expect(read(code) == [table], "a figure \(width) wide")
            }
            let away = try #require(QRCode.image(roadLink, pixels: pixels))
            #expect(read(away) == [try #require(TableLink(roadLink))])
            #expect((plain.width, plain.height) == (pixels, pixels))
        }

        @Test func theDotsStandOffTheWholeFigure() throws {
            let figure = try #require(HeroFigure(hero(width: 160), side: 61))
            // Upright and in the middle, as tall as the picture's own height says.
            #expect(abs(figure.place.midX - 30.5) < 0.01 && abs(figure.place.midY - 30.5) < 0.01)
            #expect(abs(figure.place.height - 390 * 0.66 * 61 / 396) < 0.5)
            let (left, top) = (Int(figure.place.minX), Int(figure.place.minY))
            // The staff rises over the body's head on its own side only.
            #expect(figure.covers(left, top + 1))
            #expect(!figure.covers(Int(figure.place.maxX) - 1, top + 1))
            #expect(figure.covers(30, 40))
            #expect(!figure.covers(left - 3, 30) && !figure.covers(8, 8))
        }

        @Test func aWideFigureIsDrawnSmallerSoTheCodeStillReads() throws {
            let (slim, wide) = try (#require(HeroFigure(hero(width: 160), side: 61)), #require(HeroFigure(hero(width: 420), side: 61)))
            #expect(slim.share <= HeroFigure.share && wide.share <= HeroFigure.share)
            #expect(wide.place.height < slim.place.height)
        }

        @Test func anEmptyPictureLeavesTheF() throws {
            let context = try #require(
                CGContext(
                    data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            let empty = try #require(context.makeImage())
            #expect(HeroFigure(empty, side: 61) == nil)
            #expect(QRCode.png(link, doodle: empty) == QRCode.png(link))
        }

        @Test func theCodeForClaudeIsAPNGThatReads() throws {
            let png = try #require(QRCode.png(link))
            #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
            #expect(read(try #require(QRCode.picture(png))) == [try #require(TableLink(link))])
        }

        @Test func theSquaresAreTheWholeCode() throws {
            let modules = try #require(Modules(link))
            #expect((modules.side - 17) % 4 == 0)
            // The timing row between the two upper eyes alternates, dark first.
            #expect((8..<modules.side - 8).allSatisfy { modules.isDark($0, 6) == ($0 % 2 == 0) })
            #expect(modules.isDark(0, 0) && modules.isDark(modules.side - 1, 0) && !modules.isDark(1, 1))
        }

        /// 61 squares is what an iPhone reads from the Mac's screen; the whole road link took 85.
        @Test func aRoadLinksCodeIsAsCoarseAsAHomeLinks() throws {
            let road = try #require(TableLink(roadLink))
            #expect(try #require(Modules(road.code)).side <= 61)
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
