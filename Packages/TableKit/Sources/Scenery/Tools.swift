#if canImport(Metal)
    import Foundation
    import Metal

    /// What every place is drawn with: the shaders, the ways of blending and the samplers. Made once.
    @MainActor
    final class Tools {
        let device: any MTLDevice
        let queue: any MTLCommandQueue
        let castSolid: any MTLRenderPipelineState
        let castCut: any MTLRenderPipelineState
        let writes: any MTLDepthStencilState
        let reads: any MTLDepthStencilState
        let wrap: any MTLSamplerState
        let mirror: any MTLSamplerState
        private let solid: any MTLRenderPipelineState
        private let cut: any MTLRenderPipelineState
        private let strip: any MTLRenderPipelineState
        private let grass: any MTLRenderPipelineState
        private let mist: any MTLRenderPipelineState

        /// The size of the shadow map, in points across.
        private static let shadow = 2048
        private static let samples = 4

        init() throws {
            guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw PainterFailure.noMetal }
            (self.device, self.queue) = (device, queue)
            let library = try Self.library(device)
            func pipe(_ way: Way) throws -> any MTLRenderPipelineState { try Self.pipe(way, device, library) }
            solid = try pipe(Way())
            cut = try pipe(Way(cut: 0.5, sharp: true))
            strip = try pipe(Way(blends: true))
            grass = try pipe(Way(cut: 0.2, blends: true))
            mist = try pipe(Way(shader: "mistFragment", blends: true))
            castSolid = try Self.cast(nil, device, library)
            castCut = try Self.cast("castFragment", device, library)
            (writes, reads) = try (Self.depth(true, device), Self.depth(false, device))
            (wrap, mirror) = try (Self.sampler(.repeat, device), Self.sampler(.mirrorRepeat, device))
        }

        /// Fading things let through what is behind them, a cut picture with its clear parts still cut away.
        func pipe(_ mode: Piece.Mode, fading: Bool) -> any MTLRenderPipelineState {
            switch mode {
            case .solid: fading ? strip : solid
            case .cut: fading ? grass : cut
            case .strip: strip
            case .grass: grass
            case .mist: mist
            }
        }

        // MARK: Shaders

        /// The shaders as CI compiled them (ci/build-shaders.sh), one library for each system.
        private static func library(_ device: any MTLDevice) throws -> any MTLLibrary {
            #if targetEnvironment(simulator)
                let name = "Scenery-iphonesimulator"
            #elseif os(iOS)
                let name = "Scenery-iphoneos"
            #else
                let name = "Scenery-macosx"
            #endif
            guard let file = Bundle.module.url(forResource: name, withExtension: "metallib", subdirectory: "Shaders") else {
                throw PainterFailure.noShaders
            }
            return try device.makeLibrary(URL: file)
        }

        /// One way of drawing: its shader, from how clear a part is cut away, whether the edge of the cut is
        /// smoothed, and whether it blends with what is behind.
        private struct Way {
            var shader = "sceneryFragment"
            var cut: Float = 0
            var sharp = false
            var blends = false
        }

        private static func pipe(_ way: Way, _ device: any MTLDevice, _ library: any MTLLibrary) throws -> any MTLRenderPipelineState {
            let (pipe, values) = (MTLRenderPipelineDescriptor(), MTLFunctionConstantValues())
            var (cut, sharp) = (way.cut, way.sharp)
            values.setConstantValue(&cut, type: .float, index: 0)
            values.setConstantValue(&sharp, type: .bool, index: 1)
            pipe.vertexFunction = library.makeFunction(name: "sceneryVertex")
            pipe.fragmentFunction = try library.makeFunction(name: way.shader, constantValues: values)
            pipe.rasterSampleCount = samples
            pipe.depthAttachmentPixelFormat = .depth32Float
            pipe.isAlphaToCoverageEnabled = way.sharp
            let color = pipe.colorAttachments[0]
            color?.pixelFormat = Painter.format
            color?.isBlendingEnabled = way.blends
            color?.sourceRGBBlendFactor = .sourceAlpha
            color?.destinationRGBBlendFactor = .oneMinusSourceAlpha
            color?.sourceAlphaBlendFactor = .zero
            color?.destinationAlphaBlendFactor = .one
            return try device.makeRenderPipelineState(descriptor: pipe)
        }

        private static func cast(
            _ fragment: String?, _ device: any MTLDevice, _ library: any MTLLibrary
        ) throws -> any MTLRenderPipelineState {
            let pipe = MTLRenderPipelineDescriptor()
            pipe.vertexFunction = library.makeFunction(name: "castVertex")
            pipe.fragmentFunction = fragment.flatMap { library.makeFunction(name: $0) }
            pipe.depthAttachmentPixelFormat = .depth16Unorm
            return try device.makeRenderPipelineState(descriptor: pipe)
        }

        private static func depth(_ writes: Bool, _ device: any MTLDevice) throws -> any MTLDepthStencilState {
            let depth = MTLDepthStencilDescriptor()
            depth.depthCompareFunction = .lessEqual
            depth.isDepthWriteEnabled = writes
            guard let state = device.makeDepthStencilState(descriptor: depth) else { throw PainterFailure.noMetal }
            return state
        }

        private static func sampler(_ mode: MTLSamplerAddressMode, _ device: any MTLDevice) throws -> any MTLSamplerState {
            let sampler = MTLSamplerDescriptor()
            (sampler.minFilter, sampler.magFilter, sampler.mipFilter) = (.linear, .linear, .linear)
            sampler.maxAnisotropy = 8
            (sampler.sAddressMode, sampler.tAddressMode) = (mode, mode)
            guard let state = device.makeSamplerState(descriptor: sampler) else { throw PainterFailure.noMetal }
            return state
        }

        // MARK: Sheets

        func shadowMap() throws -> any MTLTexture {
            let size = Self.shadow
            let map = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth16Unorm, width: size, height: size, mipmapped: false)
            map.usage = [.renderTarget, .shaderRead]
            map.storageMode = .private
            guard let texture = device.makeTexture(descriptor: map) else { throw PainterFailure.noMetal }
            return texture
        }

        func sheet(_ shade: FootShade) throws -> any MTLTexture {
            let sheet = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .r8Unorm, width: shade.width, height: shade.height, mipmapped: false)
            guard let texture = device.makeTexture(descriptor: sheet) else { throw PainterFailure.noMetal }
            texture.replace(
                region: MTLRegionMake2D(0, 0, shade.width, shade.height), mipmapLevel: 0, withBytes: shade.values, bytesPerRow: shade.width)
            return texture
        }

        /// What a picture is drawn in before its edges are smoothed; it never leaves the chip.
        func attachment(_ format: MTLPixelFormat, _ like: any MTLTexture) -> (any MTLTexture)? {
            let sheet = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: format, width: like.width, height: like.height, mipmapped: false)
            sheet.textureType = .type2DMultisample
            sheet.sampleCount = Self.samples
            sheet.usage = .renderTarget
            sheet.storageMode = .memoryless
            return device.makeTexture(descriptor: sheet)
        }
    }
#endif
