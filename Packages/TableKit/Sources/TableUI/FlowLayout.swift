import SwiftUI

/// Whole pieces left to right, a piece that does not fit starting the next row: the roll marks under a
/// line, however many a round of rolls makes.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let frames = Self.frames(sizes, width: proposal.width ?? .infinity, spacing: spacing, rowSpacing: rowSpacing)
        let width = frames.map(\.maxX).max() ?? 0
        return CGSize(width: proposal.width.map { min($0, width) } ?? width, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let frames = Self.frames(sizes, width: bounds.width, spacing: spacing, rowSpacing: rowSpacing)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
        }
    }

    /// Where each piece goes: a piece is never cut, and one wider than the row takes a row of its own.
    static func frames(_ sizes: [CGSize], width: CGFloat, spacing: CGFloat, rowSpacing: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var (x, y, rowHeight) = (CGFloat(0), CGFloat(0), CGFloat(0))
        for size in sizes {
            if x > 0, x + size.width > width {
                (x, y, rowHeight) = (0, y + rowHeight + rowSpacing, 0)
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return frames
    }
}
