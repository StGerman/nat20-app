import Foundation
import Relay
import Synchronization

/// One of the line's wires, as the seat's and the relay's clients read any socket. One reader at a time.
final class LineSocket: RelaySocket {
    private struct State {
        var wire: LineWire?
        var inbox: [Data] = []
        var reader: CheckedContinuation<Data, Error>?
        var ended = false
        var code: Int?
    }

    /// The library's end of the wire. It takes a frame from any thread, and letting it go closes the wire.
    struct LineWire: @unchecked Sendable {
        let wire: AppWire
    }

    private let state = Mutex(State())

    /// `open` starts the wire; what it hears comes to this socket, also after the socket was closed.
    init(open: (Ear) -> AppWire) {
        let wire = LineWire(wire: open(Ear(onText: { [weak self] in self?.heard($0) }, onEnd: { [weak self] in self?.end(code: $0) })))
        state.withLock { if !$0.ended { $0.wire = wire } }
    }

    func send(_ text: String) async throws {
        guard let line = state.withLock({ $0.wire }) else { throw URLError(.networkConnectionLost) }
        line.wire.say(text.intoRustString())
    }

    func receive() async throws -> Data {
        try await withCheckedThrowingContinuation { reader in
            let ready = state.withLock { state -> Result<Data, Error>? in
                if !state.inbox.isEmpty { return .success(state.inbox.removeFirst()) }
                if state.ended { return .failure(URLError(.networkConnectionLost)) }
                state.reader = reader
                return nil
            }
            if let ready { reader.resume(with: ready) }
        }
    }

    /// The library says a wire's end and its code together, so there is nothing to wait for.
    func closed() async -> Int? {
        state.withLock { $0.code }
    }

    func close() {
        end(code: nil)
    }

    private func heard(_ frame: Data) {
        let reader = state.withLock { state -> CheckedContinuation<Data, Error>? in
            if state.reader == nil, !state.ended { state.inbox.append(frame) }
            defer { state.reader = nil }
            return state.reader
        }
        reader?.resume(returning: frame)
    }

    /// Ends the socket once, whichever side does it first. The wire is let go outside the lock.
    private func end(code: Int?) {
        let (reader, wire) = state.withLock { state -> (CheckedContinuation<Data, Error>?, LineWire?) in
            guard !state.ended else { return (nil, nil) }
            state.ended = true
            state.code = code
            defer { (state.reader, state.wire) = (nil, nil) }
            return (state.reader, state.wire)
        }
        _ = wire
        reader?.resume(throwing: URLError(.networkConnectionLost))
    }
}
