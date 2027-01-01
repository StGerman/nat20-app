import Foundation
import Relay
import Synchronization
import Testing

@testable import Seat

/// The table's end of one socket, scripted: frames it will send, every frame it heard, and its close.
final class ScriptedSeat: RelaySocket, Sendable {
    private struct State {
        var inbox: [Data] = []
        var heard: [String] = []
        var waiting: CheckedContinuation<Data, Error>?
        var closed: Int?
    }

    private let state = Mutex(State())

    init(_ frames: String...) { for frame in frames { give(frame) } }

    func give(_ frame: String) {
        let waiting = state.withLock { state -> CheckedContinuation<Data, Error>? in
            guard let waiting = state.waiting else {
                state.inbox.append(Data(frame.utf8))
                return nil
            }
            state.waiting = nil
            return waiting
        }
        waiting?.resume(returning: Data(frame.utf8))
    }

    func drop(code: Int) {
        let waiting = state.withLock { state -> CheckedContinuation<Data, Error>? in
            state.closed = state.closed ?? code
            defer { state.waiting = nil }
            return state.waiting
        }
        waiting?.resume(throwing: URLError(.networkConnectionLost))
    }

    var heard: [String] { state.withLock { $0.heard } }

    func send(_ text: String) async throws { state.withLock { $0.heard.append(text) } }

    func receive() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let ready = state.withLock { state -> Result<Data, Error>? in
                if !state.inbox.isEmpty { return .success(state.inbox.removeFirst()) }
                if state.closed != nil { return .failure(URLError(.networkConnectionLost)) }
                state.waiting = continuation
                return nil
            }
            if let ready { continuation.resume(with: ready) }
        }
    }

    func closed() async -> Int? { state.withLock { $0.closed } }

    func close() { drop(code: 1001) }
}

/// The sockets a client opened, in order, each from the script given for it.
final class Sockets: Sendable {
    private let made = Mutex<[ScriptedSeat]>([])
    private let script: @Sendable (Int) -> ScriptedSeat

    init(_ script: @escaping @Sendable (Int) -> ScriptedSeat) { self.script = script }

    func open() -> RelaySocket {
        made.withLock { made in
            let socket = script(made.count)
            made.append(socket)
            return socket
        }
    }

    var all: [ScriptedSeat] { made.withLock { $0 } }
}

private let hello = #"{"type":"hello","wire":1,"hash":"h","seq":2,"run":"r","language":"en","handle":"bren","title":"T"}"#
private let ask = #"{"type":"ask","id":"a7","prompt":{"kind":"explore"}}"#
/// The table's last word on a game, with the adventure that follows when one does.
private func end(_ seq: Int, then: String? = nil) -> String {
    #"{"type":"event","seq":\#(seq),"event":{"kind":"end","text":"The end."\#(then.map { #","then":"\#($0)""# } ?? "")}}"#
}

private let fast: [Duration] = [.milliseconds(10), .milliseconds(20), .milliseconds(40), .milliseconds(50)]

private func client(_ sockets: Sockets, lastSeq: Int = 0) -> SeatClient {
    SeatClient(url: URL(fileURLWithPath: "/"), lastSeq: { lastSeq }, backoff: fast, connect: { _ in sockets.open() })
}

/// The client's outputs until `stop` says enough, or two seconds pass.
private func outputs(of client: SeatClient, until stop: @escaping @Sendable ([SeatClient.Output]) -> Bool) async -> [SeatClient.Output] {
    let reader = Task {
        var seen: [SeatClient.Output] = []
        for await output in client.output {
            seen.append(output)
            if stop(seen) { break }
        }
        return seen
    }
    let timeout = Task {
        try? await Task.sleep(for: .seconds(2))
        reader.cancel()
    }
    defer { timeout.cancel() }
    return await reader.value
}

private func until(_ check: () async -> Bool) async {
    for _ in 0..<200 where await !check() { try? await Task.sleep(for: .milliseconds(10)) }
}

@Suite struct SeatClientTests {
    @Test func helloThenResumeFromTheScreensLastSeq() async {
        let sockets = Sockets { _ in ScriptedSeat(hello, ask) }
        let seat = client(sockets, lastSeq: 5)
        await seat.start()
        let seen = await outputs(of: seat) { $0.count == 4 }
        await seat.stop()
        #expect(seen.first == .state(.connecting))
        #expect(seen.dropFirst().first.map { if case .message(.hello) = $0 { true } else { false } } == true)
        #expect(seen.dropFirst(2).first == .state(.online))
        #expect(seen.last == .message(.ask(.init(id: "a7", prompt: .explore))))
        #expect(sockets.all.first?.heard == [#"{"seq":5,"type":"resume"}"#])
    }

