import ArtCache
import Stories
import SwiftUI
import TableLink

/// Going back to a story (nat20-table `docs/design/your-stories-design.md` §4; spec Y3, Y4): the table is opened
/// while the story's page stays, and takes the screen once it has something to show. A table that does not
/// answer leaves the player on the page, which says so.
@MainActor @Observable
final class GoingBack {
    enum Trouble: Equatable {
        /// Nothing answered: the Mac sleeps, or is off, or out of reach.
        case unanswered
        /// The server is there and knows the table, whose story it could not open.
        case unopened
        /// The server is there and does not know the table.
        case gone
    }

    /// The story on the page: the one the player chose, or nil for the one played last.
    private(set) var story: Story.ID?
    private(set) var trouble: Trouble?
    private var table: TableStore?
    private var waiting: Task<Void, Never>?
    private var arrived: (TableStore) -> Void = { _ in }
    private var failed: () -> Void = {}
    /// What the table's server said of the table.
    private var word = ArtCache.Word.none
    /// The question to that server.
    private var asking: Task<Void, Never>?

    /// How long a table may take to say hello before the page says that it does not answer.
    private static let patience = Hooks.wait ?? .seconds(10)

    var opening: Bool { table != nil }

    /// Opens `table` for `story`, and gives it to `arrived` once it shows something; `failed` hears that it did
    /// not open, when `trouble` says why.
    func start(_ story: Story.ID, _ table: TableStore, arrived: @escaping (TableStore) -> Void, failed: @escaping () -> Void = {}) {
        stop()
        (self.story, self.table, self.arrived, self.failed, trouble) = (story, table, arrived, failed, nil)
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
        word = .none
        waiting = Task {
            let end = await wait(for: table)
            guard !Task.isCancelled else { return }
            rest()
            self.table = nil
            if let end {
                table.stop()
                trouble = end
                failed()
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
                    let said = await table.art.word()
                    if !Task.isCancelled { word = said }
                }
            }
            if word == .forgotten { return .gone }
            if ContinuousClock.now > deadline { return word == .known ? .unopened : .unanswered }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }
}

/// Tells a table on its way when the app goes out of the front and comes back, on a screen that is not Your
/// stories: the next adventure's title page.
struct OnItsWay: ViewModifier {
    let back: GoingBack
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content.onChange(of: phase) { _, now in back.phase(now) }
    }
}
