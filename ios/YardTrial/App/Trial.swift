import Darwin
import Metal
import QuartzCore
import SwiftUI
import simd

struct Person: Identifiable, Sendable {
    enum Side { case you, friend, foe }
    let id: String
    let face: String
    let side: Side
    let at: SIMD2<Float>
    var down = false

    static let fight = [
        Person(id: "ты", face: "bren", side: .you, at: [22.8, 19.5]), Person(id: "Торва", face: "torva", side: .friend, at: [25.2, 17.4]),
        Person(id: "Кит", face: "kit", side: .friend, at: [20.3, 12.1]), Person(id: "Ильза", face: "ilsa", side: .friend, at: [5, -10]),
        Person(id: "волк 1", face: "wolf", side: .foe, at: [21.4, 22.9]), Person(id: "волк 2, лежит", face: "wolf", side: .foe, at: [26.6, 20.7], down: true),
        Person(id: "волк 3", face: "wolf", side: .foe, at: [24.5, 23.2]), Person(id: "гоблин 1", face: "goblin", side: .foe, at: [-25, 35]),
        Person(id: "гоблин 2", face: "goblin", side: .foe, at: [-20, 40]), Person(id: "гоблин 3", face: "goblin", side: .foe, at: [0, 45]),
        Person(id: "гоблин 4", face: "goblin", side: .foe, at: [5, 45]),
    ]
}

/// Which renderer draws: Apple's RealityKit, or our own small one.
enum Maker: String, CaseIterable, Identifiable {
    case apple = "RealityKit"
    case own = "Свой"
    var id: String { rawValue }
}

/// The page's state, and the clock that runs only while something moves (W8).
@MainActor @Observable
final class Trial {
    var frame = YardFrame()
    var maker = Maker.own
    var report = ""
    var measuring = false
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var last: CFTimeInterval = 0
    @ObservationIgnored private var goal: Float = 1
    @ObservationIgnored private var speed = SIMD2<Float>()
    @ObservationIgnored private var touched: CFTimeInterval = 0
    /// Set while the trial moves the picture by itself: the seconds since it began.
    @ObservationIgnored private var drive: CFTimeInterval?
    @ObservationIgnored private(set) var gaps: [Double] = []

    init() {
        frame.camera.target = [23.5, 24]
    }

    func size(_ s: CGSize) {
        frame.camera.size = s
        frame.camera.clampTarget()
    }
    func flip() {
        goal = goal == 1 ? 0 : 1
        run()
    }
    var fromSide: Bool { goal == 1 }

    /// The picture goes with the finger, `by` in points.
    func drag(_ by: CGSize) {
        let s = frame.camera.scale
        frame.camera.target += [-Float(by.width) / s, Float(by.height) / s / sin(frame.camera.pitch)]
        frame.camera.clampTarget()
        touched = CACurrentMediaTime()
        run()
    }
    func let_go(_ v: CGSize) {
        let s = frame.camera.scale
        speed = [-Float(v.width) / s, Float(v.height) / s / sin(frame.camera.pitch)]
        run()
    }
    func zoom(_ z: Float) {
        frame.camera.zoom = min(max(z, 0.6), 3.2)
        frame.camera.clampTarget()
        touched = CACurrentMediaTime()
        run()
    }

    private func run() {
        guard link == nil else { return }
        last = CACurrentMediaTime()
        let l = CADisplayLink(target: self, selector: #selector(tick))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp, real = now - last, dt = Float(min(0.05, max(0, real)))
        last = now
        var busy = now - touched < 0.15
        if let begun = drive {
            gaps.append(real)
            let t = Float(now - begun)
            frame.camera.target = [20 + 28 * sin(t * 1.3), 24 + 16 * sin(t * 0.9)]
            frame.camera.zoom = 1 + 0.25 * sin(t * 0.7)
            frame.camera.clampTarget()
            busy = true
        }
        if frame.camera.side != goal {
            let step = dt / 0.75
            frame.camera.side = goal > frame.camera.side ? min(goal, frame.camera.side + step) : max(goal, frame.camera.side - step)
            frame.camera.clampTarget()
            busy = true
        }
        if simd_length(speed) > 0.5 {
            frame.camera.target += speed * dt
            speed *= exp(-dt * 5)
            frame.camera.clampTarget()
            busy = true
        } else {
            speed = .zero
        }
        let want: Float = busy ? 1 : 0
        if frame.gust != want { frame.gust = want > frame.gust ? min(1, frame.gust + dt / 0.5) : max(0, frame.gust - dt / 1.4) }
        frame.time += dt * frame.gust
        if !busy && frame.gust == 0 {
            l.invalidate()
            link = nil
        }
    }

    // MARK: The numbers of design §7

    func measure(_ view: YardLayerView) async {
        measuring = true
        var out: [String] = []
        // The first packed open makes the packed files; the next ones read them.
        view.close()
        view.open(.own)
        let plans: [(Maker, Bool, String)] = [(.own, false, "Свой"), (.own, true, "Свой, сжатые"), (.apple, true, "RealityKit, сжатые")]
        out.append(String(format: "первое открытие сжатых: %.0f мс", view.opened * 1000))
        for (m, packed, name) in plans {
            view.close()
            try? await Task.sleep(for: .seconds(2))
            let before = Meter.memory()
            maker = m
            view.open(m, packed: packed)
            frame.time += 0.001
            try? await Task.sleep(for: .seconds(3))
            let rest = view.frames, cpu = Meter.cpu()
            try? await Task.sleep(for: .seconds(8))
            let drawn = view.frames - rest, restCPU = (Meter.cpu() - cpu) / 8
            gaps = []
            view.gpu = []
            let busyCPU = Meter.cpu()
            drive = CACurrentMediaTime()
            run()
            try? await Task.sleep(for: .seconds(12))
            drive = nil
            let cost = (Meter.cpu() - busyCPU) / 12, g = gaps.dropFirst(5).sorted(), d = view.gpu.sorted()
            func at(_ a: [Double], _ p: Double) -> Double { a.isEmpty ? 0 : a[min(a.count - 1, Int(Double(a.count) * p))] }
            out.append(
                String(
                    format: "%@: открытие %.0f мс; память +%.0f МБ; в покое %d кадров, ЦП %.1f%%; в движении %.0f к/с, кадр p95 %.1f мс, худший %.1f мс, ГП p95 %.1f мс, ЦП %.0f%%",
                    name, view.opened * 1000, Double(Meter.memory() - before) / 1_048_576, drawn, restCPU * 100, Double(g.count) / max(0.001, g.reduce(0, +)),
                    at(g, 0.95) * 1000, (g.last ?? 0) * 1000, at(d, 0.95) * 1000, cost * 100))
            try? await Task.sleep(for: .seconds(2))
        }
        out.append("нагрев: \(ProcessInfo.processInfo.thermalState.rawValue) из 3")
        report = out.joined(separator: "\n")
        print("YARD-TRIAL\n\(report)\nYARD-TRIAL-END")
        measuring = false
    }
}

enum Meter {
    static func memory() -> Int {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let done = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return done == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }
    /// Seconds of processor time this app has used.
    static func cpu() -> Double {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        func s(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
        return s(u.ru_utime) + s(u.ru_stime)
    }
}
