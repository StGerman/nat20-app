import PhoneLine
import Relay
import SignIn
import SwiftUI
import TableLink
import UIKit

extension SignInSession: @retroactive TokenSource {}

/// The phone carrying the table's model calls (CON-35): the relay client for the table's link, started
/// while the app is in front and let go, after the calls in flight finish, when it leaves the screen.
/// The table waits meanwhile and resends what was cut short. At a table with a line from any network the
/// calls are the agents' that think on this phone (nat20-table decision 0140), and come from the line.
@MainActor @Observable
final class Carrier {
    private(set) var state: RelayClient.State = .connecting
    private let client: RelayClient?
    private let line: PhoneLine?
    /// The agents left this phone for good: what the relay says after that changes nothing.
    private var left = false
    /// Ends the state stream when the carrier goes, so its listening task ends too.
    private let report: AsyncStream<RelayClient.State>.Continuation?
    private var background: UIBackgroundTaskIdentifier = .invalid
    /// Finishing the calls in hand before the socket goes, while the app leaves the screen.
    private var leaving: Task<Void, Never>?

    init(link: TableLink, line: PhoneLine?, account: Account) {
        self.line = line
        guard let url = link.relayURL else {
            client = nil
            report = nil
            return
        }
        let (states, report) = AsyncStream<RelayClient.State>.makeStream()
        self.report = report
        client = RelayClient(
            url: url, runner: CallRunner(tokens: account.session),
            connect: { url in line?.calls() ?? WebSocketConnection(url) }, onState: { report.yield($0) })
        Task { [weak self] in
            for await state in states {
                // Trying again after a drop is still no table, for the player: no banner that comes and goes.
                if state == .connecting, self?.state == .offline { continue }
                if self?.left == false { self?.state = state }
            }
        }
    }

    deinit { report?.finish() }

    /// Whether this table asks the phone to carry its calls at all (a table on the Claude loop does not).
    var carries: Bool { client != nil }

    func phase(_ phase: ScenePhase) {
        guard let client else {
            if phase == .background { line?.rest() }
            return
        }
        switch phase {
        case .active:
            // Back before the calls in hand finished: the leaving stops, and the relay carries on.
            leaving?.cancel()
            leaving = nil
            endBackground()
            Task { await client.start() }
        case .background:
            leave(client)
        default:
            break
        }
    }

    /// The agents left this phone for good: another device runs them, or this app is too old for them.
    func left(_ why: PhoneLine.Left) {
        left = true
        state = why == .replaced ? .replaced : .refused
        guard let client else { return }
        Task { await client.stop() }
    }

    /// The player signed in again at the table: the relay says `hello`, and the table resends the held calls.
    func signedIn() {
        guard let client, state == .signedOut else { return }
        Task { await client.signedIn() }
    }

    /// The player signed out in Settings: the calls in hand stop and the table hears it at once.
    func signedOut() {
        guard let client else { return }
        Task { await client.signedOut() }
    }

    /// The player left the table: the phone stops carrying its calls.
    func stop() {
        Task { [client, line] in
            await client?.stop()
            line?.rest()
        }
    }

    /// Asks iOS for time to finish the calls in hand and send their `done`, taking no new one, then lets
    /// the socket go. When the time runs out first, the socket goes at once: the table resends what was cut.
    /// The line goes last: the agents tell the table what those calls brought over it.
    private func leave(_ client: RelayClient) {
        background = UIApplication.shared.beginBackgroundTask(withName: "relay") { [weak self] in
            MainActor.assumeIsolated {
                self?.leaving?.cancel()
                self?.line?.rest()
                Task { await client.stop() }
                self?.endBackground()
            }
        }
        leaving = Task {
            await client.drain()
            guard !Task.isCancelled else { return }
            await client.stop()
            guard !Task.isCancelled else { return }
            line?.rest()
            endBackground()
        }
    }

    private func endBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }
}
