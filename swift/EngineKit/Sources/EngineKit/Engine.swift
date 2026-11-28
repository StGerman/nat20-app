import CNat20Engine

/// One engine session in this process: one request line in, one response line out, the engine
/// wire exactly as nat20-api-server speaks it over stdio. Not thread safe: use it from one actor.
/// Paths come from the `NAT20_*` environment variables, read once at the first engine.
public final class Engine {
    private let handle: OpaquePointer

    /// Nil if the engine failed to start (its registries did not load).
    public init?() {
        guard let handle = n20_engine_new() else { return nil }
        self.handle = handle
    }

    deinit { n20_engine_free(handle) }

    /// The engine's answer to one request line, or nil if the engine gave none (a panic inside it).
    public func send(_ line: String) -> String? {
        guard let answer = line.withCString({ n20_engine_handle(handle, $0) }) else { return nil }
        defer { n20_string_free(answer) }
        return String(cString: answer)
    }
}
