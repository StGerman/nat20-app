import Foundation
import Seat
import Testing

@testable import Launcher

/// Copilot's rounds 2 and 3 on app #75 and #76: a server whose tables cannot be read is never taken
/// for an empty one, Settings waits for a press in hand, a kept table stopped after a failure ends
/// it, and consent to stop a game holds only for the table it was asked about.
struct LauncherSafetyRoundTwoTests {
    private let mill = Choice.adventure("the_silent_mill", hero: nil)

    @Test func aServerThatCannotBeReadIsNeverRestarted() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        bench.admin.unreachable.write { $0 = true }
        await #expect(throws: LauncherFailure.unreachable) { try await bench.launcher.open(mill) }
        #expect(bench.serves == 1)
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
    }

    @Test func movingTheCheckoutOverAnUnreadServerAsks() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.admin.unreachable.write { $0 = true }
        let elsewhere = bench.root.appendingPathComponent("other")
        await #expect(throws: LauncherFailure.unreachable) { try await bench.launcher.moveCheckout(to: elsewhere) }
        await #expect(throws: LauncherFailure.unreachable) { try await bench.launcher.othersOnQuit() }
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
        try await bench.launcher.moveCheckout(to: elsewhere, consent: Consent(stopOutsideServer: true))
        #expect(bench.shell.interrupted.read { $0 } == [501])
        #expect(await bench.launcher.checkoutFolder == elsewhere)
    }

    @Test func settingsWaitForAnOpening() async throws {
        let bench = try Bench()
        bench.shell.duringBuild.write { $0 = { Thread.sleep(forTimeInterval: 0.2) } }
        async let opened: Admin.TableOpened? = try? bench.launcher.open(mill)
        try await Task.sleep(for: .milliseconds(50))
        let elsewhere = bench.root.appendingPathComponent("other")
        await #expect(throws: LauncherFailure.busy) { try await bench.launcher.moveCheckout(to: elsewhere) }
        await #expect(throws: LauncherFailure.busy) { try await bench.launcher.switchToMain() }
        #expect(await opened?.table.id == "t1")
        #expect(await bench.launcher.checkoutFolder != elsewhere)
    }

    @Test func stoppingTheKeptTableAfterAFailureGoesBackToTheList() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        bench.shell.build.write { $0 = (101, ["error: could not compile"]) }
        await #expect(throws: LauncherFailure.self) { try await bench.launcher.open(.arrivals(.en)) }
        try await bench.launcher.stop()
        #expect(await bench.launcher.state == .idle)
        #expect(await bench.launcher.table == nil)
    }

    @Test func consentToStopHoldsOnlyForTheTableAsked() async throws {
        let bench = try Bench()
        try await bench.launcher.open(mill)
        let asked = await bench.launcher.generation
        let second = try await bench.launcher.open(.arrivals(.en)).table.id
        bench.admin.play(second)
        await #expect(throws: LauncherFailure.inPlay(title: "The Silent Mill", generation: 2)) {
            try await bench.launcher.stop(consent: Consent(stopGame: true, generation: asked))
        }
        #expect(bench.admin.stopped.read { $0 }.count == 1)
        try await bench.launcher.stop(consent: Consent(stopGame: true, generation: await bench.launcher.generation))
        #expect(bench.admin.stopped.read { $0 }.count == 2)
    }

    @Test func anOwnServerWhoseFileCannotBeReadIsNotStopped() async throws {
        let bench = try Bench(rebuilds: true)
        try await bench.launcher.open(mill)
        try Data("not json".utf8).write(to: bench.home.file)
        await #expect(throws: LauncherFailure.unreachable) { try await bench.launcher.open(mill) }
        #expect(bench.shell.interrupted.read { $0 }.isEmpty)
        #expect(bench.serves == 1)
    }
}
