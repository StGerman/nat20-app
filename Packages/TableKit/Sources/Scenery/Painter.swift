#if canImport(Metal)
    import Foundation
    import Metal
    import Screen
    import Seat

    /// What one picture of a place is made of: nothing here changes, no picture is drawn (rule W8).
    public struct Moment: Equatable, Sendable {
        public var eye: Eye
        public var hour: Wire.SeatHour
        public var darkTheme: Bool
        /// How much of each solid stays, by its index: 1 whole, 0 gone. A house's roof apart from its walls.
        public var stays: [Int: Stays]
        /// The wind: how long it has blown, in seconds, and how hard.
        public var wind: (time: Float, gust: Float)

        public struct Stays: Equatable, Sendable {
            public var roof: Float
            public var body: Float

            public init(roof: Float = 1, body: Float = 1) { (self.roof, self.body) = (roof, body) }
        }

        public init(
            eye: Eye, hour: Wire.SeatHour, darkTheme: Bool = false, stays: [Int: Stays] = [:], wind: (time: Float, gust: Float) = (0, 0)
        ) {
            (self.eye, self.hour, self.darkTheme, self.stays, self.wind) = (eye, hour, darkTheme, stays, wind)
        }

        public static func == (one: Moment, two: Moment) -> Bool {
            one.eye == two.eye && one.hour == two.hour && one.darkTheme == two.darkTheme && one.stays == two.stays && one.wind == two.wind
        }
    }

    public enum PainterFailure: Error { case noMetal, noShaders, picture(String) }

    /// Draws a place as a model, only when it is asked to.
    @MainActor
    public final class Painter {
        public static let format = MTLPixelFormat.bgra8Unorm
        public let device: any MTLDevice
        public let queue: any MTLCommandQueue
        private let tools: Tools
        private let place: Place
        private let vertices: any MTLBuffer
        private let pictures: [Picture: any MTLTexture]
        private let shade: any MTLTexture
        private let sunMap: any MTLTexture
        private var color: (any MTLTexture)?
        private var depth: (any MTLTexture)?
        private var shadowsFor: Shadows?
        /// How many pictures it has drawn.
        public private(set) var drawn = 0

        /// What the shadow map was last drawn for.
        private struct Shadows: Equatable {
            let hour: Wire.SeatHour
            let risen: Float
            let gone: Set<Piece.Owner>
        }

        /// The same order and sizes as in Scenery.metal.
        private struct Scene {
            var eye, sun: Matrix
            var from, sunward, sunlight, sky, ground, mist, ends, land: SIMD4<Float>
            var lamps = Lamps()
        }

        /// The four lamps the shader reads: where each burns, and how far it reaches.
        private struct Lamps {
            var first = SIMD4<Float>.zero
            var second = SIMD4<Float>.zero
            var third = SIMD4<Float>.zero
            var fourth = SIMD4<Float>.zero

            init(_ all: [SIMD4<Float>] = []) {
                for (lamp, slot) in zip(all, [\Lamps.first, \.second, \.third, \.fourth]) { self[keyPath: slot] = lamp }
            }
        }

        init(_ place: Place, pictures: [Picture: any MTLTexture], tools: Tools) throws {
            (self.place, self.pictures, self.tools) = (place, pictures, tools)
            (device, queue) = (tools.device, tools.queue)
            let bytes = place.mesh.corners.count * MemoryLayout<Float>.stride
            guard let buffer = device.makeBuffer(bytes: place.mesh.corners, length: max(bytes, 4)) else { throw PainterFailure.noMetal }
            vertices = buffer
            (shade, sunMap) = try (tools.sheet(place.shade), tools.shadowMap())
        }

        /// Draws the moment into `target`; the caller commits the buffer and shows the picture.
        public func draw(_ moment: Moment, into target: any MTLTexture, with buffer: any MTLCommandBuffer) {
            let hour = Hour.of(moment.hour, in: place.model.around)
            var scene = scene(moment, hour)
            castShadows(moment, &scene, buffer)
            if color?.width != target.width || color?.height != target.height {
                (color, depth) = (tools.attachment(Self.format, target), tools.attachment(.depth32Float, target))
            }
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass(target, hour.backdrop(darkTheme: moment.darkTheme)))
            else { return }
            encoder.setFrontFacing(.counterClockwise)
            encoder.setVertexBuffer(vertices, offset: 0, index: 0)
            encoder.setVertexBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
            encoder.setFragmentBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
            encoder.setFragmentTexture(shade, index: 1)
            encoder.setFragmentTexture(sunMap, index: 2)
            for (piece, stays) in order(moment) { draw(piece, stays, encoder) }
            encoder.endEncoding()
            drawn += 1
        }

        /// The pieces in the order they are drawn: what is whole, the strips on the ground, what is fading,
        /// then the grass and the mist.
        private func order(_ moment: Moment) -> [(piece: Piece, stays: Float)] {
            let all = place.mesh.pieces.map { ($0, Self.stays($0.owner, moment)) }.filter { $0.1 > 0.01 }
            func rank(_ piece: Piece, _ stays: Float) -> Int {
                switch piece.mode {
                case .solid, .cut: stays < 1 ? 2 : 0
                case .strip: 1
                case .grass: 3
                case .mist: 4
                }
            }
            return (0..<5).flatMap { now in all.filter { rank($0.0, $0.1) == now } }
        }

        private static func stays(_ owner: Piece.Owner?, _ moment: Moment) -> Float {
            guard let owner, let stays = moment.stays[owner.solid] else { return 1 }
            return owner.roof ? stays.roof : stays.body
        }

        private func draw(_ piece: Piece, _ stays: Float, _ encoder: any MTLRenderCommandEncoder) {
            var stays = stays
            encoder.setRenderPipelineState(tools.pipe(piece.mode, fading: stays < 1))
            encoder.setDepthStencilState(piece.mode == .strip || piece.mode == .mist ? tools.reads : tools.writes)
            encoder.setFragmentSamplerState(piece.picture == .own(.meadow) ? tools.mirror : tools.wrap, index: 0)
            encoder.setFragmentTexture(pictures[piece.picture], index: 0)
            encoder.setFragmentBytes(&stays, length: MemoryLayout<Float>.stride, index: 2)
            encoder.drawPrimitives(type: .triangle, vertexStart: piece.first, vertexCount: piece.count)
        }

        private func pass(_ target: any MTLTexture, _ paper: Light) -> MTLRenderPassDescriptor {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = color
            pass.colorAttachments[0].resolveTexture = target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .multisampleResolve
            pass.colorAttachments[0].clearColor = MTLClearColor(
                red: Double(paper.x), green: Double(paper.y), blue: Double(paper.z), alpha: 1)
            pass.depthAttachment.texture = depth
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .dontCare
            return pass
        }

        /// The shadow map, drawn again only when the hour, the eye's height or what throws shadows changed.
        private func castShadows(_ moment: Moment, _ scene: inout Scene, _ buffer: any MTLCommandBuffer) {
            let gone = Set(place.mesh.pieces.compactMap(\.owner).filter { Self.stays($0, moment) < 0.5 })
            let shadows = Shadows(hour: moment.hour, risen: moment.eye.risen, gone: gone)
            guard shadows != shadowsFor else { return }
            shadowsFor = shadows
            let pass = MTLRenderPassDescriptor()
            pass.depthAttachment.texture = sunMap
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.storeAction = .store
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            encoder.setDepthStencilState(tools.writes)
            encoder.setVertexBuffer(vertices, offset: 0, index: 0)
            encoder.setVertexBytes(&scene, length: MemoryLayout<Scene>.stride, index: 1)
            encoder.setFragmentSamplerState(tools.wrap, index: 0)
            for piece in place.mesh.pieces where piece.casts && !(piece.owner.map(gone.contains) ?? false) {
                encoder.setRenderPipelineState(piece.mode == .cut ? tools.castCut : tools.castSolid)
                encoder.setFragmentTexture(pictures[piece.picture], index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: piece.first, vertexCount: piece.count)
            }
            encoder.endEncoding()
        }

        private func scene(_ moment: Moment, _ hour: Hour) -> Scene {
            let (eye, middle, half) = (moment.eye, place.middle, place.half)
            let from = eye.place
            let centre = SIMD4<Float>(Float(middle.east), Float(-middle.north), Float(half.wide), Float(half.deep))
            let sun = SunSight(
                toward: hour.sun, middle: SIMD3(centre.x, 0, centre.y), wide: max(centre.z, centre.w) + 55)
            let lamps = place.model.lamps.prefix(4).map {
                SIMD4(Float($0.atFt.xFt), Float($0.atFt.zFt), Float(-$0.atFt.yFt), Float($0.reachFt))
            }
            let (outside, inside) = (!place.model.around.closed, place.model.around.land == .indoors)
            let sunward = hour.sun / max((hour.sun * hour.sun).sum().squareRoot(), 1e-6)
            var scene = Scene(
                eye: eye.matrix, sun: sun.matrix, from: SIMD4(Float(from.east), Float(from.up), Float(-from.north), eye.risen),
                sunward: SIMD4(sunward, moment.wind.time),
                sunlight: SIMD4(hour.sunlight, moment.darkTheme && !hour.dark ? 0.74 : 1), sky: SIMD4(hour.sky, moment.wind.gust),
                ground: SIMD4(hour.ground, hour.lamps), mist: SIMD4(hour.mist, inside ? 0 : 0.1 * hour.haze), ends: centre,
                land: [outside ? 0.085 * (0.6 + 0.4 * hour.haze) : 0, Float(lamps.count), 0, 0])
            scene.lamps = Lamps(Array(lamps))
            return scene
        }
    }
#endif
