import Metal
import simd

/// The yard drawn by our own small renderer: one sun, one lamp, two shadow maps, one shader. The fallback of design §7.
@MainActor
final class MetalYard {
    static let format = MTLPixelFormat.bgra8Unorm
    let device: any MTLDevice
    let queue: any MTLCommandQueue
    private let groups: [YardGroup]
    private let vertices: any MTLBuffer
    private let textures: YardTextures
    private var pipes: [String: any MTLRenderPipelineState] = [:]
    private let castSolid: any MTLRenderPipelineState
    private let castCut: any MTLRenderPipelineState
    private let writes: any MTLDepthStencilState
    private let reads: any MTLDepthStencilState
    private let wrap: any MTLSamplerState
    private let mirror: any MTLSamplerState
    private let sunMap: any MTLTexture
    private let lampMap: any MTLTexture
    private var color: (any MTLTexture)?
    private var depth: (any MTLTexture)?
    private var shadowsFor: (hour: Int, side: Float)?
    private(set) var frames = 0

    struct Scene {
        var eye, sun, lamp: simd_float4x4
        var at, sunDir, sunColor, sky, ground, fog, more, spotAt, spotDir: SIMD4<Float>
    }

    init(device: any MTLDevice, model: YardModel, packed: Bool = false) throws {
        self.device = device
        guard let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary() else { throw YardError.metal }
        self.queue = queue
        groups = model.groups
        textures = try YardTextures(device: device, queue: queue, files: Set(model.groups.map(\.file)).subtracting(["mist", "glow"]).union(["ao.webp"]), packed: packed)
        guard let buffer = model.vertices.withUnsafeBytes({ raw in raw.baseAddress.flatMap { device.makeBuffer(bytes: $0, length: raw.count) } })
        else { throw YardError.metal }
        vertices = buffer

        func pipe(_ fragment: String, cut: Float, sharp: Bool, blend: Bool, add: Bool = false) throws -> any MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(), values = MTLFunctionConstantValues()
            var cut = cut, sharp = sharp
            values.setConstantValue(&cut, type: .float, index: 0)
            values.setConstantValue(&sharp, type: .bool, index: 1)
            d.vertexFunction = library.makeFunction(name: "yardVertex")
            d.fragmentFunction = try library.makeFunction(name: fragment, constantValues: values)
            d.rasterSampleCount = 4
            d.depthAttachmentPixelFormat = .depth32Float
            d.isAlphaToCoverageEnabled = sharp
            let c = d.colorAttachments[0]
            c?.pixelFormat = Self.format
            c?.isBlendingEnabled = blend
            c?.sourceRGBBlendFactor = .sourceAlpha
            c?.destinationRGBBlendFactor = add ? .one : .oneMinusSourceAlpha
            c?.sourceAlphaBlendFactor = .zero
            c?.destinationAlphaBlendFactor = .one
            return try device.makeRenderPipelineState(descriptor: d)
        }
        pipes["solid"] = try pipe("yardFragment", cut: 0, sharp: false, blend: false)
        pipes["cut"] = try pipe("yardFragment", cut: 0.5, sharp: true, blend: false)
        pipes["strip"] = try pipe("yardFragment", cut: 0, sharp: false, blend: true)
        pipes["grass"] = try pipe("yardFragment", cut: 0.2, sharp: false, blend: true)
        pipes["mist"] = try pipe("mistFragment", cut: 0, sharp: false, blend: true)
        pipes["glow"] = try pipe("glowFragment", cut: 0, sharp: false, blend: true, add: true)

