import CoreGraphics
import Foundation
import simd

/// One run of triangles of the yard that shares a picture and a way of drawing.
struct YardGroup: Decodable, Sendable {
    enum Mode: String, Decodable { case solid, cut, blend, mist, glow }
    let file: String
    let mode: Mode
    let cast: Bool
    let order: Float
    let test: Float
    let first: Int
    let count: Int
}

/// The yard as the living page builds it: one buffer of vertices (position 3, normal 3, uv 2, flags 2) in feet, east, up, south.
struct YardModel: Sendable {
    static let stride = 40
    let vertices: Data
    let groups: [YardGroup]

    static func asset(_ name: String) -> URL { Bundle.main.resourceURL!.appending(path: "Assets/\(name)") }

    init() throws {
        vertices = try Data(contentsOf: Self.asset("yard.bin"))
        groups = try JSONDecoder().decode([YardGroup].self, from: Data(contentsOf: Self.asset("yard.json")))
    }
}

/// Where the eye is. `side` runs from 0, straight above, to 1, from the side at 60 degrees.
struct YardCamera: Equatable, Sendable {
    var target = SIMD2<Float>(20, 24)
    var zoom: Float = 1
    var side: Float = 1
    var size = CGSize(width: 393, height: 852)
    static let tilt: Float = 60 * .pi / 180
    static let place = (west: Float(-55), south: Float(-18), width: Float(107.5), height: Float(80.5))

    private func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    private var w: Float { Float(size.width) }
    private var h: Float { Float(size.height) }
    var ease: Float { side < 0.5 ? 4 * side * side * side : 1 - pow(-2 * side + 2, 3) / 2 }
    var pitch: Float { mix(.pi / 2, Self.tilt, ease) }
    /// Points a foot takes at the middle of the screen.
    var scale: Float {
        let flat = max(40 / 3.8, w / Self.place.width, h / Self.place.height) * max(1, zoom)
        return mix(flat, h / 86 * zoom, ease)
    }
    private var fov: Float { mix(2.2, 40, ease) * .pi / 180 }
    private var distance: Float { h / 2 / scale / tan(fov / 2) }
    var eye: SIMD3<Float> { [target.x, sin(pitch) * distance, -target.y + cos(pitch) * distance] }

    /// The eye's own frame: right, up, back.
    var turn: simd_float3x3 { simd_float3x3([1, 0, 0], [0, cos(pitch), -sin(pitch)], [0, sin(pitch), cos(pitch)]) }
    var near: Float { max(1, distance - 160) }
    var far: Float { distance + 330 }
    /// The edges of the picture at a distance of one; the middle sits a little above the screen's, for the dock.
    var edges: (left: Float, right: Float, top: Float, bottom: Float) {
        let half = tan(fov / 2), drop = (ease * 62 + 20) * 2 * half / h
        return (-half * w / h, half * w / h, half - drop, -half - drop)
    }

    func projection(reverse: Bool = false) -> simd_float4x4 {
        let e = edges, n = near, f = far
        let z: Float = reverse ? n / (f - n) : f / (n - f)
        let zw: Float = reverse ? f * n / (f - n) : f * n / (n - f)
        return simd_float4x4(
            [2 / (e.right - e.left), 0, 0, 0], [0, 2 / (e.top - e.bottom), 0, 0],
            [(e.right + e.left) / (e.right - e.left), (e.top + e.bottom) / (e.top - e.bottom), z, -1], [0, 0, zw, 0])
    }

    var view: simd_float4x4 {
        let r = turn.transpose, t = -(r * eye)
        return simd_float4x4(SIMD4(r.columns.0, 0), SIMD4(r.columns.1, 0), SIMD4(r.columns.2, 0), SIMD4(t, 1))
    }

    /// The screen point of a spot: feet east, north and up.
    func point(_ east: Float, _ north: Float, _ up: Float = 0) -> CGPoint {
        let p = projection() * view * SIMD4(east, up, -north, 1)
        return CGPoint(x: CGFloat((p.x / p.w + 1) / 2 * w), y: CGFloat((1 - p.y / p.w) / 2 * h))
    }

    mutating func clampTarget() {
        let hw = w / 2 / scale, hh = h / 2 / scale, p = Self.place, e = ease
        let x = mix(max(0, p.width / 2 - hw), 46, e), mid = p.west + p.width / 2
        target.x = min(max(target.x, mid - x), mid + x)
        let low = mix(p.south + hh - 170 / scale, 8, e), high = mix(p.south + p.height - hh + 60 / scale, 50, e)
        target.y = low > high ? (low + high) / 2 : min(max(target.y, low), high)
    }
}

/// The four lights of the living page.
struct YardHour: Sendable, Equatable {
    let name: String
    let sun: SIMD3<Float>
    let sunColor: SIMD3<Float>
    let sky: SIMD3<Float>
    let ground: SIMD3<Float>
    let fog: SIMD3<Float>
    let haze: Float
    let lamp: Float
    let paper: SIMD3<Float>

    static let all = [
        YardHour("Утро", [0.8, 0.5, 0.42], 0xFFDCB8, 2.9, 0xD5DFEE, 0xB3A898, 2.0, 0xEADFE0, 1, 0, 0xF6E9E2),
        YardHour("День", [-0.5, 1, 0.6], 0xFFF8EA, 2.2, 0xEDF1F2, 0xB9AF9C, 1.75, 0xEEF0EC, 0.8, 0, 0xFFFFFF),
        YardHour("Вечер", [-0.9, 0.46, 0.34], 0xFFCB88, 3.2, 0xA8B6C9, 0x8B8069, 1.8, 0xCDA69A, 0.9, 0.35, 0xF7DCC0),
        YardHour("Ночь", [0.45, 0.9, 0.3], 0x9DB4EA, 1.0, 0x7387BD, 0x474E6D, 1.35, 0x506190, 0.75, 1, 0x1C2740),
    ]

    private init(
        _ name: String, _ dir: SIMD3<Float>, _ key: UInt32, _ keyPower: Float, _ sky: UInt32, _ ground: UInt32, _ skyPower: Float,
        _ fog: UInt32, _ haze: Float, _ lamp: Float, _ paper: UInt32
    ) {
        self.name = name
        sun = normalize(dir)
        sunColor = linear(key) * keyPower
        self.sky = linear(sky) * skyPower * 0.92
        self.ground = linear(ground) * skyPower * 0.92
        self.fog = linear(fog)
        self.haze = haze
        self.lamp = lamp
        self.paper = linear(paper)
    }
}

func linear(_ hex: UInt32) -> SIMD3<Float> {
    func one(_ v: UInt32) -> Float {
        let c = Float(v & 255) / 255
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    return [one(hex >> 16), one(hex >> 8), one(hex)]
}

/// What both renderers are asked for: one still picture into a texture.
struct YardFrame: Equatable, Sendable {
    var camera = YardCamera()
    var hour = 1
    var dark = false
    var time: Float = 0
    var gust: Float = 0
}
