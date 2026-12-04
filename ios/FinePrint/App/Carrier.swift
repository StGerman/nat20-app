import Relay
import SignIn
import SwiftUI
import TableLink
import UIKit

extension SignInSession: @retroactive TokenSource {}

/// The phone carrying the table's model calls (CON-35): the relay client for the table's link, started
/// while the app is in front and let go, after the calls in flight finish, when it leaves the screen.
/// The table waits meanwhile and resends what was cut short.
@MainActor @Observable
final class Carrier {
    private(set) var state: RelayClient.State = .connecting
    private let client: RelayClient?
    /// Ends the state stream when the carrier goes, so its listening task ends too.
    private let report: AsyncStream<RelayClient.State>.Continuation?
    private var background: UIBackgroundTaskIdentifier = .invalid
    /// Finishing the calls in hand before the socket goes, while the app leaves the screen.
    private var leaving: Task<Void, Never>?

    init(link: TableLink, account: Account) {
        guard let url = link.relayURL else {
            client = nil
            report = nil
            return
        }
        let (states, report) = AsyncStream<RelayClient.State>.makeStream()
        self.report = report
        client = RelayClient(url: url, runner: CallRunner(tokens: account.session), onState: { report.yield($0) })
        Task { [weak self] in
            for await state in states {
                // Trying again after a drop is still no table, for the player: no banner that comes and goes.
                if state == .connecting, self?.state == .offline { continue }
                self?.state = state
            }
        }
    }

    deinit { report?.finish() }

    /// Whether this table asks the phone to carry its calls at all (a table on the Claude loop does not).
    var carries: Bool { client != nil }

    func phase(_ phase: ScenePhase) {
        guard let client else { return }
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
        guard let client else { return }
        Task { await client.stop() }
    }

    /// Asks iOS for time to finish the calls in hand and send their `done`, taking no new one, then lets
    /// the socket go. When the time runs out first, the socket goes at once: the table resends what was cut.
    private func leave(_ client: RelayClient) {
        background = UIApplication.shared.beginBackgroundTask(withName: "relay") { [weak self] in
            MainActor.assumeIsolated {
                self?.leaving?.cancel()
                Task { await client.stop() }
                self?.endBackground()
            }
        }
        leaving = Task {
            await client.drain()
            guard !Task.isCancelled else { return }
            await client.stop()
            endBackground()
        }
    }

    private func endBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }
}
