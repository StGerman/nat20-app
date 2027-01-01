import Accelerate
import CoreGraphics
import ImageIO
import Metal

/// The painted sides, decoded with their colour kept where they are see-through, each with its smaller copies.
final class YardTextures {
    private(set) var all: [String: any MTLTexture] = [:]
    private(set) var bytes = 0

    init(device: any MTLDevice, queue: any MTLCommandQueue, files: Set<String>, packed: Bool) throws {
        if packed, try unpack(device, files) { return }
        guard let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else { throw YardError.metal }
        for file in files {
            let image = try Self.pixels(file)
            let d = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: file == "ao.webp" ? .rgba8Unorm : .rgba8Unorm_srgb, width: image.width, height: image.height, mipmapped: true)
            d.storageMode = .shared
            guard let t = device.makeTexture(descriptor: d) else { throw YardError.metal }
            image.data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                t.replace(region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0, withBytes: base, bytesPerRow: image.width * 4)
            }
            blit.generateMipmaps(for: t)
            all[file] = t
            bytes += t.allocatedSize
        }
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if packed {
            for (file, t) in all { try Self.pack(t).write(to: Self.kept(file)) }
            _ = try unpack(device, files)
        }
    }

    // MARK: Packed pictures: one byte a point in place of four, made once and kept

    private static func kept(_ file: String) -> URL { URL.cachesDirectory.appending(path: "yard-\(file).astc") }
    static func forget(_ files: [String]) { for f in files { try? FileManager.default.removeItem(at: kept(f)) } }

    /// Every size of the picture as the system's own ASTC file, 4 by 4, one after another.
    private static func pack(_ t: any MTLTexture) throws -> Data {
        var out = Data()
        for level in 0..<t.mipmapLevelCount {
            let w = max(1, t.width >> level), h = max(1, t.height >> level)
            if min(w, h) < 4 { break }
            var raw = Data(count: w * h * 4)
            // The system writes these files from the bottom row up.
            raw.withUnsafeMutableBytes {
                guard let b = $0.baseAddress else { return }
                for y in 0..<h { t.getBytes(b + (h - 1 - y) * w * 4, bytesPerRow: w * 4, from: MTLRegionMake2D(0, y, w, 1), mipmapLevel: level) }
            }
            let one = NSMutableData()
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: raw as CFData),
                let image = CGImage(
                    width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider, decode: nil, shouldInterpolate: false,
                    intent: .defaultIntent),
                let to = CGImageDestinationCreateWithData(one, "org.khronos.astc" as CFString, 1, nil)
            else { throw YardError.picture("astc") }
            CGImageDestinationAddImage(to, image, [kCGImagePropertyASTCBlockSize: 0x44] as CFDictionary)
            guard CGImageDestinationFinalize(to) else { throw YardError.picture("astc") }
            out.append(one as Data)
        }
        return out
    }

    private func unpack(_ device: any MTLDevice, _ files: Set<String>) throws -> Bool {
        guard files.allSatisfy({ FileManager.default.fileExists(atPath: Self.kept($0).path()) }) else { return false }
        all = [:]
        bytes = 0
        for file in files {
            let data = try Data(contentsOf: Self.kept(file), options: .alwaysMapped)
            var at = 0, levels: [(at: Int, w: Int, h: Int)] = []
            while at + 16 <= data.count {
                let b = [UInt8](data[at..<at + 16]), w = Int(b[7]) | Int(b[8]) << 8, h = Int(b[10]) | Int(b[11]) << 8
                guard b[0] == 0x13, b[4] == 4, b[5] == 4, w > 0 else { throw YardError.picture("header \(b)") }
                levels.append((at + 16, w, h))
                at += 16 + (w + 3) / 4 * ((h + 3) / 4) * 16
            }
            guard let big = levels.first else { throw YardError.picture(file) }
            let d = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: file == "ao.webp" ? .astc_4x4_ldr : .astc_4x4_srgb, width: big.w, height: big.h, mipmapped: false)
            d.mipmapLevelCount = levels.count
            d.storageMode = .shared
            guard let t = device.makeTexture(descriptor: d) else { throw YardError.metal }
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                for (n, l) in levels.enumerated() {
                    t.replace(region: MTLRegionMake2D(0, 0, l.w, l.h), mipmapLevel: n, withBytes: base + l.at, bytesPerRow: (l.w + 3) / 4 * 16)
                }
            }
            all[file] = t
            bytes += t.allocatedSize
        }
        return true
    }

    static func pixels(_ file: String) throws -> (data: Data, width: Int, height: Int) {
        guard let source = CGImageSourceCreateWithURL(YardModel.asset(file) as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil), let space = CGColorSpace(name: CGColorSpace.sRGB),
            let format = vImage_CGImageFormat(
                bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue))
        else { throw YardError.picture(file) }
        var buffer = try vImage_Buffer(cgImage: image, format: format)
        defer { buffer.free() }
        var data = Data(capacity: image.width * image.height * 4)
        for y in 0..<image.height { data.append(Data(bytes: buffer.data + y * buffer.rowBytes, count: image.width * 4)) }
        return (data, image.width, image.height)
    }
}

enum YardError: Error { case metal, picture(String) }