    @Test func thePlayersChoicesGoBeforeResumeAndAgainOnAChange() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = SeatClient(
            url: URL(fileURLWithPath: "/"), lastSeq: { 0 },
            choices: { [.minds(.init(narratorModel: "gpt-6.3-astra", playersEffort: .high)), .voice(.init(voice: .fireside))] },
            backoff: fast, connect: { _ in sockets.open() })
        await seat.choose(.voice(.init(voice: .plain)))
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        await seat.choose(.voice(.init(voice: .dare)))
        await seat.choose(.minds(.init()))
        await seat.stop()
        #expect(
            sockets.all.first?.heard == [
                #"{"narrator_model":"gpt-6.3-astra","players_effort":"high","type":"minds"}"#,
                #"{"type":"voice","voice":"fireside"}"#, #"{"seq":0,"type":"resume"}"#, #"{"type":"voice","voice":"dare"}"#,
                #"{"type":"minds"}"#,
            ])
    }

    @Test func anIntentAnswersTheOpenAskAndNothingElseIsSent() async {
        let sockets = Sockets { _ in ScriptedSeat(hello, ask) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 4 }
        await seat.send(.option(.init(number: 2)))
        await seat.stop()
        #expect(
            sockets.all.first?.heard == [
                #"{"seq":0,"type":"resume"}"#, #"{"id":"a7","intent":{"kind":"option","number":2},"type":"intent"}"#,
            ])
    }

    @Test func anAnswerSaysWhatBecameOfTheSuggestedLines() async {
        let sockets = Sockets { _ in ScriptedSeat(hello, ask) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 4 }
        await seat.send(.back, suggestions: .init(seen: true, tapped: [2, 1]))
        await seat.stop()
        #expect(
            sockets.all.first?.heard.last
                == #"{"id":"a7","intent":{"kind":"back"},"suggestions":{"seen":true,"tapped":[2,1]},"type":"intent"}"#)
    }

    @Test func noIntentGoesWithNoAskOpen() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        await seat.send(.back)
        await seat.stop()
        #expect(sockets.all.first?.heard == [#"{"seq":0,"type":"resume"}"#])
    }

    @Test func aDropComesBackAndResumesAgain() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = client(sockets, lastSeq: 9)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        sockets.all.first?.drop(code: 1006)
        await until { sockets.all.count == 2 && !(sockets.all.last?.heard.isEmpty ?? true) }
        await seat.stop()
        #expect(sockets.all.count == 2)
        #expect(sockets.all.last?.heard == [#"{"seq":9,"type":"resume"}"#])
    }

    /// Another adventure follows at this table: its `hello` waits until the reader has read the last page.
    @Test func aGameThatGoesOnAsAnotherIsNotConnectedToAgainUntilTheStart() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        sockets.all.first?.give(end(3, then: "The Silent Mill"))
        sockets.all.first?.drop(code: 1000)
        await until { await seat.isResting }
        #expect(await seat.isResting)
        #expect(sockets.all.count == 1)
        await seat.start()
        let seen = await outputs(of: seat) { $0.last == .state(.online) }
        await seat.stop()
        #expect(sockets.all.count == 2)
        #expect(!seen.contains(.state(.offline)), "the close was no drop")
    }

    /// The next adventure did not start, and the table says so on the same socket.
    @Test func anEndThatNothingFollowsTakesTheRestBack() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        sockets.all.first?.give(end(3, then: "The Silent Mill"))
        sockets.all.first?.give(end(4))
        sockets.all.first?.drop(code: 1006)
        let seen = await outputs(of: seat) { $0.contains(.state(.offline)) }
        await until { sockets.all.count == 2 }
        await seat.stop()
        #expect(seen.last == .state(.offline))
        #expect(sockets.all.count == 2)
    }

    @Test func aTableThatNeverAnswersIsTriedAfterLongerWaits() async {
        let sockets = Sockets { _ in
            let socket = ScriptedSeat()
            socket.drop(code: 1006)
            return socket
        }
        let seat = client(sockets)
        let start = ContinuousClock.now
        await seat.start()
        await until { sockets.all.count >= 5 }
        await seat.stop()
        // 10 + 20 + 40 + 50 ms between the first five tries.
        #expect(ContinuousClock.now - start >= .milliseconds(120))
    }

    @Test func anotherWindowTakingTheSeatEndsIt() async {
        let sockets = Sockets { _ in ScriptedSeat(hello) }
        let seat = client(sockets)
        await seat.start()
        _ = await outputs(of: seat) { $0.count == 3 }
        sockets.all.first?.drop(code: SeatClient.closeReplaced)
        var rest: [SeatClient.Output] = []
        for await output in seat.output { rest.append(output) }
        #expect(rest == [.state(.replaced)])
        try? await Task.sleep(for: .milliseconds(100))
        #expect(sockets.all.count == 1)
    }
}
