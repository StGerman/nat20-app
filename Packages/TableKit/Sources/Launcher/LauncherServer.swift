import Foundation

/// The build and the server (design §4 rules 1 and 4, §5).
extension Launcher {
    /// `cargo build --release --locked -p nat20-cli`, each line shown under the step; answers when
    /// the binary was built.
    func build(_ choice: Choice) async throws -> Date {
        let tail = Locked<[String]>([])
        let watch: @Sendable (String) -> Void = { line in
            tail.write { lines in
                lines.append(line)
                if lines.count > 40 { lines.removeFirst(lines.count - 40) }
            }
            Task { await self.show(line, for: choice) }
        }
        let argv = ["cargo", "build", "--release", "--locked", "-p", "nat20-cli"]
        let status = try await shell.run(argv, in: settings.checkout, line: watch)
        guard status == 0 else { throw LauncherFailure.build(log: Array(tail.read { $0 }.suffix(12))) }
        return built() ?? Date()
    }

    /// A server that answers on the current build: the one running, else one started here. A
    /// server on an older build is restarted, never over a game without consent: one it found only
    /// with `consent.stopOutsideServer`; its own at once when it holds the menu's table alone, the
    /// menu's game in play only with `consent.stopGame`, tables opened elsewhere only with
    /// `consent.stopOutsideServer`.
    func server(built: Date, consent: Consent) async throws -> any AdminAPI {
        if let file = settings.home.read(), shell.alive(Int32(clamping: file.pid)) {
            let admin = connect(file)
            guard let list = try? await admin.tables() else { throw LauncherFailure.unreachable }
            let pid = Int32(clamping: file.pid)
            let own = pid == ownedServer
            let current = own ? (servedBuild ?? .distantPast) >= built : startedAfter(built)
            if current { return admin }
            try allowRestart(list.tables, own: own, menuTable: file.pid == tableServer ? table?.table.id : nil, consent: consent)
            try await stopServer(pid)
            if file.pid == tableServer { forget() }
        }
        // One this launcher started that never answered holds no table anyone reached; one that did
        // but whose file cannot be read now may hold games.
        if let pid = ownedServer, shell.alive(pid) {
            guard pid == unready else { throw LauncherFailure.unreachable }
            try await stopServer(pid)
        }
        return try await startServer(built: built)
    }

    private func allowRestart(_ tables: [Admin.TableInfo], own: Bool, menuTable: String?, consent: Consent) throws {
        if !own, !consent.stopOutsideServer { throw LauncherFailure.outsideServer(tables: tables) }
        if let mine = tables.first(where: { $0.id == menuTable }), mine.state == .playing, !allowsStop(consent) {
            throw LauncherFailure.inPlay(title: mine.title, generation: generation)
        }
        let others = tables.filter { $0.id != menuTable }
        if own, !others.isEmpty, !consent.stopOutsideServer { throw LauncherFailure.otherTables(tables: others) }
    }

    private func startServer(built: Date) async throws -> any AdminAPI {
        let argv = [settings.binary.path, "serve", "--repo", settings.checkout.path]
        let pid = try shell.start(argv, in: settings.checkout, log: settings.log)
        (ownedServer, unready, servedBuild) = (pid, pid, built)
        do {
            let admin = try await answering(pid)
            unready = nil
            return admin
        } catch {
            if shell.alive(pid) { try await stopServer(pid) }
            if pid == ownedServer { (ownedServer, unready) = (nil, nil) }
            throw error
        }
    }

    /// Waits for the server `pid` to write its file and answer `/admin`.
    private func answering(_ pid: Int32) async throws -> any AdminAPI {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: settings.startWait)
        while clock.now < deadline {
            try checkCancelled()
            if let file = settings.home.read(), Int32(clamping: file.pid) == pid {
                let admin = connect(file)
                if (try? await admin.tables()) != nil { return admin }
            }
            guard shell.alive(pid) else { break }
            try await Task.sleep(for: settings.poll)
        }
        throw LauncherFailure.serverDidNotStart(log: logTail())
    }

    /// Ctrl+C's signal, then waits for the process to end; one that will not end keeps its place.
    func stopServer(_ pid: Int32) async throws {
        shell.interrupt(pid)
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: settings.startWait)
        while shell.alive(pid), clock.now < deadline {
            try? await Task.sleep(for: settings.poll)
        }
        if shell.alive(pid) { throw LauncherFailure.serverWillNotStop(pid: pid) }
        if pid == ownedServer { ownedServer = nil }
        if pid == unready { unready = nil }
    }

    /// Whether the server file was written after `built`: a server found running started then.
    private func startedAfter(_ built: Date) -> Bool {
        let written = try? FileManager.default.attributesOfItem(atPath: settings.home.file.path)[.modificationDate] as? Date
        return (written ?? .distantPast) >= built
    }

    private func built() -> Date? {
        try? FileManager.default.attributesOfItem(atPath: settings.binary.path)[.modificationDate] as? Date
    }

    private func show(_ line: String, for choice: Choice) {
        if case .opening(.building, let now, _) = state, now == choice { set(.opening(.building, choice, line: line)) }
    }

    /// The tables Quit would end beside the menu's own: those on the server this launcher started.
    /// Throws `unreachable` when that server runs but its tables cannot be read.
    public func othersOnQuit() async throws -> [Admin.TableInfo] {
        try await tablesOnOwnServer().filter { $0.id != table?.table.id }
    }

    /// Every table the server this launcher started holds, the menu's own included; empty when it runs
    /// none. Throws `unreachable` when it runs but its tables cannot be read: never taken as none.
    public func tablesOnOwnServer() async throws -> [Admin.TableInfo] {
        guard let pid = ownedServer, shell.alive(pid) else { return [] }
        guard let file = settings.home.read(), Int32(clamping: file.pid) == pid, let list = try? await connect(file).tables() else {
            throw LauncherFailure.unreachable
        }
        return list.tables
    }

    /// The server log's last lines.
    func logTail() -> [String] {
        guard let data = try? Data(contentsOf: settings.log) else { return [] }
        let lines = (String(bytes: data, encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
        return Array(lines.suffix(12))
    }
}
