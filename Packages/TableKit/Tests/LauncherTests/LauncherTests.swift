import Foundation
import Testing

@testable import Launcher

/// Design §4's rules, on a fake Mac: what one press runs, which server it uses, what it stops.
struct LauncherTests {
    private let mill = Choice.adventure("the_silent_mill", hero: nil)

    @Test func onePressPullsBuildsStartsAndOpens() async throws {
        let bench = try Bench()
        let opened = try await bench.launcher.open(.adventure("the_silent_mill", hero: "korney"))
        #expect(opened.table.id == "t1")
        #expect(await bench.launcher.state == .open(opened))
        #expect(bench.shell.programs.contains("git fetch"))
        #expect(bench.shell.programs.contains("cargo build"))
        #expect(bench.serves == 1)
        let build = try #require(bench.shell.calls.read { $0 }.first { $0.first == "cargo" })
        #expect(build == ["cargo", "build", "--release", "--locked", "-p", "nat20-cli"])
        #expect(bench.admin.opened.read { $0 } == [.adventure(.init(adventure: "the_silent_mill", hero: "korney"))])
        #expect(await bench.launcher.checkout == CheckoutState(branch: "main", commit: "abc1234", clean: true, behind: 0))
    }

    @Test func theStepsShowInOrder() async throws {
        let bench = try Bench(build: (0, ["Compiling nat20-table", "Finished release"]))
        let seen = Locked<[LauncherState]>([])
        await bench.launcher.watch { now in seen.write { $0.append(now.state) } }
        try await bench.launcher.open(mill)
        let steps = seen.read { $0 }.compactMap { state -> Step? in
            if case .opening(let step, _, _) = state { return step }
            return nil
        }
        var order: [Step] = []
        for step in steps where order.last != step { order.append(step) }
        #expect(order == [.pulling, .building, .starting, .opening])
    }

