import Stories
import SwiftUI
import TableLink

/// Going back to a story (nat20-table `docs/design/your-stories-design.md` §4, L6): the table is opened
/// while the story's page stays, and takes the screen once it has something to show. A table that does not
/// answer leaves the player on the page, which says so.
@MainActor @Observable
final class GoingBack {
    enum Trouble: Equatable {
        /// Nothing answered: the Mac sleeps, or is off, or out of reach.
        case unanswered
        /// The server is there and does not know the table.
        case gone
    }

    /// The story on the page: the one the player chose, or nil for the one played last. Kept whole, as it
    /// leaves the list when its table's first word is that it is over, and the page stays until then.
    private(set) var story: Story?
    private(set) var trouble: Trouble?
    private var table: TableStore?
    private var waiting: Task<Void, Never>?
    private var arrived: (TableStore) -> Void = { _ in }
    /// The table's server said that it does not know the table.
    private var forgotten = false
    /// The question to that server.
    private var asking: Task<Void, Never>?

    /// How long a table may take to say hello before the page says that it does not answer.
    private static let patience = Hooks.wait ?? .seconds(10)

    var opening: Bool { table != nil }

    /// Opens `table` for `story`, and gives it to `arrived` once it shows something.
    func start(_ story: Story, _ table: TableStore, arrived: @escaping (TableStore) -> Void) {
        stop()
        (self.story, self.table, self.arrived, trouble) = (story, table, arrived, nil)
        phase(.active)
    }

    /// Out of the front a table on its way rests as any other: its calls finish in the background's time.
    /// In front again it is waited for from the start.
    func phase(_ phase: ScenePhase) {
        guard let table else { return }
        table.phase(phase)
        if phase == .background { rest() }
        if phase == .active, waiting == nil { watch(table) }
    }

    private func watch(_ table: TableStore) {
        forgotten = false
        waiting = Task {
            let end = await wait(for: table)
            guard !Task.isCancelled else { return }
            rest()
            self.table = nil
            if let end {
                table.stop()
                trouble = end
            } else {
                self.story = nil
                arrived(table)
            }
        }
    }

    /// Lets go of a table on its way: the player went elsewhere.
    func stop() {
        rest()
        table?.stop()
        table = nil
    }

    private func rest() {
        waiting?.cancel()
        asking?.cancel()
        (waiting, asking) = (nil, nil)
    }

    /// The page is again the one of the story played last.
    func forget() {
        stop()
        (story, trouble) = (nil, nil)
    }

    /// Nil once the table shows something, a refusal and a fault too: those have their own notice.
    private func wait(for table: TableStore) async -> Trouble? {
        let deadline = ContinuousClock.now + Self.patience
        while !Task.isCancelled {
            if table.screen != nil || table.fault != nil || table.seatState == .replaced { return nil }
            if table.seatState == .offline, asking == nil {
                // Beside the clock: over a line that is down the question waits with everything else.
                asking = Task {
                    let gone = await table.art.isForgotten()
                    if gone, !Task.isCancelled { forgotten = true }
                }
            }
            if forgotten { return .gone }
            if ContinuousClock.now > deadline { return .unanswered }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }
}
