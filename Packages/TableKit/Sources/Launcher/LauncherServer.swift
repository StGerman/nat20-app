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
    /// server on an older build is restarted: this launcher's own at once, one it found only with
    /// `consent.stopOutsideServer`.
    func server(built: Date, keeping menuTable: String?, consent: Consent) async throws -> any AdminAPI {
        if let file = settings.home.read(), shell.alive(Int32(clamping: file.pid)) {
            let admin = connect(file)
            if let list = try? await admin.tables() {
                let pid = Int32(clamping: file.pid)
                let own = pid == ownedServer
                let current = own ? (servedBuild ?? .distantPast) >= built : startedAfter(built)
                if current { return admin }
                if !own, !consent.stopOutsideServer { throw LauncherFailure.outsideServer(tables: list.tables) }
                let others = list.tables.filter { $0.id != menuTable }
                if own, !others.isEmpty, !consent.stopOutsideServer { throw LauncherFailure.otherTables(tables: others) }
                try await stopServer(pid)
            }
        }
        return try await startServer(built: built)
    }

    private func startServer(built: Date) async throws -> any AdminAPI {
        let argv = [settings.binary.path, "serve", "--repo", settings.checkout.path]
        let pid = try shell.start(argv, in: settings.checkout, log: settings.log)
        ownedServer = pid
        servedBuild = built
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

    private func stopServer(_ pid: Int32) async throws {
        shell.interrupt(pid)
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: settings.startWait)
        while shell.alive(pid), clock.now < deadline {
            try await Task.sleep(for: settings.poll)
        }
        if pid == ownedServer { ownedServer = nil }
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
    public func othersOnQuit() async -> [Admin.TableInfo] {
        guard let pid = ownedServer, shell.alive(pid), let admin = admin(), let list = try? await admin.tables() else { return [] }
        let mine: String? = if case .open(let opened) = state { opened.table.id } else { nil }
        return list.tables.filter { $0.id != mine }
    }

    /// The server log's last lines.
    func logTail() -> [String] {
        guard let data = try? Data(contentsOf: settings.log) else { return [] }
        let lines = (String(bytes: data, encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
        return Array(lines.suffix(12))
    }
}
