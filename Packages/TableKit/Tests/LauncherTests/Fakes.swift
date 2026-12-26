import Foundation

@testable import Launcher

/// A Mac where nothing real runs: `git` answers as a clean `main`, `cargo` as told, and `nat20 serve`
/// writes its server file into the test's home folder.
final class FakeShell: Shell {
    let calls = Locked<[[String]]>([])
    let living = Locked<Set<Int32>>([])
    let interrupted = Locked<[Int32]>([])
    let home: ServerHome
    /// cargo's exit status and the lines it prints.
    let build: Locked<(status: Int32, lines: [String])>
    /// Called on every cargo build, before it answers: a test touches the binary here.
    let onBuild: @Sendable () -> Void
    /// Whether `nat20 serve` writes its server file (false: a server that never answers).
    let serves: Bool
    /// Commands that exit 1, by their words joined with spaces (`git switch --quiet main`).
    let failing = Locked<Set<String>>([])
    /// A server that ignores Ctrl+C.
    let stubborn = Locked(false)
    /// The branch `git rev-parse` names.
    let branch = Locked("main")
    /// Runs during the next cargo build, as a phone sitting down mid-build does.
    let duringBuild = Locked<(@Sendable () -> Void)?>(nil)
    private let nextPid = Locked<Int32>(500)

    init(home: ServerHome, build: (Int32, [String]) = (0, []), serves: Bool = true, onBuild: @escaping @Sendable () -> Void = {}) {
        self.home = home
        self.build = Locked(build)
        self.serves = serves
        self.onBuild = onBuild
    }

    func run(_ argv: [String], in folder: URL, line: @escaping @Sendable (String) -> Void) async throws -> Int32 {
        calls.write { $0.append(argv) }
        if failing.read({ $0.contains(argv.joined(separator: " ")) }) { return 1 }
        if argv.first == "cargo" {
            onBuild()
            duringBuild.write { hook in
                hook?()
                hook = nil
            }
            let (status, lines) = build.read { $0 }
            lines.forEach(line)
            return status
        }
        gitLines(argv).forEach(line)
        return 0
    }

    func start(_ argv: [String], in folder: URL, log: URL) throws -> Int32 {
        calls.write { $0.append(argv) }
        let pid = nextPid.write { pid in
            pid += 1
            return pid
        }
        living.write { _ = $0.insert(pid) }
        if serves { try writeServerFile(pid: pid, into: home) }
        return pid
    }

    func alive(_ pid: Int32) -> Bool { living.read { $0.contains(pid) } }

    func interrupt(_ pid: Int32) {
        interrupted.write { $0.append(pid) }
        if stubborn.read({ $0 }) { return }
        living.write { _ = $0.remove(pid) }
    }

    /// The programs run, by their first two words (`git fetch`, `cargo build`, `…/nat20 serve`).
    var programs: [String] {
        calls.read { $0 }.map { argv in
            let name = URL(fileURLWithPath: argv.first ?? "").lastPathComponent
            return ([name] + argv.dropFirst().prefix(1)).joined(separator: " ")
        }
    }

    private func gitLines(_ argv: [String]) -> [String] {
        switch Array(argv.dropFirst()) {
        case ["rev-parse", "--abbrev-ref", "HEAD"]: [branch.read { $0 }]
        case ["rev-parse", "--short", "HEAD"]: ["abc1234"]
        case ["rev-list", "--count", "HEAD..origin/main"]: ["0"]
        default: []
        }
    }
}

func writeServerFile(pid: Int32, into home: ServerHome, written: Date? = nil) throws {
    try FileManager.default.createDirectory(at: home.folder, withIntermediateDirectories: true)
    let file = Admin.ServerFile(pid: Int(pid), port: 4100, token: "admin-token")
    try JSONEncoder().encode(file).write(to: home.file)
    if let written {
        try FileManager.default.setAttributes([.modificationDate: written], ofItemAtPath: home.file.path)
    }
}

