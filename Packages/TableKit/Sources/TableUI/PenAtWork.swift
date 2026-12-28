import Screen
import SwiftUI

/// Gives the pen what the table tells (decision 46), and the next row when one is done.
struct PenAtWork: ViewModifier {
    let screen: Screen
    let state: TableViewState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// What makes the story another one: what was told, answered or held back, and the coming line.
    private struct Told: Equatable {
        let seq, next, fresh, toldBefore: Int
        let coming: String?
        let heldFrom: Int?

        init(_ screen: Screen, heldFrom: Int?) {
            (seq, next, fresh, toldBefore) = (screen.view.seq, screen.view.next, screen.view.fresh, screen.toldBefore)
            (coming, self.heldFrom) = (screen.view.coming?.text, heldFrom)
        }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: reduceMotion || voiceOver, initial: true) { _, whole in
                state.wholeRows = whole
                tell()
            }
            .onChange(of: Told(screen, heldFrom: state.held(screen)), initial: true) { tell() }
            .onChange(of: state.speed) { tell() }
            .task(id: state.pen.until) {
                guard let until = state.pen.until else { return }
                try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow)))
                if !Task.isCancelled { state.turnToNext() }
            }
            .task(id: state.pen.until) { await state.scratch() }
    }

    private func tell() { state.hear(screen) }
}
