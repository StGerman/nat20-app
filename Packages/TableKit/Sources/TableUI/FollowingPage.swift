import SwiftUI

/// The title page of the adventure that follows at this table (CON-156): it stands over the whole table once
/// the reader has turned the last page of the one before. A tap anywhere opens the adventure; the button says
/// so, as a bare title is taken for a page that loads. Then the hairline draws until the new table shows.
struct FollowingPage: View {
    let title: String
    let state: TableViewState
    let words: TableWords
    let actions: TableActions

    var body: some View {
        TitlePage(name: title, line: "", busy: state.goingOn) {
            OneWayButton(mark: .bookOpen, word: words.turnPage, go: goOn)
                .disabled(state.goingOn)
                .accessibilityIdentifier("following.open")
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: goOn)
        .overlay(alignment: .topLeading) {
            LeaveButton(words: words, leave: actions.leave).foregroundStyle(Theme.ink).padding(.horizontal, 12)
        }
    }

    private func goOn() {
        guard !state.goingOn else { return }
        state.goingOn = true
        actions.goOn()
    }
}
