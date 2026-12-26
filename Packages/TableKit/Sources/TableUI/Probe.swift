import Foundation
import os

/// Diagnosis only, never merged: how often each part runs, and how late the pen's frames are drawn.
@MainActor
enum Probe {
    private static let log = Logger(subsystem: "dev.nat20.probe", category: "pen")
    private static var counts: [String: Int] = [:]
    private static var late = 0.0
    private static var spent = 0.0
    private static var since = Date.now

    static func hit(_ name: String, late: Double = 0, spent: Double = 0) {
        counts[name, default: 0] += 1
        self.late = max(self.late, late)
        self.spent += spent
        let now = Date.now
        guard now.timeIntervalSince(since) > 1 else { return }
        let told = counts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        log.notice(
            "PROBE over=\(now.timeIntervalSince(since), format: .fixed(precision: 2)) late=\(self.late, format: .fixed(precision: 2)) drawn=\(self.spent, format: .fixed(precision: 3)) \(told, privacy: .public)"
        )
        (counts, self.late, self.spent, since) = ([:], 0, 0, now)
    }
}
