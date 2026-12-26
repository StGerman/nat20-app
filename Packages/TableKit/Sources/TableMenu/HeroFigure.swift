#if os(macOS)
    import CoreGraphics
    import Foundation

    /// The hero's pencil figure for the middle of the code, and the code's squares it takes out: the dots
    /// stand one square off its outline, weapon and all.
    struct HeroFigure {
        /// How much of the code a figure may take out. Every figure of the studio read at this share, and
        /// fewer did above it; error correction H gives back nearly a third.
        static let share = 0.16
        /// A picture's height to the code's side. The studio draws every hero to one stature in a picture
        /// of one height, so heroes stand equally tall unless `share` makes a wide one smaller.
        private static let height: CGFloat = 0.66
        /// The code's side a figure may reach across, which keeps it off the three eyes.
        private static let reach: CGFloat = 0.7

        /// The pencil's weight, white where it is heaviest, cut to the drawing: a mask to pour ink through.
        let pencil: CGImage
        /// Where it stands in the code's squares, about its middle.
        let place: CGRect
        private let taken: Squares

        /// Nil when nothing is drawn in the picture.
        init?(_ picture: CGImage, side: Int) {
            guard let pencil = Self.pencil(of: picture) else { return nil }
            let (width, height, across) = (CGFloat(pencil.width), CGFloat(pencil.height), CGFloat(side))
            var scale = min(Self.height / CGFloat(picture.height), Self.reach / max(width, height)) * across
            while true {
                let size = CGSize(width: width * scale, height: height * scale)
                let place = CGRect(origin: CGPoint(x: (across - size.width) / 2, y: (across - size.height) / 2), size: size)
                guard let taken = Squares(pencil, at: place, side: side) else { return nil }
                if taken.share <= Self.share {
                    (self.pencil, self.place, self.taken) = (pencil, place, taken)
                    return
                }
                scale *= min(0.97, (Self.share / taken.share).squareRoot())
            }
        }

        func covers(_ x: Int, _ y: Int) -> Bool { taken.covers(x, y) }

        /// The share of the code's squares the figure takes out.
        var share: Double { taken.share }

        private static func pencil(of picture: CGImage) -> CGImage? {
            let (width, height) = (picture.width, picture.height)
            var alpha = [UInt8](repeating: 0, count: width * height)
            let drawn = alpha.withUnsafeMutableBytes { bytes -> Bool in
                guard
                    let context = CGContext(
                        data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
                else { return false }
                context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            let inked = alpha.indices.filter { alpha[$0] > 40 }
            guard drawn, let top = inked.first.map({ $0 / width }), let bottom = inked.last.map({ $0 / width }) else { return nil }
            let columns = inked.map { $0 % width }
            guard let left = columns.min(), let right = columns.max() else { return nil }
            // Firmer than on the book's page: the dots around it are solid ink.
            let firm = alpha.map { UInt8(min(255, Int($0) * 5 / 4)) }
            return gray(firm, width: width, height: height)?
                .cropping(to: CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1))
        }

        private static func gray(_ bytes: [UInt8], width: Int, height: Int) -> CGImage? {
            CGDataProvider(data: Data(bytes) as CFData).flatMap {
                CGImage(
                    width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                    provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            }
        }
    }

    /// The code's squares under a figure, found on a grid of `fine` steps to a square: the ink grown by one
    /// square, and all it closes in, so no stray dots stand between an arm and a staff.
    private struct Squares {
        private static let fine = 4

        let share: Double
        private let side: Int
        private let covered: [Bool]

        init?(_ pencil: CGImage, at place: CGRect, side: Int) {
            let (fine, across) = (Self.fine, side * Self.fine)
            guard let ink = Self.ink(pencil, at: place, across: across) else { return nil }
            let outside = Self.outside(Self.grown(ink, across: across), across: across)
            self.side = side
            covered = (0..<side * side).map { square in
                !outside[(square / side * fine + fine / 2) * across + square % side * fine + fine / 2]
            }
            share = Double(covered.count(where: { $0 })) / Double(covered.count)
        }

        func covers(_ x: Int, _ y: Int) -> Bool { covered[y * side + x] }

        /// The steps with ink in them, the picture's top row first.
        private static func ink(_ pencil: CGImage, at place: CGRect, across: Int) -> [Bool]? {
            var steps = [UInt8](repeating: 0, count: across * across)
            let drawn = steps.withUnsafeMutableBytes { bytes -> Bool in
                guard
                    let context = CGContext(
                        data: bytes.baseAddress, width: across, height: across, bitsPerComponent: 8, bytesPerRow: across,
                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
                else { return false }
                context.interpolationQuality = .high
                context.scaleBy(x: CGFloat(fine), y: CGFloat(fine))
                context.draw(pencil, in: place)
                return true
            }
            return drawn ? steps.map { $0 > 40 } : nil
        }

        /// The ink with everything within one square of it.
        private static func grown(_ ink: [Bool], across: Int) -> [Bool] {
            let round = (-fine...fine).flatMap { down -> [(right: Int, down: Int)] in
                (-fine...fine).filter { $0 * $0 + down * down <= fine * fine }.map { (right: $0, down: down) }
            }
            var grown = ink
            for step in ink.indices where ink[step] {
                let (x, y) = (step % across, step / across)
                for near in round {
                    let (right, down) = (x + near.right, y + near.down)
                    if (0..<across).contains(right), (0..<across).contains(down) { grown[down * across + right] = true }
                }
            }
            return grown
        }

        /// What can be reached from the corner without crossing the figure.
        private static func outside(_ figure: [Bool], across: Int) -> [Bool] {
            var outside = [Bool](repeating: false, count: figure.count)
            var next = [0]
            outside[0] = true
            while let step = next.popLast() {
                let (x, y) = (step % across, step / across)
                for (right, down) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
                where (0..<across).contains(right) && (0..<across).contains(down) {
                    let near = down * across + right
                    if !figure[near], !outside[near] {
                        outside[near] = true
                        next.append(near)
                    }
                }
            }
            return outside
        }
    }
#endif
