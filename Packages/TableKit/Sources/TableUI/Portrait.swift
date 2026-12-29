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
    /// The handle the face shown belongs to: a new event asks again only while there is none.
    @State private var shown: String?
    @Environment(\.artAsk) private var ask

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
        .task(id: "\(handle ?? "")#\(ask)") {
            if shown != handle { (picture, shown) = (nil, nil) }
            guard picture == nil, let art, let handle else { return }
            for path in Self.paths(handle, kind: kind) {
                let image = try? await art.image(path, pixels: Int(size * 3))
                if Task.isCancelled { return }
                if let image {
                    (picture, shown) = (image, handle)
                    return
                }
            }
        }
    }

    /// The files the table may serve for a handle, in the order its `faceFiles` names them: the handle,
    /// the handle without its number (`goblin_2` is `goblin`), its shared face, the kind in lower case
    /// with `_` for spaces, and the kind's shared face.
    nonisolated static func paths(_ handle: String, kind: String? = nil) -> [String] {
        let bare = handle.replacingOccurrences(of: #"_\d+$"#, with: "", options: .regularExpression)
        let byKind = kind?.lowercased().split(separator: " ").joined(separator: "_") ?? ""
        var names: [String] = []
        for name in [handle, bare, shared[bare] ?? "", byKind, shared[byKind] ?? ""] where !name.isEmpty && !names.contains(name) {
            names.append(name)
        }
        return names.map { "portraits/\($0).jpg" }
    }

    /// Kinds that share another's face (`SAME` in the table's `page/portraits.ts`).
    nonisolated static let shared = ["goblin_warrior": "goblin", "grey_wolf": "wolf"]
}

extension ArtCache {
    /// The bytes of the face `Portrait` would show for `handle`, to keep on the phone; nil when the table has
    /// none, or has not named it yet.
    public func face(of handle: String) async -> Data? {
        for path in Portrait.paths(handle) {
            if let data = try? await data(path) { return data }
        }
        return nil
    }
}
