import Foundation

/// The checkout, Quit, and what Settings shows (design §3.7, §3.8, §4 rules 2 and 4).
extension Launcher {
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
        guard !busy else { throw LauncherFailure.busy }
        busy = true
        defer { busy = false }
        try await Git(shell: shell, folder: settings.checkout).switchToMain()
        await lookAtCheckout(fetch: false)
    }

    /// Quit: stops the server this launcher started, never one it found (rule 4).
    public func quit() {
        if let pid = ownedServer, shell.alive(pid) { shell.interrupt(pid) }
        ownedServer = nil
    }

    /// The checkout's folder and the server's log, for Settings.
    public var checkoutFolder: URL { settings.checkout }
    public var logFile: URL { settings.log }

    /// The server running now, as its file says: its port and process id, for Settings.
    public var server: Admin.ServerFile? {
        guard let file = settings.home.read(), shell.alive(Int32(clamping: file.pid)) else { return nil }
        return file
    }

    /// Settings, the checkout's folder: the server this launcher started is stopped, since it serves
    /// the old one, and the folder changes only once it has ended. Not while another press is going,
    /// and without `consent.stopOutsideServer` (rule 4) not over tables that server holds (it throws
    /// `otherTables` with them, the menu's own included) nor over one whose tables cannot be read
    /// (`unreachable`).
    public func moveCheckout(to folder: URL, consent: Consent = Consent()) async throws {
        guard !busy else { throw LauncherFailure.busy }
        busy = true
        defer { busy = false }
        do {
            let held = try await tablesOnOwnServer()
            if !held.isEmpty, !consent.stopOutsideServer { throw LauncherFailure.otherTables(tables: held) }
        } catch LauncherFailure.unreachable where consent.stopOutsideServer {}
        if let pid = ownedServer, shell.alive(pid) { try await stopServer(pid) }
        ownedServer = nil
        forget()
        settings.checkout = folder
        checkout = nil
    }

    /// The first run's two facts (design §3.7): a checkout at the folder, and `cargo` on this Mac.
    public func preflight() async -> (checkout: Bool, cargo: Bool) {
        let checkout = FileManager.default.fileExists(atPath: settings.checkout.appendingPathComponent("Cargo.toml").path)
        let home = FileManager.default.homeDirectoryForCurrentUser
        let cargo = (try? await shell.run(["cargo", "--version"], in: home) { _ in }) == 0
        return (checkout, cargo)
    }
}
