#if canImport(Metal)
    import CoreGraphics
    import Foundation
    import ImageIO
    import Metal
    import Testing

    @testable import Scenery
    @testable import Screen
    @testable import Seat

    /// The painter on a real chip. With `SCENERY_OUT` it also writes what it drew, for a person to look at;
    /// with `SCENERY_WORLD`, the folder of a world in nat20-studio, it draws that world's places with their own pictures.
    @MainActor
    @Suite(.enabled(if: MTLCreateSystemDefaultDevice() != nil)) struct PainterTests {
        private static let page = CGSize(width: 430, height: 932)

        /// A plain picture of one colour for each of the table's.
        private static func swatch(_ path: String) throws -> Data {
            let hue = CGFloat(path.utf8.reduce(0) { ($0 + Int($1)) % 97 }) / 97
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let info = CGImageAlphaInfo.premultipliedLast.rawValue
            let context = try #require(
                CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info))
            context.setFillColor(CGColor(srgbRed: 0.35 + hue / 2, green: 0.6, blue: 0.3, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            return try png(#require(context.makeImage()))
        }

        private static func png(_ image: CGImage) throws -> Data {
            let out = NSMutableData()
            let end = try #require(CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil))
            CGImageDestinationAddImage(end, image, nil)
            #expect(CGImageDestinationFinalize(end))
            return out as Data
        }

        /// One moment drawn to a picture, four bytes a point: blue, green, red, alpha.
        private func draw(_ moment: Moment, _ painter: Painter, scale: Int = 1) throws -> (pixels: [UInt8], width: Int, height: Int) {
            let (width, height) = (Int(moment.eye.page.width) * scale, Int(moment.eye.page.height) * scale)
            let sheet = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: Painter.format, width: width, height: height, mipmapped: false)
            sheet.usage = [.renderTarget, .shaderRead]
            sheet.storageMode = .shared
            let target = try #require(painter.device.makeTexture(descriptor: sheet))
            let buffer = try #require(painter.queue.makeCommandBuffer())
            painter.draw(moment, into: target, with: buffer)
            buffer.commit()
            buffer.waitUntilCompleted()
            #expect(buffer.error == nil)
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            target.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            return (pixels, width, height)
        }

        private func bright(_ picture: (pixels: [UInt8], width: Int, height: Int), _ at: CGPoint) -> Int {
            let start = (Int(at.y) * picture.width + Int(at.x)) * 4
            return picture.pixels[start..<start + 3].reduce(0) { $0 + Int($1) }
        }

        private static func eye(_ side: Double = 1) -> Eye {
            var eye = Eye(target: GroundSpot(east: -6, north: 36), page: page, top: 110, dock: 190)
            (eye.side, eye.zoom) = (side, 0.7)
            return eye
        }

        @Test func everyHourIsDrawnAndTheNightIsDarker() async throws {
            let painter = try await Painter.open(Yards.small(), art: Self.swatch)
            let spot = Self.eye().point(GroundSpot(east: 10, north: 20))
            let light = try [Wire.SeatHour.day, .evening, .night].map { try bright(draw(Moment(eye: Self.eye(), hour: $0), painter), spot) }
            #expect(light[0] > light[2] + 100 && light[1] > light[2], "\(light)")
            #expect(painter.drawn == 3)
        }

        @Test func aRoofThatGivesWayShowsTheFloorUnderIt() async throws {
            let painter = try await Painter.open(Yards.small(), art: Self.swatch)
            let eye = Self.eye()
            let floor = eye.point(GroundSpot(east: -5, north: 53))
            let whole = try draw(Moment(eye: eye, hour: .day), painter)
            let open = try draw(Moment(eye: eye, hour: .day, stays: [0: .init(roof: 0, body: 0.2)]), painter)
            #expect(bright(whole, floor) != bright(open, floor))
        }

        /// What a pile of pictures of a whole world looks like, for a person.
        @Test(.enabled(if: ProcessInfo.processInfo.environment["SCENERY_OUT"] != nil)) func picturesForAPerson() async throws {
            let all = ProcessInfo.processInfo.environment
            let out = URL(filePath: try #require(all["SCENERY_OUT"])), world = URL(filePath: try #require(all["SCENERY_WORLD"]))
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            for file in try FileManager.default.contentsOfDirectory(at: out.appending(path: "models"), includingPropertiesForKeys: nil) {
                let model = try JSONDecoder().decode(Wire.SeatModel.self, from: Data(contentsOf: file))
                let painter = try await Painter.open(model) { path in
                    try Data(
                        contentsOf: world.appending(
                            path: "places/"
                                + path.split(separator: "/").enumerated().filter { $0.offset != 1 }.map(\.element).joined(separator: "/")))
                }
                let frame = model.frameFt
                var eye = Self.eye()
                eye.target = GroundSpot(east: (frame.westFt + frame.eastFt) / 2, north: (frame.southFt + frame.northFt) / 2)
                for (name, moment) in moments(eye) {
                    let shot = try draw(moment, painter, scale: 2)
                    let image = try image(shot)
                    try Self.png(image).write(to: out.appending(path: "\(file.deletingPathExtension().lastPathComponent)-\(name).png"))
                }
            }
        }

        private func moments(_ eye: Eye) -> [(String, Moment)] {
            var (wide, above) = (eye, eye)
            wide.zoom = 0.35
            above.side = 0
            return [
                ("morning", Moment(eye: eye, hour: .morning)), ("day", Moment(eye: eye, hour: .day)),
                ("evening", Moment(eye: eye, hour: .evening)), ("night", Moment(eye: eye, hour: .night)),
                ("day-dark", Moment(eye: eye, hour: .day, darkTheme: true)), ("wide", Moment(eye: wide, hour: .day)),
                ("above", Moment(eye: above, hour: .day)),
                ("gives", Moment(eye: eye, hour: .day, stays: [0: .init(roof: 0, body: 0.25), 2: .init(body: 0.25)])),
            ]
        }

        private func image(_ shot: (pixels: [UInt8], width: Int, height: Int)) throws -> CGImage {
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            let provider = try #require(CGDataProvider(data: Data(shot.pixels) as CFData))
            return try #require(
                CGImage(
                    width: shot.width, height: shot.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: shot.width * 4,
                    space: space,
                    bitmapInfo: info, provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        }
    }
#endif
