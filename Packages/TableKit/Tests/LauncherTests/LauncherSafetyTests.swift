import Foundation
import Seat
import Testing

@testable import Launcher

/// Copilot's round 1 on app #75: overlapping presses, a table kept through a failure, failures that
/// are not absence, the server a table lives on, games that begin mid-build, servers that will not
/// start or stop, and consent that is only a JSON true.
struct LauncherSafetyTests {
    private let mill = Choice.adventure("the_silent_mill", hero: nil)

    @Test func twoPressesAtOnceOpenOneTable() async throws {
        let bench = try Bench()
        bench.shell.duringBuild.write { $0 = { Thread.sleep(forTimeInterval: 0.2) } }
        async let first: Admin.TableOpened? = try? bench.launcher.open(mill)
        try await Task.sleep(for: .milliseconds(50))
        await #expect(throws: LauncherFailure.busy) { try await bench.launcher.open(.arrivals(.en)) }
        #expect(await first?.table.id == "t1")
        #expect(bench.admin.opened.read { $0 }.count == 1)
    }

    @Test func aFailedReplacementKeepsTheTableItWouldHaveStopped() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.shell.build.write { $0 = (101, ["error: could not compile"]) }
        await #expect(throws: LauncherFailure.self) { try await bench.launcher.open(.arrivals(.en)) }
        #expect(await bench.launcher.table?.table.id == "t1")
        await bench.launcher.dismiss()
        guard case .open(let back) = await bench.launcher.state else {
            Issue.record("expected the table again")
            return
        }
        #expect(back.table.id == "t1")
        try await bench.launcher.stop()
        #expect(bench.admin.stopped.read { $0 } == ["t1"])
    }

    @Test func aLookThatFailsIsNotAbsence() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.admin.unreachable.write { $0 = true }
        guard case .open = await bench.launcher.refresh() else {
            Issue.record("a failed look kept the table")
            return
        }
        await #expect(throws: LauncherFailure.unreachable) { try await bench.launcher.stop() }
        #expect(await bench.launcher.table != nil)
        bench.admin.unreachable.write { $0 = false }
        try await bench.launcher.stop()
        #expect(await bench.launcher.table == nil)
        #expect(await bench.launcher.state == .idle)
    }

    @Test func aTableBelongsToItsServer() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.shell.living.write { _ = $0.insert(777) }
        try writeServerFile(pid: 777, into: bench.home)
        #expect(await bench.launcher.refresh() == .idle)
        await #expect(throws: LauncherFailure.noTable) { try await bench.launcher.stop() }
        #expect(bench.admin.stopped.read { $0 }.isEmpty)
    }

    @Test func aGameBegunDuringTheBuildIsNotEndedByTheRestart() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        let admin = bench.admin
        bench.shell.duringBuild.write { $0 = { admin.play("t1") } }
        await #expect(throws: LauncherFailure.inPlay(title: "The Silent Mill", generation: 1)) {
            try await bench.launcher.open(.arrivals(.en))
        }
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
        try await bench.launcher.open(.arrivals(.en), consent: Consent(stopGame: true))
        #expect(bench.shell.interrupted.read { $0 } == [501])
    }

    @Test func aServerThatNeverAnswersIsStoppedAgain() async throws {
        let bench = try Bench(serves: false)
        await #expect(throws: LauncherFailure.serverDidNotStart(log: [])) { try await bench.launcher.open(mill) }
        #expect(bench.shell.interrupted.read { $0 } == [501])
        #expect(await bench.launcher.ownedServer == nil)
    }

    @Test func aServerThatWillNotStopIsKeptAndSaidSo() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        bench.shell.stubborn.write { $0 = true }
        await #expect(throws: LauncherFailure.serverWillNotStop(pid: 501)) { try await bench.launcher.open(mill) }
        #expect(await bench.launcher.ownedServer == 501)
        #expect(bench.serves == 1)
    }

    @Test func onlyAJSONTrueIsConsent() async throws {
        let bench = try Bench()
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0")
        try await bench.launcher.open(mill)
        bench.admin.play("t1")
        let call = #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"stop_table","arguments":{"stop_game":"false"}}}"#
        let reply = try JSONDecoder().decode(JSONValue.self, from: try #require(await server.respond(to: Data(call.utf8))))
        #expect(reply["result"]?["isError"] == .bool(true))
        #expect(bench.admin.stopped.read { $0 }.isEmpty)
    }

    @Test func aSwitchGitRefusesIsAFailure() async throws {
        let bench = try Bench()
        bench.shell.branch.write { $0 = "table/x" }
        bench.shell.failing.write { _ = $0.insert("git switch --quiet main") }
        await #expect(throws: LauncherFailure.git("switch --quiet main")) { try await bench.launcher.switchToMain() }
    }
}
