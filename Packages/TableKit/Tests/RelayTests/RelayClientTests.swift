import Foundation
import Synchronization
import Testing

@testable import Relay

/// The table's end of one socket, scripted: frames it will send, and every frame it heard.
final class ScriptedTable: RelaySocket, Sendable {
    private struct State {
        var inbox: [Data] = []
        var heard: [String] = []
        var waiting: CheckedContinuation<Data, Error>?
        var closed: Int?
    }

    private let state = Mutex(State())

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
            state.closed = code
            defer { state.waiting = nil }
            return state.waiting
        }
        waiting?.resume(throwing: URLError(.networkConnectionLost))
    }

    var heard: [String] { state.withLock { $0.heard } }

    func send(_ text: String) async throws {
        state.withLock { $0.heard.append(text) }
    }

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

/// The states the client reported, in order.
final class States: Sendable {
    private let list = Mutex<[RelayClient.State]>([])
    func add(_ state: RelayClient.State) { list.withLock { $0.append(state) } }
    var all: [RelayClient.State] { list.withLock { $0 } }
}

private func makeClient(_ states: States, tokens: Tokens = Tokens(), connect: @escaping @Sendable () -> RelaySocket) -> RelayClient {
    RelayClient(url: URL(fileURLWithPath: "/relay"), runner: runner(tokens), connect: { _ in connect() }, onState: { states.add($0) })
}

private func until(_ check: () -> Bool) async {
    for _ in 0..<200 where !check() { try? await Task.sleep(for: .milliseconds(10)) }
}

extension UsesFakeResponses {
    @Suite struct RelayClientTests {
        init() { FakeResponses.heard = [] }

