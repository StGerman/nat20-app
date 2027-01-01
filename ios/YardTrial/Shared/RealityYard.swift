import CoreGraphics
import Metal
import RealityKit
import simd

/// The yard drawn by RealityKit into our own texture, when asked (design §7).
@MainActor
final class RealityYard {
    private let renderer: RealityRenderer
    private let camera = Entity()
    private let sun = DirectionalLight()
    private var models: [ModelEntity] = []
    private let hours: [TextureResource]
    private var hour: Int?
    /// How much of RealityKit's light makes one of the living page's; found by drawing the same yard both ways.
    static var power: Float = 785
    /// Three ways to cut a tree out, to see which of them cuts its shadow too.
    static var cutting = 0

    init(device: any MTLDevice, model: YardModel, packed: Bool = false) throws {
        guard let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary() else { throw YardError.metal }
        renderer = try RealityRenderer()
        renderer.cameraSettings.isToneMappingEnabled = false
        renderer.cameraSettings.antialiasing = .multisample4X
        let files = Set(model.groups.map(\.file)).subtracting(["mist", "glow"]).union(["ao.webp"])
        let pictures = try YardTextures(device: device, queue: queue, files: files, packed: packed)
        var textures: [String: TextureResource] = [:]
        guard let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else { throw YardError.metal }
        var low: [String: LowLevelTexture] = [:]
        for (name, t) in pictures.all {
            let l = try LowLevelTexture(
                descriptor: .init(
                    pixelFormat: t.pixelFormat, width: t.width, height: t.height, mipmapLevelCount: t.mipmapLevelCount, textureUsage: .shaderRead))
            blit.copy(from: t, to: l.replace(using: buffer))
            low[name] = l
        }
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        for (name, l) in low { textures[name] = try TextureResource(from: l) }
        hours = try YardHour.all.map { try Self.table($0, queue) }

        let mesh = try Self.mesh(model)
        let stand = CustomMaterial.GeometryModifier(named: "yardStand", in: library)
        for (n, g) in model.groups.enumerated() where g.mode != .glow {
            let mist = g.mode == .mist
            var m = try CustomMaterial(
                surfaceShader: .init(named: mist ? "mistSurface" : g.mode == .cut ? "cutSurface" : "yardSurface", in: library), geometryModifier: stand, lightingModel: mist ? .unlit : .lit)
            m.faceCulling = .none
            if let t = textures[g.file] { m.baseColor.texture = .init(t) }
            if let t = textures["ao.webp"] { m.custom.texture = .init(t) }
            m.emissiveColor.texture = .init(hours[1])
            if g.mode != .solid && (g.mode != .cut || Self.cutting == 0) { m.blending = .transparent(opacity: 1.0) }
            if g.mode == .cut { m.opacityThreshold = 0.5 }
            var material: any RealityKit.Material = m
            if g.mode == .cut, Self.cutting == 2, let t = textures[g.file] {
                var plain = PhysicallyBasedMaterial()
                plain.baseColor = .init(tint: .white, texture: .init(t))
                plain.blending = .transparent(opacity: .init(scale: 1, texture: .init(t)))
                plain.opacityThreshold = 0.5
                plain.faceCulling = .none
                material = plain
            }
            let e = ModelEntity(mesh: try Self.part(mesh, model, g), materials: [material])
            let order: Int32 = g.mode == .blend ? (g.test == 0 ? 1 : 2) : mist ? 3 : 0
            if !g.cast { e.components.set(DynamicLightShadowComponent(castsShadow: false)) }
            if order > 0 { e.components.set(ModelSortGroupComponent(group: Self.sorting, order: order)) }
            e.name = "\(n) \(g.file)"
            models.append(e)
            renderer.entities.append(e)
        }
        sun.shadow = .init(shadowProjection: .fixed(zNear: 10, zFar: 330, orthographicScale: 108), depthBias: 1)
        renderer.entities.append(sun)
        renderer.entities.append(camera)
        renderer.activeCamera = camera
    }

    private static let sorting = ModelSortGroup(depthPass: nil)

