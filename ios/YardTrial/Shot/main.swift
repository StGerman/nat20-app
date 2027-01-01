import CoreGraphics
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers

// Draws the yard to pictures on a Mac: YardShot <folder>. Prints how long each picture took.
@MainActor
func save(_ t: any MTLTexture, _ url: URL) {
    var data = [UInt8](repeating: 0, count: t.width * t.height * 4)
    t.getBytes(&data, bytesPerRow: t.width * 4, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0)
    let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(data) as CFData),
        let image = CGImage(
            width: t.width, height: t.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: t.width * 4, space: space, bitmapInfo: info,
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
        let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(out, image, nil)
    CGImageDestinationFinalize(out)
}

@MainActor
func shots() throws -> [(String, YardFrame)] {
    var list: [(String, YardFrame)] = []
    for (n, h) in YardHour.all.enumerated() {
        var f = YardFrame()
        f.hour = n
        f.camera.target = [23.5, 24]
        f.camera.clampTarget()
        list.append(("side-\(n)-\(h.name)", f))
    }
    var above = list[1].1
    above.camera.side = 0
    above.camera.clampTarget()
    list.append(("above", above))
    return list
}

@MainActor
func run() async throws {
    let folder = URL(filePath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "shots")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    guard let device = MTLCreateSystemDefaultDevice() else { throw YardError.metal }
    print("device", device.name)
    let start = ContinuousClock.now, model = try YardModel(), metal = try MetalYard(device: device, model: model)
    print("metal: open", ContinuousClock.now - start, "pictures", metal.textureBytes / 1_048_576, "MB")
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: MetalYard.format, width: 786, height: 1704, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]
    d.storageMode = .shared
    guard let target = device.makeTexture(descriptor: d) else { throw YardError.metal }
    for (name, frame) in try shots() {
        guard let buffer = metal.queue.makeCommandBuffer() else { continue }
        metal.draw(frame, into: target, with: buffer)
        buffer.commit()
        await buffer.completed()
        print("metal", name, Int((buffer.gpuEndTime - buffer.gpuStartTime) * 1_000_000), "us", buffer.error.map { "\($0)" } ?? "")
        save(target, folder.appending(path: "metal-\(name).png"))
    }
}

do { try await run() } catch { print("failed:", error); exit(1) }