/// A table server's `/admin` that holds its tables in memory.
final class FakeAdmin: AdminAPI {
    let tables = Locked<[String: Admin.TableOpened]>([:])
    let stopped = Locked<[String]>([])
    let opened = Locked<[Admin.TableSource]>([])
    let refusal = Locked<Admin.AdminError?>(nil)
    /// Every look at a table fails as a dropped connection does.
    let unreachable = Locked(false)

    func tables() async throws -> Admin.TableList {
        if unreachable.read({ $0 }) { throw AdminFailure.unreachable }
        return Admin.TableList(tables: tables.read { $0.values.map(\.table).sorted { $0.id < $1.id } })
    }

    func open(_ source: Admin.TableSource) async throws -> Admin.TableOpened {
        if let refused = refusal.read({ $0 }) { throw AdminFailure.refused(refused) }
        opened.write { $0.append(source) }
        let made = tables.write { tables in
            let id = "t\(tables.count + 1)"
            let info = Admin.TableInfo(id: id, kind: .adventure, seated: false, state: .waiting, title: "The Silent Mill")
            let table = Admin.TableOpened(link: "fineprint://table?table=\(id)", table: info)
            tables[id] = table
            return table
        }
        return made
    }

    func table(_ id: String) async throws -> Admin.TableOpened {
        if unreachable.read({ $0 }) { throw AdminFailure.unreachable }
        guard let table = tables.read({ $0[id] }) else {
            throw AdminFailure.refused(Admin.AdminError(code: .notFound, message: "No table \(id)."))
        }
        return table
    }

    func stop(_ id: String) async throws -> Admin.TableStopped {
        stopped.write { $0.append(id) }
        tables.write { $0[id] = nil }
        return Admin.TableStopped(id: id)
    }

    func adventures() async throws -> Admin.AdventureList {
        Admin.AdventureList(adventures: [Admin.AdventureInfo(hero: "bren", id: "the_silent_mill", title: "The Silent Mill")])
    }

    func heroes() async throws -> Admin.HeroList {
        let korney = Admin.HeroInfo(
            face: false, id: "korney", level: 2, name: "Korney", species: "satyr", trade: "bard", written: "2026-12-18")
        return Admin.HeroList(heroes: [korney])
    }

    func face(_ id: String) async throws -> Data? { id == "bren" ? Data([0xFF, 0xD8]) : nil }

    func doodle(_ id: String) async throws -> Data? { ["bren", "korney"].contains(id) ? Data(id.utf8) : nil }

    /// Sets the game at table `id` going, as a phone sitting does.
    func play(_ id: String) {
        tables.write { tables in
            guard let now = tables[id] else { return }
            let info = Admin.TableInfo(id: id, kind: now.table.kind, seated: true, state: .playing, title: now.table.title)
            tables[id] = Admin.TableOpened(link: now.link, table: info)
        }
    }
}

/// A launcher on a temporary checkout and home, with a fake Mac and a fake server.
struct Bench {
    let root: URL
    let shell: FakeShell
    let admin = FakeAdmin()
    let launcher: Launcher

    init(build: (Int32, [String]) = (0, []), serves: Bool = true, rebuilds: Bool = false) throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("launcher-\(UUID().uuidString)")
        let checkout = root.appendingPathComponent("checkout")
        let binary = checkout.appendingPathComponent("target/release/nat20")
        try FileManager.default.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: binary)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: binary.path)
        let home = ServerHome(folder: root.appendingPathComponent("home"))
        shell = FakeShell(home: home, build: build, serves: serves) {
            guard rebuilds else { return }
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: binary.path)
        }
        var settings = LauncherSettings(
            checkout: checkout, log: root.appendingPathComponent("logs/server.log"), home: home,
            remembered: root.appendingPathComponent("remembered.json"), startWait: .milliseconds(300))
        settings.poll = .milliseconds(10)
        let admin = admin
        launcher = Launcher(settings: settings, shell: shell) { _ in admin }
    }

    var home: ServerHome { shell.home }

    var serves: Int { shell.programs.filter { $0 == "nat20 serve" }.count }
}
