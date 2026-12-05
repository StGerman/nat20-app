import ArtCache
import Screen
import SwiftUI

extension EnvironmentValues {
    /// Moves on with every event the screen applies: a picture the table refused (it had not named it
    /// yet) is asked for again then, after ArtCache's short hold, so it comes once the table names it.
    @Entry var artAsk = 0
}

/// What a situation names that the screen is about to draw: the place's picture, its plan and the faces
/// present, with the sizes the views ask for them, so they are in hand before their rows show.
enum ArtAhead {
    struct Ask: Hashable {
        let path: String
        let pixels: Int
    }

    static let openerPixels = 1_600
    static let planPixels = 2_400
    /// The face sizes the story, the dock and the yard ask for, three device pixels a point.
    static let facePixels = [84, 120, 132]

    static func asks(_ screen: Screen) -> [Ask] {
        let event = screen.view.situation?.body
        var asks: [Ask] = []
        if let picture = event?["place"]?["picture"]?["art"]?.string { asks.append(Ask(path: picture, pixels: openerPixels)) }
        for case .string(let plan) in (event?["place"]?["plan_art"]?.object ?? [:]).values {
            asks.append(Ask(path: plan, pixels: planPixels))
        }
        let situation = event?["situation"]
        let present = [situation?["me"]].compactMap(\.self) + (situation?["creatures"]?.array ?? [])
        for creature in present {
            guard let handle = creature["handle"]?.string, let first = Portrait.paths(handle, kind: creature["kind"]?.string).first
            else { continue }
            asks += facePixels.map { Ask(path: first, pixels: $0) }
        }
        return asks
    }

    /// Fetches every ask, a few at a time; reports how many came, for the opening's hairline.
    static func fetch(_ asks: [Ask], art: ArtCache, progress: @escaping @MainActor (Double) -> Void) async {
        guard !asks.isEmpty else { return await progress(1) }
        var done = 0
        await withTaskGroup(of: Void.self) { group in
            for ask in asks { group.addTask { _ = try? await art.image(ask.path, pixels: ask.pixels) } }
            for await _ in group {
                done += 1
                await progress(Double(done) / Double(asks.count))
            }
        }
    }
}