        @Test func saysHelloRunsACallAndAnswersDone() async {
            FakeResponses.answer = { _, _ in (200, "data: {\"type\":\"response.completed\"}\n\n") }
            let table = ScriptedTable()
            let states = States()
            let client = makeClient(states) { table }
            await client.start()
            await until { !table.heard.isEmpty }
            #expect(table.heard.first == DeviceMessage.hello.frame)
            table.give(#"{"type":"welcome"}"#)
            table.give(#"{"type":"call","id":"c1","body":{"store":false}}"#)
            await until { table.heard.count >= 3 }
            #expect(table.heard.dropFirst().first == DeviceMessage.event(id: "c1", data: #"{"type":"response.completed"}"#).frame)
            #expect(table.heard.last == DeviceMessage.done(id: "c1", status: 200, code: nil).frame)
            #expect(states.all.prefix(2) == [.connecting, .ready])
            await client.stop()
        }

        @Test func aRefusedOrReplacedRelayStopsTrying() async {
            for (code, state) in [(RelayWire.closeRefused, RelayClient.State.refused), (RelayWire.closeReplaced, .replaced)] {
                let table = ScriptedTable()
                let states = States()
                let client = makeClient(states) { table }
                await client.start()
                await until { !table.heard.isEmpty }
                table.give(#"{"type":"welcome"}"#)
                await until { states.all.contains(.ready) }
                table.drop(code: code)
                await until { states.all.last == state }
                #expect(states.all.last == state)
                let heard = table.heard.count
                await client.start()
                try? await Task.sleep(for: .milliseconds(50))
                #expect(table.heard.count == heard, "an ended client never says hello again")
                await client.stop()
            }
        }

        @Test func aDroppedSocketComesBackAndSaysHelloAgain() async {
            let tables = Mutex<[ScriptedTable]>([])
            let states = States()
            let client = makeClient(states) {
                let table = ScriptedTable()
                tables.withLock { $0.append(table) }
                return table
            }
            await client.start()
            await until { tables.withLock { $0.first?.heard.isEmpty == false } }
            let first = tables.withLock { $0[0] }
            first.give(#"{"type":"welcome"}"#)
            await until { states.all.contains(.ready) }
            first.drop(code: 1006)
            await until { tables.withLock { $0.count } == 2 && tables.withLock { $0[1].heard.isEmpty == false } }
            #expect(tables.withLock { $0[1].heard.first } == DeviceMessage.hello.frame)
            #expect(states.all.contains(.offline))
            await client.stop()
        }

        @Test func signedOutDropsTheCallAndSaysHelloAfterASignIn() async {
            FakeResponses.answer = { _, _ in (401, "{}") }
            let table = ScriptedTable()
            let states = States()
            let client = makeClient(states, tokens: Tokens(refreshWorks: false)) { table }
            await client.start()
            await until { !table.heard.isEmpty }
            table.give(#"{"type":"welcome"}"#)
            table.give(#"{"type":"call","id":"c1","body":{}}"#)
            await until { states.all.last == .signedOut }
            #expect(table.heard.last == DeviceMessage.signedOut.frame)
            #expect(!table.heard.contains { $0.contains("\"done\"") }, "the call is dropped, not answered")
            await client.signedIn()
            #expect(table.heard.last == DeviceMessage.hello.frame)
            table.give(#"{"type":"welcome"}"#)
            await until { states.all.last == .ready }
            #expect(states.all.last == .ready)
            await client.stop()
        }

        @Test func whileLeavingTheScreenNoNewCallIsTaken() async {
            FakeResponses.answer = { _, _ in (200, "data: x\n\n") }
            let table = ScriptedTable()
            let client = makeClient(States()) { table }
            await client.start()
            await until { !table.heard.isEmpty }
            table.give(#"{"type":"welcome"}"#)
            await client.drain()
            table.give(#"{"type":"call","id":"c1","body":{}}"#)
            try? await Task.sleep(for: .milliseconds(100))
            #expect(table.heard == [DeviceMessage.hello.frame], "the call is left for the table to resend")
            await client.stop()
        }

        /// A client with one call at the model, which answers when `answered` is signalled.
        private func atWork(_ table: ScriptedTable, until answered: DispatchSemaphore) async -> RelayClient {
            FakeResponses.answer = { _, _ in
                answered.wait()
                return (200, "data: x\n\n")
            }
            let client = makeClient(States()) { table }
            await client.start()
            await until { !table.heard.isEmpty }
            table.give(#"{"type":"welcome"}"#)
            table.give(#"{"type":"call","id":"c1","body":{}}"#)
            await until { !FakeResponses.heard.isEmpty }
            return client
        }

        @Test(.timeLimit(.minutes(1))) @MainActor func theCallInHandIsAnsweredBeforeTheLineUnderItGoes() async {
            let (table, answered) = (ScriptedTable(), DispatchSemaphore(value: 0))
            let client = await atWork(table, until: answered)
            var heardFirst: [String]?
            let leaving = Task { await client.leave { heardFirst = table.heard } }
            answered.signal()
            await leaving.value
            #expect(heardFirst?.last == DeviceMessage.done(id: "c1", status: 200, code: nil).frame)
        }

        @Test(.timeLimit(.minutes(1))) @MainActor func backOnTheScreenBeforeTheCallEndedTheLineStays() async {
            let (table, answered) = (ScriptedTable(), DispatchSemaphore(value: 0))
            let client = await atWork(table, until: answered)
            var gone = false
            let leaving = Task { await client.leave { gone = true } }
            leaving.cancel()
            answered.signal()
            await leaving.value
            #expect(!gone)
            await client.stop()
        }

        @Test func aDrainCancelledBeforeItBeganLeavesTheClientTakingCalls() async {
            FakeResponses.answer = { _, _ in (200, "data: x\n\n") }
            let table = ScriptedTable()
            let client = makeClient(States()) { table }
            await client.start()
            await until { !table.heard.isEmpty }
            table.give(#"{"type":"welcome"}"#)
            // Cancelled from inside, so the drain surely starts cancelled.
            await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                await client.drain()
            }.value
            table.give(#"{"type":"call","id":"c1","body":{}}"#)
            await until { table.heard.contains { $0.contains("\"done\"") } }
            #expect(table.heard.contains { $0.contains("\"done\"") }, "the call is answered")
            await client.stop()
        }

        @Test func backOnTheScreenAfterLeavingACallTheClientSaysHelloAnew() async {
            let tables = Mutex<[ScriptedTable]>([])
            let client = makeClient(States()) {
                let table = ScriptedTable()
                tables.withLock { $0.append(table) }
                return table
            }
            await client.start()
            await until { tables.withLock { $0.first?.heard.isEmpty == false } }
            let first = tables.withLock { $0[0] }
            first.give(#"{"type":"welcome"}"#)
            await client.drain()
            first.give(#"{"type":"call","id":"c1","body":{}}"#)
            try? await Task.sleep(for: .milliseconds(50))
            await client.start()
            await until { tables.withLock { $0.count } == 2 && tables.withLock { $0[1].heard.isEmpty == false } }
            #expect(tables.withLock { $0[1].heard.first } == DeviceMessage.hello.frame, "a fresh hello brings the left call")
            await client.stop()
        }
    }
}
