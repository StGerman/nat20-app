import SwiftUI

/// The one way on, filled with the accent: in the dock under the health while a new place or a fight waits
/// for the reader, on every page (decisions 34 and 42), and at the foot of the next adventure's title page.
struct OneWayButton: View {
    let mark: Mark
    let word: String
    let go: () -> Void

    static let height: CGFloat = 48

    var body: some View {
        Button(action: go) {
            HStack(spacing: 8) {
                mark.image.resizable().frame(width: 20, height: 20)
                Text(word).font(.body.weight(.semibold))
            }
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background(Theme.accent, in: Capsule())
        }
        .buttonStyle(PressStyle(in: Capsule(), on: .other))
    }
}
