import Metal
import QuartzCore
import SwiftUI

/// The still picture under the tokens. It is presented inside SwiftUI's own transaction, so a token and its ground move in one step.
final class YardLayerView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer? { layer as? CAMetalLayer }
    private let device = MTLCreateSystemDefaultDevice()
    private var own: MetalYard?
    private var apple: RealityYard?
    private var shown: YardFrame?
    private var maker: Maker?
    private(set) var frames = 0
    private(set) var opened: Double = 0
    var gpu: [Double] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        metal?.device = device
        metal?.pixelFormat = MetalYard.format
        metal?.presentsWithTransaction = true
        metal?.framebufferOnly = false
        isOpaque = true
    }
    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    func close() {
        own = nil
        apple = nil
        maker = nil
        shown = nil
    }

    func open(_ m: Maker, packed: Bool = true) {
        guard m != maker, let device else { return }
        close()
        maker = m
        metal?.pixelFormat = m == .apple ? .bgra8Unorm_srgb : MetalYard.format
        let begun = CACurrentMediaTime()
        do {
            let model = try YardModel()
            switch m {
            case .own: own = try MetalYard(device: device, model: model, packed: packed)
            case .apple: apple = try RealityYard(device: device, model: model, packed: packed)
            }
        } catch { print("open failed:", error) }
        opened = CACurrentMediaTime() - begun
    }

    func show(_ f: YardFrame) {
        guard f != shown, maker != nil, bounds.width > 0, let metal else { return }
        metal.contentsScale = window?.screen.scale ?? 3
        let size = CGSize(width: bounds.width * metal.contentsScale, height: bounds.height * metal.contentsScale)
        if metal.drawableSize != size { metal.drawableSize = size }
        guard let drawable = metal.nextDrawable() else { return }
        shown = f
        frames += 1
        if let own, let buffer = own.queue.makeCommandBuffer() {
            own.draw(f, into: drawable.texture, with: buffer)
            buffer.addCompletedHandler { [weak self] b in
                let t = b.gpuEndTime - b.gpuStartTime
                Task { @MainActor in self?.gpu.append(t) }
            }
            buffer.commit()
            buffer.waitUntilScheduled()
            drawable.present()
        } else if let apple {
            let wait = DispatchSemaphore(value: 0)
            do { try apple.draw(f, into: drawable.texture, scheduled: { wait.signal() }) } catch { print("draw failed:", error) }
            if wait.wait(timeout: .now() + 0.1) == .timedOut { late += 1 }
            drawable.present()
        }
    }
    /// How often RealityKit had not handed its picture over in a tenth of a second.
    private(set) var late = 0
}

struct YardCanvas: UIViewRepresentable {
    let trial: Trial
    let view: YardLayerView
    func makeUIView(context: Context) -> YardLayerView { view }
    func updateUIView(_ v: YardLayerView, context: Context) {
        let frame = trial.frame, maker = trial.maker
        if !trial.measuring { v.open(maker) }
        v.show(frame)
    }
}
