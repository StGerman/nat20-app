import Foundation
import Seat

/// How dark the ground is right under what stands on it: a small grey sheet over the whole place, white
/// where nothing is near.
struct FootShade {
    let width: Int
    let height: Int
    /// From the north-west corner, row by row.
    let values: [UInt8]

    /// Cells for each foot.
    private static let fine = 2.0

    init(_ model: Wire.SeatModel) {
        let frame = model.frameFt
        width = max(2, Int((frame.eastFt - frame.westFt) * Self.fine))
        height = max(2, Int((frame.northFt - frame.southFt) * Self.fine))
        var open = [Float](repeating: 1, count: width * height)
        for edge in model.solids.flatMap(Self.feet) {
            let reach = 7.0
            let columns = Self.cells(edge.one.0, edge.two.0, reach, from: frame.westFt, width)
            let rows = Self.cells(-edge.one.1, -edge.two.1, reach, from: -frame.northFt, height)
            for row in rows {
                for column in columns {
                    let (east, north) = (
                        frame.westFt + (Double(column) + 0.5) / Self.fine, frame.northFt - (Double(row) + 0.5) / Self.fine
                    )
                    let shade = Float(0.8 * min(1, edge.tall / 5) * exp(-edge.apart(east, north) / 1.8))
                    open[row * width + column] = min(open[row * width + column], 1 - shade)
                }
            }
        }
        values = open.map { UInt8(max(0, min(1, $0)) * 255) }
    }

    private static func cells(_ one: Double, _ two: Double, _ reach: Double, from start: Double, _ count: Int) -> Range<Int> {
        let low = Int((min(one, two) - reach - start) * fine), high = Int((max(one, two) + reach - start) * fine) + 1
        return min(max(low, 0), count)..<min(max(high, 0), count)
    }

    /// Where a solid meets the ground: a stretch of its foot, and how tall it stands there.
    private struct Edge {
        let one: (Double, Double)
        let two: (Double, Double)
        let tall: Double

        func apart(_ east: Double, _ north: Double) -> Double {
            let (wide, deep) = (two.0 - one.0, two.1 - one.1)
            let along = ((east - one.0) * wide + (north - one.1) * deep) / max(wide * wide + deep * deep, 1e-9)
            let at = min(max(along, 0), 1)
            return hypot(east - one.0 - wide * at, north - one.1 - deep * at)
        }
    }

    private static func feet(of solid: Wire.SeatSolid) -> [Edge] {
        func around(_ outline: [[Double]], _ tall: Double) -> [Edge] { stretch(outline + outline.prefix(1), tall) }
        func stretch(_ points: [[Double]], _ tall: Double) -> [Edge] {
            let spots = points.compactMap(Solids.spot)
            return zip(spots, spots.dropFirst()).map { Edge(one: $0, two: $1, tall: tall) }
        }
        switch solid {
        case .house(let house): return around(house.footprintFt, house.wallFt)
        case .box(let box): return around(box.footprintFt, box.heightFt)
        case .line(let line): return stretch(line.pointsFt, line.heightFt)
        case .board(let board): return board.baseFt < 1 ? stretch([board.fromFt, board.toFt], board.heightFt) : []
        case .unknown: return []
        }
    }
}
