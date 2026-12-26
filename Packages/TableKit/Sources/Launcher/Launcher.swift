import Foundation

/// The menu's one state and the steps behind it (design §4, §5): every line of the window and
/// every tool for Claude (§5.1) calls this actor, so both follow the same rules.
public actor Launcher {
    public private(set) var state: LauncherState = .idle
    /// The checkout as last looked at.
    public internal(set) var checkout: CheckoutState?
    /// The menu's table while it runs, kept apart from what the window shows: an opening that fails
    /// leaves it here, still the one to stop or replace.
    public private(set) var table: Admin.TableOpened?
    /// What `table` was opened as.
    private(set) var opened: Choice?
    /// Whether the opening in hand, or the table open, was asked for by one of Claude's tools (rule 6).
    public private(set) var askedByClaude = false
    /// The process id of the server that holds `table`: table ids are per server.
    var tableServer: Int?
    var settings: LauncherSettings
    let shell: any Shell
    let connect: @Sendable (Admin.ServerFile) -> any AdminAPI
    /// The server this launcher started, by its process id (rule 4): the only one it stops unasked.
    var ownedServer: Int32?
    /// When the binary the owned server runs was built.
    var servedBuild: Date?
    /// Held from the first line of an opening or a stop to its last, so two never overlap.
    /// Counts the menu's tables: one more each time an opening gives it a new one.
    public private(set) var generation = 0
    /// The server this launcher started that has not answered yet, until it does or ends.
    var unready: Int32?
    /// One press at a time: an opening, a stop, a Settings change.
    var busy = false
    private var opening: Task<Admin.TableOpened, any Error>?
    private var watchers: [@Sendable (LauncherSnapshot) -> Void] = []

    public init(
        settings: LauncherSettings, shell: any Shell = ProcessShell(),
        connect: @escaping @Sendable (Admin.ServerFile) -> any AdminAPI = { AdminClient(server: $0) }
    ) {
        self.settings = settings
        self.shell = shell
        self.connect = connect
    }

    /// Calls `watcher` with every new state, read together with what goes with it.
    public func watch(_ watcher: @escaping @Sendable (LauncherSnapshot) -> Void) {
        watchers.append(watcher)
        watcher(snapshot)
    }

    private var snapshot: LauncherSnapshot {
        LauncherSnapshot(
            state: state, generation: generation, askedByClaude: askedByClaude,
            gameGoesOn: table.map { $0.table.state != .ended } ?? false)
    }

    /// Pulls, builds, starts the server when it must and opens `choice` (rule 1). The menu's table,
    /// if one runs, is stopped first: at once when its game has not begun or has ended, only with
    /// `consent.stopGame` when it is in play.
    @discardableResult
    public func open(_ choice: Choice, consent: Consent = Consent(), byClaude: Bool = false) async throws -> Admin.TableOpened {
        guard !busy else { throw LauncherFailure.busy }
        busy = true
        defer { busy = false }
        if let table, let now = try? await look(table.table.id), now.table.state == .playing, !allowsStop(consent) {
            throw LauncherFailure.inPlay(title: now.table.title, generation: generation)
        }
        askedByClaude = byClaude
        let work = Task { try await self.steps(choice, consent: consent) }
        opening = work
        defer { opening = nil }
        do {
            let opened = try await work.value
            (table, self.opened) = (opened, choice)
            generation += 1
            tableServer = settings.home.read()?.pid
            set(.open(opened))
            return opened
        } catch {
            let failure = LauncherFailure.of(error, cancelled: work.isCancelled)
            set(.failed(failure))
            throw failure
        }
    }

    /// Stops the opening in hand before its next step.
    public func cancel() {
        opening?.cancel()
    }

    /// Leaves a failure's screen: back to the menu's table if one still runs, else the list.
    public func dismiss() {
        guard case .failed = state else { return }
        set(table.map { .open($0) } ?? .idle)
    }

    /// Stops the menu's table: only with `consent.stopGame` while its game is in play. A table the
    /// server no longer holds is forgotten; one that cannot be looked at stays.
    public func stop(consent: Consent = Consent()) async throws {
        guard let table else { throw LauncherFailure.noTable }
        guard !busy else { throw LauncherFailure.busy }
        busy = true
        defer { busy = false }
        guard let admin = tableAdmin() else { return forget() }
        guard let now = try await look(table.table.id, on: admin) else { return forget() }
        if now.table.state == .playing, !allowsStop(consent) {
            throw LauncherFailure.inPlay(title: now.table.title, generation: generation)
        }
        try await remove(table.table.id, on: admin)
        forget()
    }

    /// Looks at the menu's table again (rule 7): its state, whether a phone sits, the saved hero.
    /// A table its server no longer holds, or whose server stopped, returns the menu to its list; a
    /// look that fails changes nothing, and one that comes back after another press is dropped.
    @discardableResult
    public func refresh() async -> LauncherState {
        guard case .open(let shown) = state else { return state }
        let id = shown.table.id
        guard let admin = tableAdmin() else {
            forget()
            return state
        }
        let now: Admin.TableOpened?
        do {
            now = try await look(id, on: admin)
        } catch {
            return state
        }
        guard case .open(let still) = state, still.table.id == id else { return state }
        if let now {
            table = now
            set(.open(now))
        } else {
            forget()
        }
        return state
    }

    /// The `/admin` of the server running now; nil when none answers to the server file.
    func admin() -> (any AdminAPI)? {
        guard let file = settings.home.read(), shell.alive(Int32(clamping: file.pid)) else { return nil }
        return connect(file)
    }

    /// The `/admin` of the server that holds the menu's table; nil once that server is gone.
    func tableAdmin() -> (any AdminAPI)? {
        guard let file = settings.home.read(), file.pid == tableServer, shell.alive(Int32(clamping: file.pid)) else { return nil }
        return connect(file)
    }

    /// The table `id` now; nil when the server says it holds none. Any other failure is thrown.
    func look(_ id: String, on admin: (any AdminAPI)? = nil) async throws -> Admin.TableOpened? {
        guard let admin = admin ?? tableAdmin() else { return nil }
        do {
            return try await admin.table(id)
        } catch AdminFailure.refused(let refusal) where refusal.code == .notFound {
            return nil
        } catch {
            throw LauncherFailure.unreachable
        }
    }

    /// `DELETE` the table `id`; one already gone counts as stopped.
    func remove(_ id: String, on admin: any AdminAPI) async throws {
        do {
            _ = try await admin.stop(id)
        } catch AdminFailure.refused(let refusal) where refusal.code == .notFound {
            return
        } catch {
            throw LauncherFailure.unreachable
        }
    }

    /// Whether `consent` lets a game in play stop: given, and for the table the menu holds now.
    func allowsStop(_ consent: Consent) -> Bool {
        consent.stopGame && (consent.generation ?? generation) == generation
    }

    /// The menu's table is gone: the window goes back to the list from the table or from a failure
    /// that kept it, never from an opening.
    func forget() {
        table = nil
        opened = nil
        tableServer = nil
        switch state {
        case .open, .failed: set(.idle)
        case .idle, .opening: break
        }
    }

    func set(_ new: LauncherState) {
        state = new
        let seen = snapshot
        for watcher in watchers { watcher(seen) }
    }

    private func steps(_ choice: Choice, consent: Consent) async throws -> Admin.TableOpened {
        set(.opening(.pulling, choice, line: nil))
        let git = Git(shell: shell, folder: settings.checkout)
        let reached = await git.fetch()
        await git.fastForward(try await git.state())
        checkout = try await git.state()
        try checkCancelled()
        set(.opening(.building, choice, line: reached ? nil : "Could not reach GitHub: building what is here"))
        let built = try await build(choice)
        try checkCancelled()
        set(.opening(.starting, choice, line: nil))
        let admin = try await server(built: built, consent: consent)
        try checkCancelled()
        set(.opening(.opening, choice, line: nil))
        try await closeTable(consent: consent)
        do {
            return try await admin.open(choice.source)
        } catch AdminFailure.refused(let refusal) {
            throw LauncherFailure.refused(refusal)
        }
    }

    /// Stops the table the new one replaces: a game begun since the press still needs consent.
    private func closeTable(consent: Consent) async throws {
        guard let table else { return }
        guard let admin = tableAdmin(), let now = try await look(table.table.id, on: admin) else { return forget() }
        if now.table.state == .playing, !allowsStop(consent) {
            throw LauncherFailure.inPlay(title: now.table.title, generation: generation)
        }
        try await remove(table.table.id, on: admin)
        forget()
    }

    func checkCancelled() throws {
        if Task.isCancelled { throw LauncherFailure.cancelled }
    }
}
