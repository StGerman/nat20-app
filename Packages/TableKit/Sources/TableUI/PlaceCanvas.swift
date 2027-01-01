import Metal
import QuartzCore
import Scenery
import SwiftUI

/// A place's picture under the tokens. It is drawn when the page hands it another moment and at no other time
/// (rule W8), in the same step as the tokens over it, so that the two never part.
struct PlaceCanvas {
    let painter: Painter
    let moment: Moment
}

/// The layer a picture is drawn on, and the moment it shows.
@MainActor
final class PlaceSheet {
    let layer = CAMetalLayer()
    private var shown: (moment: Moment, painter: ObjectIdentifier, size: CGSize)?

    init() {
        layer.pixelFormat = Painter.format
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = true
        layer.presentsWithTransaction = true
    }

    func show(_ canvas: PlaceCanvas, scale: CGFloat) {
        let (moment, painter) = (canvas.moment, canvas.painter)
        let size = CGSize(width: (moment.eye.page.width * scale).rounded(), height: (moment.eye.page.height * scale).rounded())
        guard size.width > 0, size.height > 0 else { return }
        if let shown, shown.moment == moment, shown.painter == ObjectIdentifier(painter), shown.size == size { return }
        layer.device = painter.device
        if layer.drawableSize != size { layer.drawableSize = size }
        guard let drawable = layer.nextDrawable(), let buffer = painter.queue.makeCommandBuffer() else { return }
        painter.draw(moment, into: drawable.texture, with: buffer)
        buffer.commit()
        buffer.waitUntilScheduled()
        drawable.present()
        shown = (moment, ObjectIdentifier(painter), size)
    }
}

#if os(iOS)
    extension PlaceCanvas: UIViewRepresentable {
        func makeUIView(context: Context) -> Page { Page() }

        func updateUIView(_ page: Page, context: Context) { page.sheet.show(self, scale: context.environment.displayScale) }

        final class Page: UIView {
            let sheet = PlaceSheet()

            init() {
                super.init(frame: .zero)
                isUserInteractionEnabled = false
                layer.addSublayer(sheet.layer)
            }

            @available(*, unavailable) required init?(coder: NSCoder) { nil }

            override func layoutSubviews() {
                super.layoutSubviews()
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                sheet.layer.frame = bounds
                CATransaction.commit()
            }
        }
    }
#else
    extension PlaceCanvas: NSViewRepresentable {
        func makeNSView(context: Context) -> Page { Page() }

        func updateNSView(_ page: Page, context: Context) { page.sheet.show(self, scale: context.environment.displayScale) }

        final class Page: NSView {
            let sheet = PlaceSheet()

            init() {
                super.init(frame: .zero)
                wantsLayer = true
                layer?.addSublayer(sheet.layer)
            }

            @available(*, unavailable) required init?(coder: NSCoder) { nil }

            override func layout() {
                super.layout()
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                sheet.layer.frame = bounds
                CATransaction.commit()
            }
        }
    }
#endif