    func draw(_ f: YardFrame, into target: any MTLTexture, scheduled: (@Sendable () -> Void)? = nil, done: (@Sendable () -> Void)? = nil) throws {
        let h = YardHour.all[f.hour], c = f.camera
        camera.transform = Transform(rotation: simd_quatf(c.turn), translation: c.eye)
        camera.components.set(ProjectiveTransformCameraComponent(projectionMatrix: c.projection(reverse: true)))
        let middle = SIMD3<Float>(0, 0, -24)
        sun.look(at: middle, from: middle + h.sun * 170, relativeTo: nil)
        let top = h.sunColor.max()
        let paint: DirectionalLightComponent.Color? = DirectionalLightComponent.Color(cgColor: Self.color(h.sunColor / top))
        if let paint { sun.light.color = paint }
        sun.light.intensity = top * Self.power
        let p = MetalYard.paper(f)
        renderer.cameraSettings.colorBackground = .color(CGColor(srgbRed: CGFloat(p.x), green: CGFloat(p.y), blue: CGFloat(p.z), alpha: 1))
        for e in models {
            guard var m = e.model?.materials.first as? CustomMaterial else { continue }
            m.custom.value = [f.time, f.gust, c.ease, f.dark && h.lamp < 1 ? 0.74 : 1]
            if hour != f.hour { m.emissiveColor.texture = .init(hours[f.hour]) }
            e.model?.materials = [m]
        }
        hour = f.hour
        let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: target))
        try renderer.updateAndRender(deltaTime: 0, cameraOutput: output, whenScheduled: { _ in scheduled?() }, onComplete: { _ in done?() })
    }

    private static func color(_ v: SIMD3<Float>) -> CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.linearSRGB)!, components: [CGFloat(v.x), CGFloat(v.y), CGFloat(v.z), 1])!
    }

    /// The hour's colours as four points of a picture.
    private static func table(_ h: YardHour, _ queue: any MTLCommandQueue) throws -> TextureResource {
        let l = try LowLevelTexture(descriptor: .init(pixelFormat: .rgba32Float, width: 4, height: 1, textureUsage: .shaderRead))
        var v: [SIMD4<Float>] = [SIMD4(h.sky, 0), SIMD4(h.ground, 0), SIMD4(h.fog, 0.1 * h.haze), [0.085 * (0.6 + 0.4 * h.haze), h.lamp, 0, 0]]
        guard let from = queue.device.makeBuffer(bytes: &v, length: 64), let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder()
        else { throw YardError.metal }
        blit.copy(
            from: from, sourceOffset: 0, sourceBytesPerRow: 64, sourceBytesPerImage: 64, sourceSize: MTLSize(width: 4, height: 1, depth: 1),
            to: l.replace(using: buffer), destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        return try TextureResource(from: l)
    }

    private static func mesh(_ model: YardModel) throws -> [UInt8] { [UInt8](model.vertices) }

    private static func part(_ bytes: [UInt8], _ model: YardModel, _ g: YardGroup) throws -> MeshResource {
        let s = YardModel.stride
        let l = try LowLevelMesh(
            descriptor: .init(
                vertexCapacity: g.count,
                vertexAttributes: [
                    .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
                    .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .uv1, format: .float2, offset: 32),
                ], vertexLayouts: [.init(bufferIndex: 0, bufferStride: s)], indexCapacity: g.count))
        l.withUnsafeMutableBytes(bufferIndex: 0) { raw in bytes[g.first * s..<(g.first + g.count) * s].withUnsafeBytes { raw.copyMemory(from: $0) } }
        // The mist's sheets lie near to far in the file and are drawn far to near.
        l.withUnsafeMutableIndices { raw in
            let i = raw.bindMemory(to: UInt32.self)
            for n in 0..<g.count { i[n] = UInt32(g.mode == .mist ? (g.count / 6 - 1 - n / 6) * 6 + n % 6 : n) }
        }
        l.parts.replaceAll([.init(indexCount: g.count, bounds: .init(min: [-300, -5, -340], max: [300, 60, 200]))])
        return try MeshResource(from: l)
    }
}
