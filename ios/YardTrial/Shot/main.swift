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
    for (n, at) in [(1, SIMD2<Float>(-46, 50)), (2, [46, 30])] {
        var f = list[n].1
        f.camera.target = at
        f.camera.clampTarget()
        list.append(("trees-\(n)", f))
    }
    var above = list[1].1
    above.camera.side = 0
    above.camera.clampTarget()
    list.append(("above", above))
    return list
}

@MainActor
func run() throws {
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
        buffer.waitUntilCompleted()
        print("metal", name, Int((buffer.gpuEndTime - buffer.gpuStartTime) * 1_000_000), "us", buffer.error.map { "\($0)" } ?? "")
        save(target, folder.appending(path: "metal-\(name).png"))
    }
    let began = ContinuousClock.now, apple = try RealityYard(device: device, model: model)
    print("apple: open", ContinuousClock.now - began)
    d.pixelFormat = MetalYard.format
    for turn in 0..<2 {
        let begun = ContinuousClock.now, small = try MetalYard(device: device, model: model, packed: true)
        print("packed \(turn): open", ContinuousClock.now - begun, "pictures", small.textureBytes / 1_048_576, "MB")
        guard turn == 1, let target = device.makeTexture(descriptor: d), let buffer = small.queue.makeCommandBuffer() else { continue }
        small.draw(try shots()[1].1, into: target, with: buffer)
        buffer.commit()
        buffer.waitUntilCompleted()
        save(target, folder.appending(path: "packed-side-1.png"))
    }
    for format in [MTLPixelFormat.bgra8Unorm_srgb] {
        d.pixelFormat = format
        guard let target = device.makeTexture(descriptor: d) else { throw YardError.metal }
        for (name, frame) in try shots() where format == .bgra8Unorm_srgb || name.contains("side-1") {
            for _ in 0..<2 {
                let wait = DispatchSemaphore(value: 0)
                try apple.draw(frame, into: target, done: { wait.signal() })
                var turns = 0
                while wait.wait(timeout: .now()) == .timedOut && turns < 300 {
                    RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                    turns += 1
                }
                print("apple", name, turns, "waits")
            }
            save(target, folder.appending(path: "apple-\(name)\(format == .bgra8Unorm ? "-plain" : "").png"))
        }
    }
    for way in 1...2 {
        RealityYard.cutting = way
        let other = try RealityYard(device: device, model: model)
        d.pixelFormat = .bgra8Unorm_srgb
        guard let target = device.makeTexture(descriptor: d), let frame = try shots().first(where: { $0.0 == "trees-1" })?.1 else { continue }
        for _ in 0..<2 {
            let wait = DispatchSemaphore(value: 0)
            try other.draw(frame, into: target, done: { wait.signal() })
            var turns = 0
            while wait.wait(timeout: .now()) == .timedOut && turns < 300 { RunLoop.main.run(until: Date().addingTimeInterval(0.01)); turns += 1 }
        }
        save(target, folder.appending(path: "cut-\(way).png"))
    }
}

do { try run() } catch { print("failed:", error); exit(1) }
