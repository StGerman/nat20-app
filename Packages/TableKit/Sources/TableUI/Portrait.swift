import ArtCache
import SwiftUI

/// A face from the table's art (`portraits/<file>`), cut to a circle; the initial while it loads or when
/// the table has none for this seat (spec E2: never an empty frame).
struct Portrait: View {
    /// The creature's handle, as the seat names it; nil draws the initial.
    let handle: String?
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
        .accessibilityHidden(true)
        .task(id: handle) {
            picture = nil
            guard let art, let handle else { return }
            for path in Self.paths(handle) {
                if let image = try? await art.image(path, pixels: Int(size * 3)) {
                    picture = image
                    return
                }
            }
        }
    }

    /// The files the table may serve for a handle, as its `faceFiles` names them: the handle, then the
    /// handle without its number (`goblin_2` is `goblin`).
    nonisolated static func paths(_ handle: String) -> [String] {
        let bare = handle.replacingOccurrences(of: #"_\d+$"#, with: "", options: .regularExpression)
        return (bare == handle ? [handle] : [handle, bare]).map { "portraits/\($0).jpg" }
    }
}
