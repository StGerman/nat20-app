import Foundation

/// The programs the launcher runs (design §5): `git`, `cargo` and the table server. Behind a
/// protocol so the tests script every step and nothing real runs.
public protocol Shell: Sendable {
    /// Runs `argv` in `folder` to its end, handing each line it prints (both streams) to `line`;
    /// answers its exit status.
    func run(_ argv: [String], in folder: URL, line: @escaping @Sendable (String) -> Void) async throws -> Int32
    /// Starts `argv` in `folder` and leaves it running, its output appended to `log`; answers its
    /// process id.
    func start(_ argv: [String], in folder: URL, log: URL) throws -> Int32
    /// Whether the process `pid` is alive.
    func alive(_ pid: Int32) -> Bool
    /// Sends the process the signal Ctrl+C sends: `nat20 serve`'s clean stop.
    func interrupt(_ pid: Int32)
}

/// Why a program could not run.
public enum ShellFailure: Error, Equatable, Sendable {
    /// No such program on the user's login `PATH`.
    case notFound(String)
}

/// The real programs, found once on the user's login `PATH` (an app does not get Terminal's).
public final class ProcessShell: Shell {
    private let paths = Locked<[String: String]>([:])

    public init() {}

    public func run(_ argv: [String], in folder: URL, line: @escaping @Sendable (String) -> Void) async throws -> Int32 {
        let process = try process(argv, in: folder)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        let lines = LineSplitter(line)
        pipe.fileHandleForReading.readabilityHandler = { handle in lines.take(handle.availableData) }
        return try await withCheckedThrowingContinuation { done in
            process.terminationHandler = { ended in
                pipe.fileHandleForReading.readabilityHandler = nil
                lines.take(pipe.fileHandleForReading.readDataToEndOfFile())
                lines.finish()
                done.resume(returning: ended.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                done.resume(throwing: error)
            }
        }
    }

    public func start(_ argv: [String], in folder: URL, log: URL) throws -> Int32 {
        let process = try process(argv, in: folder)
        try FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: log.path) {
            _ = FileManager.default.createFile(atPath: log.path, contents: nil)
        }
        let out = try FileHandle(forWritingTo: log)
        out.seekToEndOfFile()
        process.standardOutput = out
        process.standardError = out
        try process.run()
        return process.processIdentifier
    }

    public func alive(_ pid: Int32) -> Bool { pid > 0 && kill(pid, 0) == 0 }

    public func interrupt(_ pid: Int32) {
        if pid > 0 { kill(pid, SIGINT) }
    }

    private func process(_ argv: [String], in folder: URL) throws -> Process {
        guard let name = argv.first else { throw ShellFailure.notFound("") }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: try path(of: name))
        process.arguments = Array(argv.dropFirst())
        process.currentDirectoryURL = folder
        process.environment = environment()
        return process
    }

    /// The app's environment with the login shell's `PATH`, so `cargo` finds `rustc` where Terminal would.
    private func environment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        if let path = try? login("PATH", "printf %s \"$PATH\""), !path.isEmpty { environment["PATH"] = path }
        return environment
    }

    /// `cargo` → `/Users/…/.cargo/bin/cargo`, asked of the login shell once; a path is kept as is.
    private func path(of name: String) throws -> String {
        if name.hasPrefix("/") { return name }
        let found = try login(name, "command -v \(name)")
        guard found.hasPrefix("/") else { throw ShellFailure.notFound(name) }
        return found
    }

    /// What the login shell prints for `command`, asked once and kept under `key`.
    private func login(_ key: String, _ command: String) throws -> String {
        if let known = paths.read({ $0[key] }) { return known }
        let ask = Process()
        ask.executableURL = URL(fileURLWithPath: "/bin/zsh")
        ask.arguments = ["-lc", command]
        let pipe = Pipe()
        ask.standardOutput = pipe
        ask.standardError = FileHandle.nullDevice
        try ask.run()
        ask.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let found = (String(bytes: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard ask.terminationStatus == 0 else { throw ShellFailure.notFound(key) }
        paths.write { $0[key] = found }
        return found
    }
}

/// Bytes in, whole lines out.
final class LineSplitter: Sendable {
    private let pending = Locked(Data())
    private let line: @Sendable (String) -> Void

    init(_ line: @escaping @Sendable (String) -> Void) {
        self.line = line
    }

    func take(_ data: Data) {
        guard !data.isEmpty else { return }
        let whole: [String] = pending.write { buffer in
            buffer.append(data)
            var out: [String] = []
            while let end = buffer.firstIndex(of: 0x0A) {
                out.append(String(bytes: buffer[buffer.startIndex..<end], encoding: .utf8) ?? "")
                buffer.removeSubrange(buffer.startIndex...end)
            }
            return out
        }
        whole.forEach(line)
    }

    func finish() {
        let rest = pending.write { buffer in
            defer { buffer.removeAll() }
            return String(bytes: buffer, encoding: .utf8) ?? ""
        }
        if !rest.isEmpty { line(rest) }
    }
}

/// A value behind a lock, for the few places a callback from another thread writes it.
/// Sendable by hand: every access holds `lock`.
final class Locked<Value>: @unchecked Sendable {
    private var value: Value
    private let lock = NSLock()

    init(_ value: Value) {
        self.value = value
    }

    func read<T>(_ body: (Value) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(value)
    }

    @discardableResult
    func write<T>(_ body: (inout Value) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}
