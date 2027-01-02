import ArtCache
import Cloud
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
        /// The lobby did not answer.
        case noLobby
        /// The lobby has no room for another table now.
        case busy
        /// No table the lobby has can talk to this build of the app and open the story.
        case oldApp
        /// The lobby does not know the player: a sign-in comes first.
        case nobody
        /// The visit to the arrivals book was lost with its table, before the hero was ready.
        case unfinished

        /// What a call to the lobby came to.
        init(_ failure: any Error) {
            switch failure as? LobbyFailure {
            case .unreachable: self = .noLobby
            case .refused(.noStory): self = .gone
            case .refused(.hostBusy), .refused(.tooMany): self = .busy
            case .refused(.otherBuild): self = .oldApp
            case .refused(.noAccount), .refused(.badSignIn): self = .nobody
            default: self = .unopened
            }
        }
    }

    /// The story on the page: the one the player chose, or nil for the one played last.
    private(set) var story: Story.ID?
    private(set) var trouble: Trouble?
    private var table: TableStore?
    /// The lobby is asked for the table.
    private var calling: Task<Void, Never>?
    /// The app is in front, where a table may open its sockets.
    private var front = true
    private var waiting: Task<Void, Never>?
    private var arrived: (TableStore) -> Void = { _ in }
    private var failed: () -> Void = {}
    /// What the table's server said of the table.
    private var word = ArtCache.Word.none
    /// The question to that server.
    private var asking: Task<Void, Never>?

    /// How long a table may take to say hello before the page says that it does not answer.
    private static let patience = Hooks.wait ?? .seconds(10)
    /// The same for a table in the cloud, which the phone finds through the relay.
    private static let patienceAway = Hooks.wait ?? .seconds(30)

    var opening: Bool { table != nil || calling != nil }

    /// Opens `table` for `story`, and gives it to `arrived` once it shows something; `failed` hears that it did
    /// not open, when `trouble` says why.
    func start(_ story: Story.ID, _ table: TableStore, arrived: @escaping (TableStore) -> Void, failed: @escaping () -> Void = {}) {
        stop()
        (self.story, self.table, self.arrived, self.failed, trouble) = (story, table, arrived, failed, nil)
        phase(.active)
    }

    /// The same for a table in the cloud, which `asking` gets from the lobby first; `story` is nil for one that
    /// has no page yet.
    func start(
        _ story: Story.ID?, asking: @escaping @MainActor () async throws -> TableStore, arrived: @escaping (TableStore) -> Void,
        failed: @escaping () -> Void = {}
    ) {
        stop()
        (self.story, self.arrived, self.failed, trouble) = (story, arrived, failed, nil)
        calling = Task {
            do {
                let table = try await asking()
                guard !Task.isCancelled else { return table.stop() }
                (calling, self.table) = (nil, table)
                if front { phase(.active) }
            } catch {
                guard !Task.isCancelled else { return }
                (calling, trouble) = (nil, Trouble(error))
                failed()
            }
        }
    }

    /// Out of the front a table on its way rests as any other: its calls finish in the background's time.
    /// In front again it is waited for from the start.
    func phase(_ phase: ScenePhase) {
        front = phase != .background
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
        calling?.cancel()
        calling = nil
        table?.stop()
        table = nil
    }

    private func rest() {
        waiting?.cancel()
        asking?.cancel()
        (waiting, asking) = (nil, nil)
    }

    /// The page is the one of `story`, which is not at a table any more, and says why; nil on the New story page.
    func stay(at story: Story.ID?, because trouble: Trouble) {
        stop()
        (self.story, self.trouble) = (story, trouble)
    }

    /// The page is again the one of the story played last.
    func forget() {
        stop()
        (story, trouble) = (nil, nil)
    }

    /// Nil once the table shows something, a refusal and a fault too: those have their own notice.
    private func wait(for table: TableStore) async -> Trouble? {
        let deadline = ContinuousClock.now + (table.cloud == nil ? Self.patience : Self.patienceAway)
        while !Task.isCancelled {
            if table.screen != nil || table.fault != nil || table.seatState == .replaced { return nil }
            if table.seatState == .offline, asking == nil {
                // Beside the clock: over a line that is down the question waits with everything else.
                asking = Task {
                    let said = await table.art.word()
                    if !Task.isCancelled { word = said }
                }
            }
            // The lobby has just given the way to a table in the cloud: one that does not open is not a story gone.
            if word == .forgotten { return table.cloud == nil ? .gone : .unopened }
            if ContinuousClock.now > deadline { return word == .known || table.cloud != nil ? .unopened : .unanswered }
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
