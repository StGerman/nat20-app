import Foundation
import Screen

/// Four columns of four numbers, as the graphics chip reads a matrix.
struct Matrix: Equatable {
    var east: SIMD4<Float>
    var up: SIMD4<Float>
    var south: SIMD4<Float>
    var one: SIMD4<Float>

    static func * (matrix: Matrix, at: SIMD4<Float>) -> SIMD4<Float> {
        let flat = matrix.east * at.x + matrix.south * at.z
        return flat + matrix.up * at.y + matrix.one * at.w
    }

    /// From its four rows, each what goes with east, up, south and one.
    init(rows first: SIMD4<Float>, _ second: SIMD4<Float>, _ third: SIMD4<Float>, _ fourth: SIMD4<Float>) {
        east = SIMD4(first.x, second.x, third.x, fourth.x)
        up = SIMD4(first.y, second.y, third.y, fourth.y)
        south = SIMD4(first.z, second.z, third.z, fourth.z)
        one = SIMD4(first.w, second.w, third.w, fourth.w)
    }
}

extension Eye {
    /// The page as the graphics chip wants it: the same points as `point(_:up:)`, so that a token laid
    /// over the picture and the ground under it never part.
    var matrix: Matrix {
        let (down, flat) = (Float(sin(pitch)), Float(cos(pitch)))
        let (off, grow) = (Float(distance), Float(distance * scale))
        // Feet from the target: how far from the eye a point is, and how high on the page.
        let depth = SIMD4<Float>(0, -down, -flat, off - flat * Float(target.north))
        let high = SIMD4<Float>(0, flat, -down, -down * Float(target.north))
        let (wide, tall) = (Float(page.width) / 2, Float(page.height) / 2)
        let (right, low) = (Float(clear.midX) / wide - 1, Float(clear.midY) / tall - 1)
        let (near, far) = (max(1, off - 160), off + 330)
        let along = SIMD4<Float>(1, 0, 0, -Float(target.east)) * (grow / wide) + depth * right
        return Matrix(
            rows: along, high * (grow / tall) - depth * low,
            depth * (far / (far - near)) - SIMD4(0, 0, 0, far * near / (far - near)), depth)
    }

    /// 0 from above to 1 from the side: how far everything that stands has risen.
    var risen: Float { Float((.pi / 2 - pitch) / (.pi / 6)) }
}

/// From where the sun sees the place: straight along its light, wide enough for the trees around.
struct SunSight {
    let matrix: Matrix

    /// `toward` is where the sun stands, `middle` the middle of the place, `wide` how far from it things
    /// still throw shadows, all in feet.
    init(toward sun: SIMD3<Float>, middle: SIMD3<Float>, wide: Float) {
        let back = Self.unit(sun)
        let right = Self.unit(SIMD3(back.z, 0, -back.x))
        let up = SIMD3(back.y * right.z - back.z * right.y, back.z * right.x - back.x * right.z, back.x * right.y - back.y * right.x)
        func row(_ axis: SIMD3<Float>, _ by: Float) -> SIMD4<Float> { SIMD4(axis, -(axis * middle).sum()) * by }
        // The light's own depth: 0 nearest the sun, 1 farthest from it.
        let depth = row(back, -1 / (4 * wide)) + SIMD4(0, 0, 0, 0.5)
        matrix = Matrix(rows: row(right, 1 / wide), row(up, 1 / wide), depth, SIMD4(0, 0, 0, 1))
    }

    private static func unit(_ way: SIMD3<Float>) -> SIMD3<Float> { way / max((way * way).sum().squareRoot(), 1e-6) }
}
