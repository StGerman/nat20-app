import Metal

@MainActor
final class RealityYard {
    init(device: any MTLDevice, model: YardModel) throws {}
    func draw(_ f: YardFrame, into target: any MTLTexture) {}
}
