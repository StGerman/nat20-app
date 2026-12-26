import os

/// Diagnosis only, never merged: what the system says of the hand on the page.
enum Probe {
    private static let log = Logger(subsystem: "dev.nat20.probe", category: "page")
    static func note(_ text: String) { log.notice("PROBE \(text, privacy: .public)") }
}
