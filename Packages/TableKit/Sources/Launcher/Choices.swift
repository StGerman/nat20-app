import Foundation

/// What can be opened and who can be played (design §3.2), as the table server lists them.
public struct Choices: Equatable, Sendable, Codable {
    public var adventures: [Admin.AdventureInfo]
    public var heroes: [Admin.HeroInfo]

    public init(adventures: [Admin.AdventureInfo] = [], heroes: [Admin.HeroInfo] = []) {
        self.adventures = adventures
        self.heroes = heroes
    }
}

extension Launcher {
    /// The lists from the running server, kept for next time; with no server, the ones kept, and
    /// `fresh` false. Before the first server, the arrivals book alone can be opened.
    public func choices() async -> (choices: Choices, fresh: Bool) {
        if let admin = admin(), let adventures = try? await admin.adventures(), let heroes = try? await admin.heroes() {
            let now = Choices(adventures: adventures.adventures, heroes: heroes.heroes)
            remember(now)
            return (now, true)
        }
        return (remembered() ?? Choices(), false)
    }

    /// A character's face from the running server: a made hero's own, or the pack hero's portrait.
    public func face(_ id: String) async -> Data? {
        guard let admin = admin() else { return nil }
        return try? await admin.face(id)
    }

    private func remember(_ choices: Choices) {
        guard let file = settings.remembered, let data = try? JSONEncoder().encode(choices) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    private func remembered() -> Choices? {
        guard let file = settings.remembered, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Choices.self, from: data)
    }
}
