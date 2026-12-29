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

    /// The story on the page: the one the player chose, or nil for the one played last.
    private(set) var story: Story.ID?
    private(set) var trouble: Trouble?
    private var table: TableStore?
    private var waiting: Task<Void, Never>?
    /// The table's server said that it does not know the table.
    private var forgotten = false
    /// The question to that server.
    private var asking: Task<Void, Never>?

    /// How long a table may take to say hello before the page says that it does not answer.
    private static let patience = Duration.seconds(10)

    var opening: Bool { table != nil }

    /// Opens `table` for `story`, and gives it to `arrived` once it shows something.
    func start(_ story: Story.ID, _ table: TableStore, arrived: @escaping (TableStore) -> Void) {
        stop()
        (self.story, self.table, trouble, forgotten) = (story, table, nil, false)
        table.phase(.active)
        waiting = Task {
            let end = await wait(for: table)
            guard !Task.isCancelled else { return }
            asking?.cancel()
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

    /// Lets go of a table on its way: the app left the screen, or the player went elsewhere.
    func stop() {
        waiting?.cancel()
        asking?.cancel()
        table?.stop()
        (waiting, asking, table) = (nil, nil, nil)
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
