import ArtCache
import SwiftUI

/// A face from the table's art (`portraits/<file>`), cut to a circle; the initial while it loads or when
/// the table has none for this seat (spec E2: never an empty frame).
struct Portrait: View {
    /// The creature's handle, as the seat names it; nil draws the initial.
    let handle: String?
    /// The engine's name for its kind (`Goblin Warrior`), the face a creature with no face of its own takes.
    var kind: String?
    let name: String
    let size: CGFloat
    let art: ArtCache?
    @State private var picture: CGImage?

    var body: some View {
        ZStack {
            Circle().fill(Theme.fill2)
            if let picture {
                Image(decorative: picture, scale: 1).resizable().scaledToFill()
            } else {
                Text(name.prefix(1).uppercased()).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(Theme.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isImage)
        .task(id: handle) {
            picture = nil
            guard let art, let handle else { return }
            // The table serves a face once its data has shown that person, which can be a moment after
            // this view first asks (the hero at `hello`): ask again a few times, waiting longer each time.
            for wait in [0, 2, 5, 10, 20, 40] {
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if Task.isCancelled { return }
                for path in Self.paths(handle, kind: kind) {
                    if let image = try? await art.image(path, pixels: Int(size * 3)) {
                        picture = image
                        return
                    }
                }
            }
        }
    }

    /// The files the table may serve for a handle, as its `faceFiles` names them: the handle, the handle
    /// without its number (`goblin_2` is `goblin`), then the kind in lower case with `_` for spaces.
    nonisolated static func paths(_ handle: String, kind: String? = nil) -> [String] {
        let bare = handle.replacingOccurrences(of: #"_\d+$"#, with: "", options: .regularExpression)
        let byKind = kind?.lowercased().split(separator: " ").joined(separator: "_")
        var names: [String] = []
        for name in [handle, bare, byKind ?? ""] where !name.isEmpty && !names.contains(name) { names.append(name) }
        return names.map { "portraits/\($0).jpg" }
    }
}
