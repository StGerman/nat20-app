import Foundation

/// The menu's one state and the steps behind it (design §4, §5): every line of the window and
/// every tool for Claude (§5.1) calls this actor, so both follow the same rules.
public actor Launcher {
    public private(set) var state: LauncherState = .idle
    /// The checkout as last looked at.
    public private(set) var checkout: CheckoutState?
    let settings: LauncherSettings
    let shell: any Shell
    let connect: @Sendable (Admin.ServerFile) -> any AdminAPI
    /// The server this launcher started, by its process id (rule 4): the only one it stops unasked.
    var ownedServer: Int32?
    /// When the binary the owned server runs was built.
    var servedBuild: Date?
    private var opening: Task<Admin.TableOpened, any Error>?
    private var watchers: [@Sendable (LauncherState) -> Void] = []

    public init(
        settings: LauncherSettings, shell: any Shell = ProcessShell(),
        connect: @escaping @Sendable (Admin.ServerFile) -> any AdminAPI = { AdminClient(server: $0) }
    ) {
        self.settings = settings
        self.shell = shell
        self.connect = connect
    }

    /// Calls `watcher` with every new state.
    public func watch(_ watcher: @escaping @Sendable (LauncherState) -> Void) {
        watchers.append(watcher)
        watcher(state)
    }

    /// Pulls, builds, starts the server when it must and opens `choice` (rule 1). With a table of
    /// the menu's open, that table is stopped first: at once when its game has not begun or has
    /// ended, only with `consent.stopGame` when it is in play.
    @discardableResult
    public func open(_ choice: Choice, consent: Consent = Consent()) async throws -> Admin.TableOpened {
        if case .opening = state { throw LauncherFailure.busy }
        var previous: Admin.TableOpened?
        if case .open(let current) = state {
            previous = current
            if let now = try? await refreshed(current), now.table.state == .playing, !consent.stopGame {
                throw LauncherFailure.inPlay(title: now.table.title)
            }
        }
        let work = Task { try await self.steps(choice, replacing: previous, consent: consent) }
        opening = work
        do {
            let opened = try await work.value
            opening = nil
            set(.open(opened))
            return opened
        } catch {
            opening = nil
            let failure = LauncherFailure.of(error, cancelled: work.isCancelled)
            set(.failed(failure))
            throw failure
        }
    }

    /// Stops the opening in hand before its next step.
    public func cancel() {
        opening?.cancel()
    }

    /// Stops the menu's table: only with `consent.stopGame` while its game is in play.
    public func stop(consent: Consent = Consent()) async throws {
        guard case .open(let current) = state else { throw LauncherFailure.noTable }
        guard let admin = admin() else {
            set(.idle)
            return
        }
        if let now = try? await admin.table(current.table.id) {
            if now.table.state == .playing, !consent.stopGame { throw LauncherFailure.inPlay(title: now.table.title) }
            _ = try? await admin.stop(current.table.id)
        }
        set(.idle)
    }

    /// Looks at the menu's table again (rule 7): its state, whether a phone sits, the saved hero.
    /// A table the server no longer holds returns the menu to its list.
    @discardableResult
    public func refresh() async -> LauncherState {
        if case .open(let current) = state {
            if let now = try? await refreshed(current) {
                set(.open(now))
            } else {
                set(.idle)
            }
        }
        return state
    }

    /// Looks at the checkout: fetches `main` when `fetch`, for the small print.
    @discardableResult
    public func lookAtCheckout(fetch: Bool) async -> CheckoutState? {
        let git = Git(shell: shell, folder: settings.checkout)
        if fetch { _ = await git.fetch() }
        checkout = try? await git.state()
        return checkout
    }

    /// "Switch to main": only on a clean checkout (rule 2).
    public func switchToMain() async throws {
        try await Git(shell: shell, folder: settings.checkout).switchToMain()
        await lookAtCheckout(fetch: false)
    }

    /// Quit: stops the server this launcher started, never one it found (rule 4).
    public func quit() {
        if let pid = ownedServer, shell.alive(pid) { shell.interrupt(pid) }
        ownedServer = nil
    }

    /// The `/admin` of the server running now; nil when none answers to the server file.
    func admin() -> (any AdminAPI)? {
        guard let file = settings.home.read(), shell.alive(Int32(clamping: file.pid)) else { return nil }
        return connect(file)
    }

    func set(_ new: LauncherState) {
        state = new
        for watcher in watchers { watcher(new) }
    }

    private func refreshed(_ current: Admin.TableOpened) async throws -> Admin.TableOpened {
        guard let admin = admin() else { throw LauncherFailure.noTable }
        return try await admin.table(current.table.id)
    }

    private func steps(_ choice: Choice, replacing previous: Admin.TableOpened?, consent: Consent) async throws -> Admin.TableOpened {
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
        if let previous { try await close(previous, on: admin, consent: consent) }
        return try await openTable(choice, on: admin)
    }

    /// Stops the table the new one replaces: a game begun since the press still needs consent.
    private func close(_ previous: Admin.TableOpened, on admin: any AdminAPI, consent: Consent) async throws {
        guard let now = try? await admin.table(previous.table.id) else { return }
        if now.table.state == .playing, !consent.stopGame { throw LauncherFailure.inPlay(title: now.table.title) }
        _ = try? await admin.stop(previous.table.id)
    }

    private func openTable(_ choice: Choice, on admin: any AdminAPI) async throws -> Admin.TableOpened {
        do {
            return try await admin.open(choice.source)
        } catch AdminFailure.refused(let refusal) {
            throw LauncherFailure.refused(refusal)
        }
    }

    func checkCancelled() throws {
        if Task.isCancelled { throw LauncherFailure.cancelled }
    }
}
