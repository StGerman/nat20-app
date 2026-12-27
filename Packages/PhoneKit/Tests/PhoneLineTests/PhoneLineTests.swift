import Foundation
import Relay
import Synchronization
import TableLink
import Testing

@testable import PhoneLine

/// The real library, and a table nobody answers for: nothing leaves this machine.
private func link(peer: String = "ea4a6c63e29c520abef5507b132ec5f9954776aebebe7b92421eea691446d22c") -> TableLink {
    let token = String(repeating: "ab", count: 16)
    return TableLink(
        host: "127.0.0.1", port: 9, seatToken: token, relayToken: token, table: "t1",
        away: .init(peer: peer, via: "http://127.0.0.1:9", pass: "pass"))
}

private func line() throws -> PhoneLine {
    let line = PhoneLine(link: link(), onLeft: { _ in })
    return try #require(line)
}

private struct NoToken: TokenSource {
    func accessToken() async throws -> String { throw URLError(.userAuthenticationRequired) }
    func refresh() async throws -> String { throw URLError(.userAuthenticationRequired) }
    var isSignedIn: Bool { get async { false } }
    func refused(_ token: String) async {}
}

@Suite struct PhoneLineTests {
    @Test func aLinkWithNoWayFromAwayHasNoLine() {
        let home = TableLink(host: "127.0.0.1", port: 9, seatToken: "ab", table: "t1")
        #expect(PhoneLine(link: home, onLeft: { _ in }) == nil)
        #expect(PhoneLine(link: link(peer: String(repeating: "f", count: 63)), onLeft: { _ in }) == nil)
    }

    /// The library checks the relay's `hello` against its own copy of the wire: a library and an app of
    /// two tables' wires are found here, not at a table.
    @Test(.timeLimit(.minutes(1))) func theAppCarriesTheLibrarysCalls() async throws {
        let line = try line()
        let (states, report) = AsyncStream<RelayClient.State>.makeStream()
        let client = RelayClient(
            url: URL(fileURLWithPath: "/"), runner: CallRunner(tokens: NoToken()), connect: { _ in line.calls() },
            onState: { report.yield($0) })
        await client.start()
        let first = await states.first { $0 != .connecting }
        #expect(first == .ready)
        await client.stop()
    }

    @Test(.timeLimit(.minutes(1))) func aWireWithNoLineUnderItEnds() async throws {
        let line = try line()
        let seat = line.seat()
        await #expect(throws: URLError.self) { try await seat.receive() }
        #expect(await seat.closed() == nil)
        await #expect(throws: URLError.self) { try await seat.send("{}") }
        #expect(await line.picture("plates/mill/s1.jpg", etag: nil).status == 0)
    }

    @Test(.timeLimit(.minutes(1))) func aDialThatFailsSaysWhy() async throws {
        let line = try line()
        #expect(line.trouble == nil)
        line.start()
        while line.trouble == nil { try await Task.sleep(for: .milliseconds(200)) }
        #expect(line.trouble?.contains("the relay: not found") == true)
        line.rest()
    }

    @Test(.timeLimit(.minutes(1))) func aPictureNobodyWaitsForStops() async throws {
        let line = try line()
        line.start()
        let asked = Task { await line.picture("plates/mill/s1.jpg", etag: nil) }
        asked.cancel()
        #expect(await asked.value.status == 0)
        line.rest()
    }
}
