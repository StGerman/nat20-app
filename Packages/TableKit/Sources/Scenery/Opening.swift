#if canImport(Metal)
    import Foundation
    import Metal
    import Seat

    extension Painter {
        private static var made: Tools?

        /// A painter for the place, once all its pictures are there: `art` fetches one of the table's by its
        /// path. It throws when one is missing, and the page shows the painted plan instead. A cancelled
        /// task stops at the next picture.
        public static func open(_ model: Wire.SeatModel, art: @Sendable (String) async throws -> Data) async throws -> Painter {
            let tools = try made ?? Tools()
            made = tools
            let packing = Packing(device: tools.device, queue: tools.queue)
            var pictures: [Picture: any MTLTexture] = [:]
            for path in Set(Place.art(model)) {
                let data = try await art(path)
                try Task.checkCancellation()
                pictures[.art(path)] = try await packed(data, by: packing)
            }
            if model.around.land != .indoors {
                for own in Picture.Own.allCases {
                    try Task.checkCancellation()
                    guard let file = Bundle.module.url(forResource: own.rawValue, withExtension: "webp", subdirectory: "Land") else {
                        throw PainterFailure.picture(own.rawValue)
                    }
                    pictures[.own(own)] = try await packed(Data(contentsOf: file), by: packing)
                }
            }
            let tall = pictures.reduce(into: [String: Double]()) { tall, picture in
                if case .art(let path) = picture.key { tall[path] = Double(picture.value.height) / Double(picture.value.width) }
            }
            return try Painter(Place(model, tall: tall), pictures: pictures, tools: tools)
        }

        /// Off the main thread: a large picture takes a tenth of a second the first time.
        private static func packed(_ data: Data, by packing: Packing) async throws -> any MTLTexture {
            try await Task.detached(priority: .userInitiated) { Packed(texture: try packing.texture(data)) }.value.texture
        }

        /// A texture handed over once, filled before and only read after.
        private struct Packed: @unchecked Sendable { let texture: any MTLTexture }
    }

    extension Packing: @unchecked Sendable {}
#endif
