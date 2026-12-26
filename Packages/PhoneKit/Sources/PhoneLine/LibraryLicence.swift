import Foundation

/// One licence text of the phone's library and the crates that carry it, for Credits. nat20-table writes
/// them all when it builds the library (`cargo run -p xtask -- licences`), with a line of 80 `=` between two.
public struct LibraryLicence: Equatable, Sendable {
    public let name: String
    /// The crates, one to a line, then the licence itself.
    public let text: String

    public static let all: [LibraryLicence] = {
        guard let url = Bundle.module.url(forResource: "licences", withExtension: "txt"),
            let file = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        return read(file)
    }()

    static func read(_ file: String) -> [LibraryLicence] {
        file.components(separatedBy: "\n" + String(repeating: "=", count: 80) + "\n").compactMap { entry in
            let lines = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let end = lines.firstIndex(of: "\n") else { return nil }
            return LibraryLicence(
                name: String(lines[..<end]), text: lines[end...].trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}
