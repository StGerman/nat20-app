import SwiftUI

/// The player's own words, the full width of the dock (design §7.1): "What do you do? Type it here", or
/// "Or write your own" under the table's moves, and the arrow that sends them once there are words. The
/// arrow stands inside the field at its last line, so it takes the text no line and little width.
struct DockField: View {
    @Binding var text: String
    let placeholder: String
    /// What the arrow is called for a reader who cannot see it.
    let send: String
    /// Alone in the dock, while the player types: the glass is the field, with no ground of its own.
    let alone: Bool
    let typing: FocusState<Bool>.Binding
    let submit: () -> Void

    var body: some View {
        // The same views either way, only their measures change: another view here would drop the keyboard.
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(1...4)
            .padding(.leading, alone ? 18 : 14)
            .padding(.trailing, hasWords ? height + 4 : 14)
            .padding(.vertical, alone ? 13 : 11)
            .frame(minHeight: height)
            .background(alone ? .clear : Theme.fill, in: RoundedRectangle(cornerRadius: 22))
            .focused(typing)
            .accessibilityIdentifier("dock.field")
            .onSubmit(submit)
            .overlay(alignment: .bottomTrailing) {
                if hasWords { arrow }
            }
    }

    /// One line of the field, and the side of the arrow's square: never under the 44 a finger needs.
    private var height: CGFloat { alone ? 48 : 44 }

    private var hasWords: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var arrow: some View {
        Button(action: submit) {
            Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 36, height: 36).background(Theme.accent, in: Circle())
                .frame(width: height, height: height).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(send)
        .accessibilityIdentifier("dock.send")
    }
}
