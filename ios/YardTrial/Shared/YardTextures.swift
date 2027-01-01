import Accelerate
import CoreGraphics
import ImageIO
import Metal

/// The painted sides, decoded with their colour kept where they are see-through, each with its smaller copies.
final class YardTextures {
    private(set) var all: [String: any MTLTexture] = [:]
    private(set) var bytes = 0

    init(device: any MTLDevice, queue: any MTLCommandQueue, files: Set<String>) throws {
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
