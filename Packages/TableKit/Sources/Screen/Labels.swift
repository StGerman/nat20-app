/// Where «Где все» writes each name (`page/labels.ts`): each label takes the first place around its
/// mark that no other label or mark covers, in the lens's own units (feet).
struct Spot {
    let dx: Double
    /// The baseline's offset.
    let dy: Double
    let anchor: String
}

/// A label to place: its text, its font size, its mark's centre, and the spots to try in order.
struct LabelAsk {
    let key: String
    let text: String
    let size: Double
    let x: Double
    let y: Double
    let spots: [Spot]
}

/// Where a label went.
struct Placed {
    let key: String
    let x: Double
    let y: Double
    let anchor: String
}

/// A mark no label may cover: a creature's disc or a place's square.
struct Mark {
    let x: Double
    let y: Double
    let radius: Double
}

private struct Box {
    let x0: Double
    let x1: Double
    let y0: Double
    let y1: Double

    func overlap(_ other: Box) -> Double {
        let width = min(x1, other.x1) - max(x0, other.x0)
        let height = min(y1, other.y1) - max(y0, other.y0)
        return width > 0 && height > 0 ? width * height : 0
    }
}

/// About how wide a bold Inter glyph is, as a share of the font size.
private let glyph = 0.6

private func labelBox(_ ask: LabelAsk, _ spot: Spot) -> Box {
    // The page counts UTF-16 units, as JavaScript's `length` does.
    let width = Double(ask.text.utf16.count) * glyph * ask.size
    let x = ask.x + spot.dx
    let by = ask.y + spot.dy
    let x0 = spot.anchor == "middle" ? x - width / 2 : spot.anchor == "start" ? x : x - width
    return Box(x0: x0, x1: x0 + width, y0: by - 0.8 * ask.size, y1: by + 0.25 * ask.size)
}

/// Places the labels in the order given: each takes its first spot that covers no mark and no label
/// placed before it, or, when every spot is covered, the one covered least.
func placeLabels(_ asks: [LabelAsk], _ marks: [Mark]) -> [Placed] {
    var taken = marks.map { Box(x0: $0.x - $0.radius, x1: $0.x + $0.radius, y0: $0.y - $0.radius, y1: $0.y + $0.radius) }
    return asks.map { ask in
        var best: (spot: Spot, box: Box, cost: Double)?
        for spot in ask.spots {
            let box = labelBox(ask, spot)
            let cost = taken.reduce(0) { $0 + box.overlap($1) }
            if best == nil || cost < best?.cost ?? 0 { best = (spot, box, cost) }
            if cost == 0 { break }
        }
        guard let best else { return Placed(key: ask.key, x: ask.x, y: ask.y, anchor: "middle") }
        taken.append(best.box)
        return Placed(key: ask.key, x: ask.x + best.spot.dx, y: ask.y + best.spot.dy, anchor: best.spot.anchor)
    }
}

/// Around a creature's disc: below it first, then above, to the right, to the left, and further out.
let tokenSpots = [
    Spot(dx: 0, dy: 3.6, anchor: "middle"), Spot(dx: 0, dy: -2.6, anchor: "middle"), Spot(dx: 2.4, dy: 0.45, anchor: "start"),
    Spot(dx: -2.4, dy: 0.45, anchor: "end"), Spot(dx: 0, dy: 5.2, anchor: "middle"), Spot(dx: 0, dy: -4.2, anchor: "middle"),
]

/// The human's «вы»: above first.
let meSpots = [tokenSpots[1], tokenSpots[0], tokenSpots[2], tokenSpots[3], tokenSpots[5], tokenSpots[4]]

/// Around a place's square: below, above, right, left, and further out above and below.
let placeSpots = [
    Spot(dx: 0, dy: 2.6, anchor: "middle"), Spot(dx: 0, dy: -1.6, anchor: "middle"), Spot(dx: 1.4, dy: 0.45, anchor: "start"),
    Spot(dx: -1.4, dy: 0.45, anchor: "end"), Spot(dx: 0, dy: -4.3, anchor: "middle"), Spot(dx: 0, dy: 4.2, anchor: "middle"),
    Spot(dx: 0, dy: -5.9, anchor: "middle"), Spot(dx: 0, dy: 5.8, anchor: "middle"),
]