    @Test func theNextPressUsesItsOwnServerOnTheSameBuild() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        try await bench.launcher.open(.arrivals(.ru))
        #expect(bench.serves == 1)
        #expect(bench.admin.stopped.read { $0 } == ["t1"])
        #expect(bench.admin.opened.read { $0 }.last == .arrivals(.init(language: .ru)))
    }

    @Test func aNewBuildRestartsItsOwnServer() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        try await bench.launcher.open(mill)
        #expect(bench.serves == 2)
        #expect(bench.shell.interrupted.read { $0 } == [501])
    }

    @Test func aGameInPlayIsStoppedOnlyWithConsent() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.admin.play("t1")
        await #expect(throws: LauncherFailure.inPlay(title: "The Silent Mill", generation: 1)) {
            try await bench.launcher.open(.arrivals(.en))
        }
        await #expect(throws: LauncherFailure.inPlay(title: "The Silent Mill", generation: 1)) {
            try await bench.launcher.stop()
        }
        #expect(bench.admin.stopped.read { $0 }.isEmpty)
        try await bench.launcher.open(.arrivals(.en), consent: Consent(stopGame: true))
        #expect(bench.admin.stopped.read { $0 } == ["t1"])
    }

    @Test func aServerFoundOnAnOlderBuildIsStoppedOnlyWithConsent() async throws {
        let bench = try Bench()
        bench.shell.living.write { _ = $0.insert(42) }
        try writeServerFile(pid: 42, into: bench.home, written: Date(timeIntervalSinceNow: -7200))
        _ = try await bench.admin.open(.arrivals(.init(language: .en)))
        await #expect(throws: LauncherFailure.self) { try await bench.launcher.open(mill) }
        guard case .failed(.outsideServer(let tables)) = await bench.launcher.state else {
            Issue.record("expected the outside server's tables")
            return
        }
        #expect(tables.map(\.id) == ["t1"])
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
        try await bench.launcher.open(mill, consent: Consent(stopOutsideServer: true))
        #expect(bench.shell.interrupted.read { $0 } == [42])
        #expect(bench.serves == 1)
    }

    @Test func aServerFoundOnTheCurrentBuildIsUsedAndLeftRunning() async throws {
        let bench = try Bench()
        bench.shell.living.write { _ = $0.insert(42) }
        try writeServerFile(pid: 42, into: bench.home, written: Date())
        try await bench.launcher.open(mill)
        #expect(bench.serves == 0)
        await bench.launcher.quit()
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
    }

    @Test func quitStopsTheServerTheMenuStarted() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        await bench.launcher.quit()
        #expect(bench.shell.interrupted.read { $0 } == [501])
    }

    @Test func aFailedBuildSaysSoWithCargosLastLines() async throws {
        let bench = try Bench(build: (101, ["error[E0425]: cannot find value `x`", "error: could not compile"]))
        await #expect(throws: LauncherFailure.build(log: ["error[E0425]: cannot find value `x`", "error: could not compile"])) {
            try await bench.launcher.open(mill)
        }
        #expect(bench.serves == 0)
        guard case .failed(let failure) = await bench.launcher.state else {
            Issue.record("expected a failed state")
            return
        }
        #expect(failure.words == "The build failed. No table was opened.")
    }

    @Test func aServerThatNeverAnswersFailsInTime() async throws {
        let bench = try Bench(serves: false)
        await #expect(throws: LauncherFailure.serverDidNotStart(log: [])) { try await bench.launcher.open(mill) }
    }

    @Test func aRefusalIsTheServersOwnWords() async throws {
        let bench = try Bench()
        let refusal = Admin.AdminError(code: .badRequest, message: "No adventure nowhere.")
        bench.admin.refusal.write { $0 = refusal }
        await #expect(throws: LauncherFailure.refused(refusal)) {
            try await bench.launcher.open(.adventure("nowhere", hero: nil))
        }
    }

    @Test func refreshReturnsToTheListWhenTheTableIsGone() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.admin.play("t1")
        guard case .open(let now) = await bench.launcher.refresh() else {
            Issue.record("expected the table")
            return
        }
        #expect(now.table.seated)
        _ = try await bench.admin.stop("t1")
        #expect(await bench.launcher.refresh() == .idle)
    }

    @Test func choicesAreKeptForWhenNoServerRuns() async throws {
        let bench = try Bench()
        let (none, freshBefore) = await bench.launcher.choices()
        #expect(none == Choices())
        #expect(!freshBefore)
        try await bench.launcher.open(mill)
        let (listed, fresh) = await bench.launcher.choices()
        #expect(fresh)
        #expect(listed.heroes.map(\.id) == ["korney"])
        #expect(await bench.launcher.face("bren") == Data([0xFF, 0xD8]))
        await bench.launcher.quit()
        let (kept, freshAfter) = await bench.launcher.choices()
        #expect(kept == listed)
        #expect(!freshAfter)
    }

    @Test func theDoodleIsTheHeroesAtTheHumansSeat() async throws {
        let bench = try Bench()
        #expect(await bench.launcher.seatedDoodle() == nil)
        try await bench.launcher.open(.adventure("the_silent_mill", hero: nil))
        #expect(await bench.launcher.seatedDoodle() == Data("bren".utf8))
        try await bench.launcher.open(.adventure("the_silent_mill", hero: "korney"))
        #expect(await bench.launcher.seatedDoodle() == Data("korney".utf8))
        try await bench.launcher.open(.arrivals(.en))
        #expect(await bench.launcher.seatedDoodle() == nil)
        try await bench.launcher.stop()
        #expect(await bench.launcher.seatedDoodle() == nil)
    }

    @Test func itsOwnServerIsRestartedOverOtherTablesOnlyWithConsent() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        _ = try await bench.admin.open(.arrivals(.init(language: .en)))
        bench.admin.play("t2")
        #expect(try await bench.launcher.othersOnQuit().map(\.id) == ["t2"])
        await #expect(throws: LauncherFailure.self) { try await bench.launcher.open(mill) }
        guard case .failed(.otherTables(let others)) = await bench.launcher.state else {
            Issue.record("expected the other tables")
            return
        }
        #expect(others.map(\.id) == ["t2"])
        #expect(LauncherFailure.otherTables(tables: others).words.contains("1 more table, opened outside the menu, 1 in play"))
        #expect(bench.serves == 1)
        try await bench.launcher.open(mill, consent: Consent(stopOutsideServer: true))
        #expect(bench.serves == 2)
    }

    @Test func movingTheCheckoutStopsItsOwnServerOnlyWithConsent() async throws {
        let bench = try Bench()
        #expect(await bench.launcher.preflight() == (checkout: false, cargo: true))
        try await bench.launcher.open(mill)
        #expect(await bench.launcher.server?.pid == 501)
        let elsewhere = bench.root.appendingPathComponent("other")
        await #expect(throws: LauncherFailure.self) { try await bench.launcher.moveCheckout(to: elsewhere) }
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
        #expect(await bench.launcher.checkoutFolder != elsewhere)
        let held = try await bench.launcher.tablesOnOwnServer()
        #expect(LauncherFailure.held(held, then: "move the checkout") == "The table server holds 1 table. Stop it and move the checkout?")
        try await bench.launcher.moveCheckout(to: elsewhere, consent: Consent(stopOutsideServer: true))
        #expect(bench.shell.interrupted.read { $0 } == [501])
        #expect(await bench.launcher.checkoutFolder == elsewhere)
        #expect(await bench.launcher.server == nil)
        #expect(await bench.launcher.state == .idle)
    }

    @Test func aToolsOpeningSaysClaudeAsked() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        #expect(await !bench.launcher.askedByClaude)
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0")
        let call = #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"open_table","arguments":{"what":"arrivals"}}}"#
        _ = await server.respond(to: Data(call.utf8))
        #expect(await bench.launcher.askedByClaude)
    }
}
