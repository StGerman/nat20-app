import CoreGraphics
import Foundation
import ImageIO
import Metal
import Testing

@testable import Scenery
@testable import Seat
@testable import TableUI

/// Which place stands when the party goes on while its model is still on the way.
@MainActor
@Suite(.enabled(if: MTLCreateSystemDefaultDevice() != nil)) struct PlaceModelTests {
    private static func room(_ name: String) throws -> Wire.SeatModel {
        let text = """
            {"frame_ft":{"west_ft":0,"east_ft":20,"south_ft":0,"north_ft":20},"ground":"ground/w/\(name).webp",
             "solids":[],"skins":{},"lamps":[],"around":{"land":"indoors","runs":[]}}
            """
        return try JSONDecoder().decode(Wire.SeatModel.self, from: Data(text.utf8))
    }

    private static func picture(_ path: String) throws -> Data {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = try #require(
            CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info))
        let out = NSMutableData()
        let end = try #require(CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil))
        try CGImageDestinationAddImage(end, #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(end))
        return out as Data
    }

    /// A picture that does not come until it is given up.
    private static func never(_ path: String) async throws -> Data {
        try await Task.sleep(for: .seconds(3600))
        return Data()
    }

    @Test func backWhereAModelStandsTheOtherIsGivenUp() async throws {
        let (yard, cellar) = try (Self.room("yard"), Self.room("cellar"))
        let place = PlaceModel()
        place.open(yard, art: Self.picture)
        await place.opening?.task.value
        #expect(place.painter(for: yard) != nil)

        place.open(cellar, art: Self.never)
        let late = try #require(place.opening?.task)
        place.open(yard, art: Self.never)
        #expect(late.isCancelled)
        await late.value
        #expect(place.painter(for: yard) != nil)
        #expect(place.opening == nil)
    }

    @Test func aTableLeftStopsTheModelOnItsWay() async throws {
        let yard = try Self.room("yard")
        let place = PlaceModel()
        place.open(yard, art: Self.never)
        let late = try #require(place.opening?.task)
        place.leave()
        await late.value
        #expect(place.painter(for: yard) == nil)

        place.open(yard, art: Self.picture)
        await place.opening?.task.value
        #expect(place.painter(for: yard) != nil)
    }
}
