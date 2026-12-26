import SwiftUI

/// The one field where a player writes, in the dock (design §7.1) and in the arrivals book: their words,
/// and the arrow that sends them once there are any. The arrow stands inside the field at its last line,
/// so it takes the text no line and little width.
struct WordsField: View {
    @Binding var draft: Draft
    let placeholder: String
    /// What the arrow is called for a reader who cannot see it.
    let send: String
    /// Alone in the dock, while the player types: the glass is the field, with no ground of its own.
    var alone = false
    let typing: FocusState<Bool>.Binding
    /// The field's own name for the UI tests; the arrow's is this and `.send`.
    let id: String
    let submit: () -> Void

    var body: some View {
        // The same views either way, only their measures change: another view here would drop the keyboard.
        TextField(placeholder, text: $draft.text, axis: .vertical)
            .lineLimit(1...4)
            .padding(.leading, alone ? 18 : 14)
            .padding(.trailing, draft.hasWords ? height + 4 : 14)
            .padding(.vertical, alone ? 13 : 11)
            .frame(minHeight: height)
            .background(alone ? .clear : Theme.fill, in: RoundedRectangle(cornerRadius: 22))
            .focused(typing)
            .accessibilityIdentifier("\(id).field")
            .overlay(alignment: .bottomTrailing) {
                if draft.hasWords { arrow }
            }
    }

    /// One line of the field, and the side of the arrow's square: never under the 44 a finger needs.
    private var height: CGFloat { alone ? 48 : 44 }

    private var arrow: some View {
        Button(action: submit) {
            Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 36, height: 36).background(Theme.accent, in: Circle())
                .frame(width: height, height: height).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(send)
        .accessibilityIdentifier("\(id).send")
    }
}
