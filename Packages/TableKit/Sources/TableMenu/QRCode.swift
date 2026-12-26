#if os(macOS)
    import AppKit
    import CoreImage
    import CoreText
    import ImageIO
    import TableUI

    /// The code the iPhone scans (design §3.4): Core Image's QR of the link as the server gives it, drawn
    /// round. The dots are ink on light paper whatever the theme; the hero at the human's seat looks out
    /// of the middle, or an F while there is no hero.
    public enum QRCode {
        /// `doodle` is the hero's drawn head, a square with a transparent ground.
        public static func image(_ link: String, doodle: CGImage? = nil, pixels: Int = 1200) -> CGImage? {
            guard let modules = Modules(link),
                let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            RoundDrawing(modules: modules, context: context, pixels: CGFloat(pixels)).draw(doodle)
            return context.makeImage()
        }

        /// The same code as a PNG, for Claude's `open_table` and `table_code`.
        public static func png(_ link: String, doodle: CGImage? = nil) -> Data? {
            guard let image = image(link, doodle: doodle, pixels: 1000) else { return nil }
            return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        }

        /// A picture's bytes as an image: a face's JPEG, a doodle's WebP.
        static func picture(_ data: Data) -> CGImage? {
            CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        }
    }

    /// The code's dark and light squares. Error correction H, which reads with nearly a third of the code
    /// gone: the picture in the middle covers about a sixth.
    struct Modules {
        let side: Int
        private let dark: [Bool]

        init?(_ link: String) {
            guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
            filter.setValue(Data(link.utf8), forKey: "inputMessage")
            filter.setValue("H", forKey: "inputCorrectionLevel")
            guard let code = filter.outputImage else { return nil }
            let (width, height) = (Int(code.extent.width), Int(code.extent.height))
            var pixels = [UInt8](repeating: 255, count: width * height * 4)
            CIContext(options: [.useSoftwareRenderer: true, .workingColorSpace: NSNull()]).render(
                code, toBitmap: &pixels, rowBytes: width * 4, bounds: code.extent, format: .RGBA8, colorSpace: nil)
            // Core Image leaves a light rim around the squares: the first dark one is the corner's.
            let inked = (0..<width * height).filter { pixels[$0 * 4] < 128 }
            guard let top = inked.first.map({ $0 / width }), let bottom = inked.last.map({ $0 / width }) else { return nil }
            let left = inked.map { $0 % width }.min() ?? 0
            side = bottom - top + 1
            let square = side
            dark = (0..<square * square).map { place in
                pixels[((top + place / square) * width + left + place % square) * 4] < 128
            }
        }

        func isDark(_ x: Int, _ y: Int) -> Bool { dark[y * side + x] }

        /// Whether a square belongs to one of the three eyes, which are drawn whole.
        func isEye(_ x: Int, _ y: Int) -> Bool {
            let (far, near) = (side - 7, 7)
            return (x < near && y < near) || (x >= far && y < near) || (x < near && y >= far)
        }
    }

    /// The round code in the code's own squares, x to the right and y down from its top left corner.
    private struct RoundDrawing {
        private static let ink = CGColor(srgbRed: 0x13 / 255, green: 0x18 / 255, blue: 0x20 / 255, alpha: 1)
        private static let accent = CGColor(srgbRed: 0xB0 / 255, green: 0x44 / 255, blue: 0x0F / 255, alpha: 1)
        private static let paper = CGColor(srgbRed: 0xFB / 255, green: 0xFA / 255, blue: 0xF7 / 255, alpha: 1)
        private static let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        private static let dot: CGFloat = 0.44
        /// The light paper between the outermost dots and the rim.
        private static let margin: CGFloat = 3.2

        let modules: Modules
        let context: CGContext
        let pixels: CGFloat

        private var side: CGFloat { CGFloat(modules.side) }
        private var centre: CGPoint { CGPoint(x: side / 2, y: side / 2) }
        /// The circle through the code's corners.
        private var reach: CGFloat { side / 2 * 2.0.squareRoot() + 0.6 }

        func draw(_ doodle: CGImage?) {
            let across = 2 * (reach + Self.margin)
            context.interpolationQuality = .high
            context.translateBy(x: pixels / 2, y: pixels / 2)
            context.scaleBy(x: pixels / across, y: -pixels / across)
            context.translateBy(x: -centre.x, y: -centre.y)
            disc(reach + Self.margin - 0.3, fill: Self.paper, rim: 0.55)
            let radius = side * (doodle == nil ? 0.19 : 0.215)
            code(hole: radius + 0.9)
            filling()
            for corner in [CGPoint.zero, CGPoint(x: side - 7, y: 0), CGPoint(x: 0, y: side - 7)] { eye(corner) }
            if let doodle { head(doodle, radius) } else { letter(radius) }
        }

        private func circle(_ radius: CGFloat) -> CGRect {
            CGRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
        }

        private func disc(_ radius: CGFloat, fill: CGColor, rim: CGFloat) {
            context.setFillColor(fill)
            context.fillEllipse(in: circle(radius))
            context.setStrokeColor(Self.accent)
            context.setLineWidth(rim)
            context.strokeEllipse(in: circle(radius))
        }

        /// How far the middle of a square is from the middle of the code.
        private func distance(_ x: Int, _ y: Int) -> CGFloat {
            hypot(CGFloat(x) + 0.5 - centre.x, CGFloat(y) + 0.5 - centre.y)
        }

        private func dot(_ x: Int, _ y: Int) {
            let inset = 0.5 - Self.dot
            context.addEllipse(in: CGRect(x: CGFloat(x), y: CGFloat(y), width: 1, height: 1).insetBy(dx: inset, dy: inset))
        }

        private func code(hole: CGFloat) {
            for y in 0..<modules.side {
                for x in 0..<modules.side where modules.isDark(x, y) && !modules.isEye(x, y) && distance(x, y) >= hole { dot(x, y) }
            }
            context.setFillColor(Self.ink)
            context.fillPath()
        }

        /// The dots that make the square a circle: they say nothing, stand one square off the code, and
        /// are the same every time.
        private func filling() {
            var chance = Chance()
            let (from, to) = (-modules.side / 4, modules.side + modules.side / 4)
            for y in from..<to {
                for x in from..<to {
                    let off = max(-x - 1, x - modules.side, -y - 1, y - modules.side)
                    if off >= 1, distance(x, y) < reach - 0.2, chance.next() { dot(x, y) }
                }
            }
            context.setFillColor(Self.ink)
            context.fillPath()
        }

        private func eye(_ corner: CGPoint) {
            let whole = CGRect(origin: corner, size: CGSize(width: 7, height: 7))
            context.addPath(CGPath(roundedRect: whole, cornerWidth: 2.3, cornerHeight: 2.3, transform: nil))
            context.addPath(CGPath(roundedRect: whole.insetBy(dx: 1, dy: 1), cornerWidth: 1.45, cornerHeight: 1.45, transform: nil))
            context.setFillColor(Self.ink)
            context.fillPath(using: .evenOdd)
            context.addPath(CGPath(roundedRect: whole.insetBy(dx: 2, dy: 2), cornerWidth: 1.05, cornerHeight: 1.05, transform: nil))
            context.setFillColor(Self.accent)
            context.fillPath()
        }

        private func head(_ doodle: CGImage, _ radius: CGFloat) {
            context.setFillColor(Self.white)
            context.fillEllipse(in: circle(radius))
            upright {
                context.addEllipse(in: circle(radius))
                context.clip()
                context.draw(doodle, in: circle(radius))
            }
            context.setStrokeColor(Self.accent)
            context.setLineWidth(0.7)
            context.strokeEllipse(in: circle(radius))
        }

        /// The app's keycap mark: a white F and the bump under it.
        private func letter(_ radius: CGFloat) {
            context.setFillColor(Self.accent)
            context.fillEllipse(in: circle(radius))
            let unit = radius / 10
            let words = NSAttributedString(
                string: "F", attributes: [.font: Typeface.literataBold(14.5 * unit), .foregroundColor: Self.white])
            let line = CTLineCreateWithAttributedString(words)
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            upright {
                context.textPosition = CGPoint(x: centre.x - width / 2, y: centre.y - 4.1 * unit)
                CTLineDraw(line, context)
            }
            let bump = CGRect(x: centre.x - 3.6 * unit, y: centre.y + 5.7 * unit, width: 7.2 * unit, height: 0.75 * unit)
            context.addPath(CGPath(roundedRect: bump, cornerWidth: 0.37 * unit, cornerHeight: 0.37 * unit, transform: nil))
            context.setFillColor(Self.white.copy(alpha: 0.55) ?? Self.white)
            context.fillPath()
        }

        /// Pictures and letters are drawn with y up, turned over about the code's middle.
        private func upright(_ drawing: () -> Void) {
            context.saveGState()
            context.translateBy(x: 0, y: 2 * centre.y)
            context.scaleBy(x: 1, y: -1)
            drawing()
            context.restoreGState()
        }
    }

    /// A coin that falls the same way in every code.
    private struct Chance {
        private var state: UInt32 = 7

        mutating func next() -> Bool {
            state = state &* 1_664_525 &+ 1_013_904_223
            return state >> 31 == 1
        }
    }
#endif
