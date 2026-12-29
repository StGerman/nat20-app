import SwiftUI

/// The wireframe d20 (decision 5): a solid of twenty faces, turned about one axis until its first face looks at
/// the reader. The turning is the same for every number, so it hints at none (design §8.1, decision 55).
enum D20 {
    /// What the eye sees of it at one moment, in units of the box it is drawn in, from -1 to 1.
    struct Drawn {
        /// The edges of the faces turned to the reader, and those behind them.
        var front: [[CGPoint]] = []
        var back: [[CGPoint]] = []
        /// The face it stops on.
        var face: [CGPoint] = []
    }

    /// The corners at rest: the first face to the reader, its point up.
    static let corners: [SIMD3<Double>] = {
        let golden = (1 + 5.0.squareRoot()) / 2
        var raw: [SIMD3<Double>] = []
        for one in [-1.0, 1] {
            for far in [-golden, golden] { raw += [SIMD3(0, one, far), SIMD3(one, far, 0), SIMD3(far, 0, one)] }
        }
        let first = triangles(raw)[0].map { raw[$0] }
        let middle = (first[0] + first[1] + first[2]) / 3
        let (out, up) = (unit(middle), unit(first[0] - middle))
        let side = cross(up, out)
        return raw.map { SIMD3(dot($0, side), dot($0, up), dot($0, out)) }
    }()

    static let faces = triangles(corners)

    static let edges: [[Int]] = corners.indices.flatMap { one in
        corners.indices.filter { $0 > one && neighbours(corners[one], corners[$0]) }.map { [one, $0] }
    }

    /// The die `turn` radians short of its rest.
    static func drawn(turn: Double) -> Drawn {
        let turned = corners.map { rotated($0, by: turn) }
        let seen = faces.filter { face in
            let (one, two, three) = (turned[face[0]], turned[face[1]], turned[face[2]])
            let normal = cross(two - one, three - one)
            return normal.z * (dot(normal, one) > 0 ? 1 : -1) > 0.02
        }
        // Seen from a little way off, so the near side is larger than the far one.
        let flat = turned.map { corner in
            let near = 4.5 / (9 - corner.z)
            return CGPoint(x: corner.x * near, y: -corner.y * near)
        }
        var drawn = Drawn(face: faces[0].map { flat[$0] })
        for edge in edges {
            let line = edge.map { flat[$0] }
            let near = seen.contains { $0.contains(edge[0]) && $0.contains(edge[1]) }
            if near { drawn.front.append(line) } else { drawn.back.append(line) }
        }
        return drawn
    }

    private static func triangles(_ corners: [SIMD3<Double>]) -> [[Int]] {
        var found: [[Int]] = []
        for one in corners.indices {
            for two in corners.indices where two > one && neighbours(corners[one], corners[two]) {
                let third = corners.indices.filter {
                    $0 > two && neighbours(corners[one], corners[$0]) && neighbours(corners[two], corners[$0])
                }
                found += third.map { [one, two, $0] }
            }
        }
        return found
    }

    /// Two corners share an edge, which is 2 long.
    private static func neighbours(_ one: SIMD3<Double>, _ two: SIMD3<Double>) -> Bool {
        abs(dot(one - two, one - two) - 4) < 0.01
    }

    private static let axis = unit(SIMD3(1, 0.62, 0.35))

    private static func rotated(_ point: SIMD3<Double>, by angle: Double) -> SIMD3<Double> {
        point * cos(angle) + cross(axis, point) * sin(angle) + axis * dot(axis, point) * (1 - cos(angle))
    }

    private static func dot(_ one: SIMD3<Double>, _ two: SIMD3<Double>) -> Double { (one * two).sum() }
    private static func unit(_ point: SIMD3<Double>) -> SIMD3<Double> { point / dot(point, point).squareRoot() }
    private static func cross(_ one: SIMD3<Double>, _ two: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(one.y * two.z - one.z * two.y, one.z * two.x - one.x * two.z, one.x * two.y - one.y * two.x)
    }
}

/// One set of the die's lines. `left` is how much of the turning is left, from 1 to 0, and it slows all the way.
struct D20Lines: Shape {
    enum Part { case front, back, face }

    let part: Part
    var left: Double

    var animatableData: Double {
        get { left }
        set { left = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let drawn = D20.drawn(turn: 9.5 * pow(max(0, left), 2.6))
        let half = min(rect.width, rect.height) / 2
        let place = { (point: CGPoint) in CGPoint(x: rect.midX + point.x * half, y: rect.midY + point.y * half) }
        return Path { path in
            switch part {
            case .front, .back:
                for line in part == .front ? drawn.front : drawn.back { path.addLines(line.map(place)) }
            case .face:
                path.addLines(drawn.face.map(place))
                path.closeSubpath()
            }
        }
    }
}

/// A d20 on the stage: its lines while it turns, and once it has stopped the engine's number on the face it
/// stopped on. The die that does not count (the other of two) goes quiet then.
struct D20View: View {
    let number: Double
    let left: Double
    let stopped: Bool
    let counts: Bool
    let size: CGFloat
    @Environment(\.animationSpeed) private var speed

    var body: some View {
        ZStack {
            // Another view once it has stopped: a tap ends the turning, whatever is left of it.
            if stopped { lines(0) } else { lines(left) }
            ZStack {
                D20Lines(part: .face, left: 0).fill(colour.opacity(0.1))
                D20Lines(part: .face, left: 0).stroke(colour, style: line(2.4))
                Text(number.formatted(.number.grouping(.never)))
                    .font(Typeface.literata(38 * size / Stage.tile, relativeTo: .largeTitle).weight(.semibold)).foregroundStyle(colour)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            }
            .opacity(stopped ? 1 : 0)
            .animation(.easeOut(duration: speed.time(0.14) ?? 0.14), value: stopped)
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder private func lines(_ left: Double) -> some View {
        D20Lines(part: .back, left: left).stroke(Theme.ink2.opacity(0.2), style: line(1.6))
        D20Lines(part: .front, left: left).stroke(stopped && !counts ? Theme.ink3 : Theme.ink2, style: line(1.6))
    }

    private var colour: Color { counts ? Theme.accent : Theme.ink3 }

    private func line(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
}