        func cast(_ fragment: String?) throws -> any MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "castVertex")
            d.fragmentFunction = fragment.flatMap { library.makeFunction(name: $0) }
            d.depthAttachmentPixelFormat = .depth16Unorm
            return try device.makeRenderPipelineState(descriptor: d)
        }
        castSolid = try cast(nil)
        castCut = try cast("castFragment")

        func depthState(_ write: Bool) throws -> any MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = .lessEqual
            d.isDepthWriteEnabled = write
            guard let s = device.makeDepthStencilState(descriptor: d) else { throw YardError.metal }
            return s
        }
        writes = try depthState(true)
        reads = try depthState(false)
        func sampler(_ mode: MTLSamplerAddressMode) throws -> any MTLSamplerState {
            let d = MTLSamplerDescriptor()
            d.minFilter = .linear
            d.magFilter = .linear
            d.mipFilter = .linear
            d.maxAnisotropy = 8
            d.sAddressMode = mode
            d.tAddressMode = mode
            guard let s = device.makeSamplerState(descriptor: d) else { throw YardError.metal }
            return s
        }
        wrap = try sampler(.repeat)
        mirror = try sampler(.mirrorRepeat)
        func map(_ size: Int) throws -> any MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth16Unorm, width: size, height: size, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead]
            d.storageMode = .private
            guard let t = device.makeTexture(descriptor: d) else { throw YardError.metal }
            return t
        }
        sunMap = try map(2048)
        lampMap = try map(1024)
    }

    var textureBytes: Int { textures.bytes + sunMap.allocatedSize + lampMap.allocatedSize }

    /// Draws one picture; the caller commits the buffer and shows the texture.
    func draw(_ f: YardFrame, into target: any MTLTexture, with buffer: any MTLCommandBuffer) {
        var s = Self.scene(f)
        let hour = YardHour.all[f.hour]
        if shadowsFor?.hour != f.hour || shadowsFor?.side != f.camera.ease {
            shadowsFor = (f.hour, f.camera.ease)
            shadow(sunMap, s.sun, &s, buffer)
            if hour.lamp > 0 { shadow(lampMap, s.lamp, &s, buffer) }
        }
        if color?.width != target.width || color?.height != target.height {
            color = attachment(Self.format, target)
            depth = attachment(.depth32Float, target)
        }
        let pass = MTLRenderPassDescriptor(), paper = Self.paper(f)
        pass.colorAttachments[0].texture = color
        pass.colorAttachments[0].resolveTexture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(paper.x), green: Double(paper.y), blue: Double(paper.z), alpha: 1)
        pass.depthAttachment.texture = depth
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        guard let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setFrontFacing(.counterClockwise)
        e.setVertexBuffer(vertices, offset: 0, index: 0)
        e.setVertexBytes(&s, length: MemoryLayout<Scene>.stride, index: 1)
        e.setFragmentBytes(&s, length: MemoryLayout<Scene>.stride, index: 1)
        e.setFragmentTexture(textures.all["ao.webp"], index: 1)
        e.setFragmentTexture(sunMap, index: 2)
        e.setFragmentTexture(lampMap, index: 3)
        let first = groups.filter { $0.mode == .solid || $0.mode == .cut }, then = groups.filter { $0.mode != .solid && $0.mode != .cut }
        for g in first + then {
            if g.mode == .glow && hour.lamp == 0 { continue }
            let strip = g.mode == .blend && g.test == 0
            if let pipe = pipes[strip ? "strip" : g.mode == .blend ? "grass" : g.mode.rawValue] { e.setRenderPipelineState(pipe) }
            e.setDepthStencilState(strip || g.mode == .mist || g.mode == .glow ? reads : writes)
            e.setFragmentSamplerState(g.file == "meadow.webp" ? mirror : wrap, index: 0)
            e.setFragmentTexture(textures.all[g.file], index: 0)
            // The mist's sheets lie near to far in the file and are drawn far to near.
            let sheet = g.mode == .mist ? 6 : g.count
            for n in stride(from: g.count - sheet, through: 0, by: -sheet) {
                e.drawPrimitives(type: .triangle, vertexStart: g.first + n, vertexCount: sheet)
            }
        }
        e.endEncoding()
        frames += 1
    }

    private func attachment(_ format: MTLPixelFormat, _ like: any MTLTexture) -> (any MTLTexture)? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: like.width, height: like.height, mipmapped: false)
        d.textureType = .type2DMultisample
        d.sampleCount = 4
        d.usage = .renderTarget
        d.storageMode = .memoryless
        return device.makeTexture(descriptor: d)
    }

    private func shadow(_ map: any MTLTexture, _ matrix: simd_float4x4, _ s: inout Scene, _ buffer: any MTLCommandBuffer) {
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = map
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        guard let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var matrix = matrix
        e.setDepthStencilState(writes)
        e.setVertexBuffer(vertices, offset: 0, index: 0)
        e.setVertexBytes(&s, length: MemoryLayout<Scene>.stride, index: 1)
        e.setVertexBytes(&matrix, length: MemoryLayout<simd_float4x4>.stride, index: 2)
        e.setFragmentSamplerState(wrap, index: 0)
        for g in groups where g.cast {
            e.setRenderPipelineState(g.mode == .cut ? castCut : castSolid)
            e.setFragmentTexture(textures.all[g.file], index: 0)
            e.drawPrimitives(type: .triangle, vertexStart: g.first, vertexCount: g.count)
        }
        e.endEncoding()
    }

    static func scene(_ f: YardFrame) -> Scene {
        let h = YardHour.all[f.hour], c = f.camera, side = c.ease
        let middle = SIMD3<Float>(0, 0, -24), spot = SIMD3<Float>(-2.4, 5.2, -45.8), toward = normalize(SIMD3<Float>(0.6, 0, -26) - spot)
        return Scene(
            eye: c.projection() * c.view,
            sun: box(108, 93, 10, 330) * look(middle + h.sun * 170, middle), lamp: cone(2.1, 1, 60) * look(spot, spot + toward),
            at: SIMD4(c.eye, side), sunDir: SIMD4(h.sun, f.time), sunColor: SIMD4(h.sunColor, f.dark && h.lamp < 1 ? 0.74 : 1),
            sky: SIMD4(h.sky, f.gust), ground: SIMD4(h.ground, h.lamp), fog: SIMD4(h.fog, 0.1 * h.haze),
            more: [0.085 * (0.6 + 0.4 * h.haze), 0, 0, 0], spotAt: SIMD4(spot, 0), spotDir: SIMD4(toward, 0))
    }

    /// The colour past the last mist, as the screen stores it.
    static func paper(_ f: YardFrame) -> SIMD3<Float> {
        let h = YardHour.all[f.hour], night = h.lamp == 1, plain = linear(f.dark ? (night ? 0x0B0F18 : 0x0F131A) : 0xF4F2ED)
        let c = f.dark ? plain : night ? plain + (h.paper - plain) * 0.93 : plain + (h.paper * plain - plain) * 0.6
        func one(_ v: Float) -> Float { v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055 }
        return [one(c.x), one(c.y), one(c.z)]
    }

    private static func look(_ eye: SIMD3<Float>, _ at: SIMD3<Float>) -> simd_float4x4 {
        let z = normalize(eye - at), x = normalize(cross([0, 1, 0], z)), y = cross(z, x), r = simd_float3x3(x, y, z).transpose, t = -(r * eye)
        return simd_float4x4(SIMD4(r.columns.0, 0), SIMD4(r.columns.1, 0), SIMD4(r.columns.2, 0), SIMD4(t, 1))
    }
    private static func box(_ w: Float, _ h: Float, _ n: Float, _ f: Float) -> simd_float4x4 {
        simd_float4x4([1 / w, 0, 0, 0], [0, 1 / h, 0, 0], [0, 0, 1 / (n - f), 0], [0, 0, n / (n - f), 1])
    }
    private static func cone(_ angle: Float, _ n: Float, _ f: Float) -> simd_float4x4 {
        let k = 1 / tan(angle / 2)
        return simd_float4x4([k, 0, 0, 0], [0, k, 0, 0], [0, 0, f / (n - f), -1], [0, 0, f * n / (n - f), 0])
    }
}
