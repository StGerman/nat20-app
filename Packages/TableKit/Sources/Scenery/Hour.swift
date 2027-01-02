import Foundation
import Seat

/// A colour as light: linear, from 0 up.
typealias Light = SIMD3<Float>

/// The light of an hour (docs/who-is-where-design.md §3, "Time and light").
struct Hour: Equatable {
    /// Where the sun stands: east, up, south.
    let sun: SIMD3<Float>
    let sunlight: Light
    /// What lights the side turned up and the side turned down.
    let sky: Light
    let ground: Light
    let mist: Light
    /// How thick the mist is: 1 in the morning.
    let haze: Float
    /// How strongly the place's lamps burn.
    let lamps: Float
    /// Behind everything, past the last mist, before the theme.
    let paper: Light

    static let morning = Hour(
        sun: [0.8, 0.5, 0.42], light: (0xFFDCB8, 2.9), sky: (0xD5DFEE, 0xB3A898, 2), mist: (0xEADFE0, 1), lamps: 0, paper: 0xF6E9E2)
    static let day = Hour(
        sun: [-0.5, 1, 0.6], light: (0xFFF8EA, 2.2), sky: (0xEDF1F2, 0xB9AF9C, 1.75), mist: (0xEEF0EC, 0.8), lamps: 0, paper: 0xFFFFFF)
    static let evening = Hour(
        sun: [-0.9, 0.46, 0.34], light: (0xFFCB88, 3.2), sky: (0xA8B6C9, 0x8B8069, 1.8), mist: (0xCDA69A, 0.9), lamps: 0.35, paper: 0xF7DCC0
    )
    static let night = Hour(
        sun: [0.45, 0.9, 0.3], light: (0x9DB4EA, 1), sky: (0x7387BD, 0x474E6D, 1.35), mist: (0x506190, 0.75), lamps: 1, paper: 0x1C2740)
    /// A room has no hour: its own lamps, and enough from above to see the floor by.
    static let room = Hour(
        sun: [-0.35, 1, 0.4], light: (0xFFE3BE, 1.1), sky: (0xC9B9A2, 0x8A7C6B, 1.5), mist: (0x17130F, 0), lamps: 1, paper: 0x17130F)

    static func of(_ hour: Wire.SeatHour, in land: Wire.SeatLand) -> Hour {
        if land == .indoors { return room }
        switch hour {
        case .morning: return morning
        case .evening: return evening
        case .night: return night
        case .day, .unknown: return day
        }
    }

    var dark: Bool { lamps == 1 }

    private init(
        sun: SIMD3<Float>, light: (UInt32, Float), sky: (UInt32, UInt32, Float), mist: (UInt32, Float), lamps: Float, paper: UInt32
    ) {
        self.sun = sun
        sunlight = Self.light(light.0) * light.1
        self.sky = Self.light(sky.0) * sky.2 * 0.92
        ground = Self.light(sky.1) * sky.2 * 0.92
        (self.mist, haze) = (Self.light(mist.0), mist.1)
        self.lamps = lamps
        self.paper = Self.light(paper)
    }

    /// A screen's colour as light.
    static func light(_ hex: UInt32) -> Light {
        func one(_ shift: UInt32) -> Float {
            let value = Float((hex >> shift) & 255) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return [one(16), one(8), one(0)]
    }

    /// The colour past the last mist as the screen stores it, in the light and in the dark theme.
    func backdrop(darkTheme: Bool) -> Light {
        let plain = Self.light(darkTheme ? (dark ? 0x0B0F18 : 0x0F131A) : 0xF4F2ED)
<<<<<<< HEAD
        let light = darkTheme ? plain : dark ? plain + (paper - plain) * 0.93 : plain + (paper * plain - plain) * 0.6
=======
        let light =
            // Round a room is its own dark in either theme: a wash of paper over it turns grey.
            if self == .room { paper } else if darkTheme { plain } else if dark { plain + (paper - plain) * 0.93 } else {
                plain + (paper * plain - plain) * 0.6
            }
>>>>>>> app/rooms-in-their-own-dark
        func one(_ value: Float) -> Float { value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055 }
        return [one(light.x), one(light.y), one(light.z)]
    }
}
