#if canImport(Metal)
    import Accelerate
    import CoreGraphics
    import CryptoKit
    import Foundation
    import ImageIO
    import Metal

    /// Pictures as the graphics chip reads them without unpacking (ASTC, one byte a point in place of four),
    /// made once from each picture and kept beside the app's other copies.
<<<<<<< HEAD
    struct Packing {
=======
    struct Packing: Sendable {
>>>>>>> app/rooms-in-their-own-dark
        let device: any MTLDevice
        let queue: any MTLCommandQueue
        /// Where the packed copies lie; the system may clear it, and they are made again.
        var folder = URL.cachesDirectory.appending(path: "scenery", directoryHint: .isDirectory)

        /// The picture in `data` on the chip, with its smaller copies. Takes a while the first time. A simulator has
        /// no such chip and would only be slow, so there the picture stays unpacked.
        func texture(_ data: Data) throws -> any MTLTexture {
            #if targetEnvironment(simulator)
                return try plain(data)
            #else
                return try kept(data)
            #endif
        }

        private func kept(_ data: Data) throws -> any MTLTexture {
            let kept = folder.appending(path: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() + ".astc")
            if let packed = try? Data(contentsOf: kept, options: .alwaysMapped), let texture = try? unpack(packed) { return texture }
            let plain = try self.plain(data)
            guard let packed = try? pack(plain), let texture = try? unpack(packed) else { return plain }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? packed.write(to: kept, options: .atomic)
            return texture
        }

        // MARK: Plain

        /// Decoded with the colour kept where the picture is clear, so that no dark line shows round a leaf.
        private func plain(_ data: Data) throws -> any MTLTexture {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
                let space = CGColorSpace(name: CGColorSpace.sRGB),
                let format = vImage_CGImageFormat(
                    bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: space,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue))
            else { throw PainterFailure.picture("decode") }
            let pixels = try vImage_Buffer(cgImage: image, format: format)
            defer { pixels.free() }
            let sheet = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm_srgb, width: image.width, height: image.height, mipmapped: true)
            sheet.storageMode = .shared
            guard let texture = device.makeTexture(descriptor: sheet), let buffer = queue.makeCommandBuffer(),
                let blit = buffer.makeBlitCommandEncoder()
            else { throw PainterFailure.noMetal }
            texture.replace(
                region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0, withBytes: pixels.data,
                bytesPerRow: pixels.rowBytes)
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
            buffer.commit()
            buffer.waitUntilCompleted()
            return texture
        }

        // MARK: Packed

        /// Every size of the picture as the system's own ASTC file, 4 by 4, one after another.
        private func pack(_ texture: any MTLTexture) throws -> Data {
            try (0..<texture.mipmapLevelCount).reduce(into: Data()) { out, level in
                let (width, height) = (max(1, texture.width >> level), max(1, texture.height >> level))
                guard min(width, height) >= 4 else { return }
                let file = NSMutableData()
                guard let image = Self.image(texture, level, width, height),
                    let end = CGImageDestinationCreateWithData(file, "org.khronos.astc" as CFString, 1, nil)
                else { throw PainterFailure.picture("pack") }
                CGImageDestinationAddImage(end, image, [kCGImagePropertyASTCBlockSize: 0x44] as CFDictionary)
                guard CGImageDestinationFinalize(end) else { throw PainterFailure.picture("pack") }
                out.append(file as Data)
            }
        }

        /// One size of a picture, its bottom row first, as the system writes these files.
        private static func image(_ texture: any MTLTexture, _ level: Int, _ width: Int, _ height: Int) -> CGImage? {
            let stride = width * 4
            var (rows, raw) = (Data(count: stride * height), Data(count: stride * height))
            rows.withUnsafeMutableBytes { rows in
                raw.withUnsafeMutableBytes { raw in
                    guard let from = rows.baseAddress, let to = raw.baseAddress else { return }
                    texture.getBytes(from, bytesPerRow: stride, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: level)
                    for row in 0..<height { (to + (height - 1 - row) * stride).copyMemory(from: from + row * stride, byteCount: stride) }
                }
            }
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: raw as CFData) else { return nil }
            return CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider, decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent)
        }

        /// The chip's texture from a packed file.
        private func unpack(_ data: Data) throws -> any MTLTexture {
            let levels = try PackedLevel.read(data)
            guard let largest = levels.first else { throw PainterFailure.picture("unpack") }
            let sheet = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .astc_4x4_srgb, width: largest.width, height: largest.height, mipmapped: false)
            sheet.mipmapLevelCount = levels.count
            sheet.storageMode = .shared
            guard device.supportsFamily(.apple2), let texture = device.makeTexture(descriptor: sheet) else { throw PainterFailure.noMetal }
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                for (index, level) in levels.enumerated() {
                    texture.replace(
                        region: MTLRegionMake2D(0, 0, level.width, level.height), mipmapLevel: index, withBytes: base + level.start,
                        bytesPerRow: (level.width + 3) / 4 * 16)
                }
            }
            return texture
        }
    }

    /// One size of a packed picture: where its blocks begin in the file.
    private struct PackedLevel {
        let start: Int
        let width: Int
        let height: Int

        /// The sizes in a file, each behind the sixteen bytes of its own header.
        static func read(_ data: Data) throws -> [PackedLevel] {
            var (at, levels) = (data.startIndex, [PackedLevel]())
            while at + 16 <= data.endIndex {
                let head = [UInt8](data[at..<at + 16])
                let (width, height) = (Int(head[7]) | Int(head[8]) << 8, Int(head[10]) | Int(head[11]) << 8)
                guard head[0] == 0x13, head[4] == 4, head[5] == 4, width > 0, height > 0 else { throw PainterFailure.picture("header") }
                levels.append(PackedLevel(start: at - data.startIndex + 16, width: width, height: height))
                at += 16 + (width + 3) / 4 * ((height + 3) / 4) * 16
            }
            guard at == data.endIndex else { throw PainterFailure.picture("cut short") }
            return levels
        }
    }
#endif
