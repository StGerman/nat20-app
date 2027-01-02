import AuthenticationServices
import Cloud
import SignIn
import SwiftUI
import UIKit

/// The phone's ChatGPT sign-in, for the views: the in-app sheet over the loopback listener, as the
/// spike ran it (nat20-app #4). The tokens stay in `SignInSession`; nothing here holds one.
@MainActor @Observable
final class Account {
    enum Status: Equatable {
        /// Not read from the Keychain yet: the app shows its paper and nothing else.
        case unknown
        case signedOut, signingIn, signedIn
        case failed
    }

    private(set) var status: Status
    let session: SignInSession
    /// The player's account with our lobby; nil where there is no lobby.
    let cloud: CloudAccount?
    /// The models the sign-in offers, for the Narrator's in Settings.
    let models: ModelList
    /// Hears that somebody signed in, and whether it is the player the phone's cloud account is of.
    var signedInAnew: @MainActor (_ same: Bool) -> Void = { _ in }
    private var sheet: ASWebAuthenticationSession?
    /// The sheet holds its context provider weakly, so the account keeps it.
    private var anchor: SheetAnchor?

    init(session: SignInSession, cloud: CloudAccount? = nil, models: ModelList? = nil) {
        (self.session, self.cloud) = (session, cloud)
        let file = URL.cachesDirectory.appending(path: "models.json")
        self.models = models ?? ModelList(file: file, ask: { try await ModelsClient().models(for: session) })
        status = .unknown
        Task { await check() }
    }

    /// Reads the sign-in from the session: after a refused refresh it signed out on its own.
    func check() async {
        let signedIn = await session.isSignedIn
        // A sign-in that started meanwhile owns the status.
        guard status != .signingIn else { return }
        status = signedIn ? .signedIn : .signedOut
    }

    func signIn() {
        guard status != .signingIn else { return }
        status = .signingIn
        Task {
            do {
                let same = try await run()
                await models.forget()
                // Signed out meanwhile, as with a deleted account: what the sign-in brought is not kept.
                guard await session.isSignedIn else { return status = .signedOut }
                // Before the status says so: on that, a table goes on with the calls it held.
                signedInAnew(same)
                status = .signedIn
            } catch LoopbackError.ended(Self.closed) {
                // The player closed the sheet: no failure, the screen returns to its first state (spec S2).
                await stay(or: .signedOut)
            } catch {
                await stay(or: .failed)
            }
        }
    }

    /// A sign-in that came to nothing leaves the one before it as it was.
    private func stay(or otherwise: Status) async {
        status = await session.isSignedIn ? .signedIn : otherwise
    }

    func signOut() {
        Task {
            // Whoever signs in next has their own account.
            await cloud?.forget()
            try? await session.signOut()
            // What the session holds now, not what was asked: a Keychain that refused keeps the sign-in.
            await check()
        }
    }

    /// Why the wait ended when the player closed the sheet.
    private nonisolated static let closed = "closed by the player"

    /// Whether the player is the one the phone knew.
    private func run() async throws -> Bool {
        // No lobby now: the sign-in goes on, and the New story page asks for it again.
        let nonce = try? await cloud?.nonce()
        let pending = try await session.begin(nonce: nonce)
        let query: [String: String]
        if let given = Hooks.callback(to: pending) { query = given } else { query = try await callback(to: pending) }
        let player = try await session.finish(pending, callback: query)
        return await cloud?.signedIn(player, withNonce: nonce != nil) ?? true
    }

    /// Shows the sheet and waits for what it brings.
    private func callback(to pending: PendingSignIn) async throws -> [String: String] {
        let loopback = Loopback(expecting: pending.state)
        try await loopback.start()
        defer { loopback.stop() }
        open(pending.url, loopback: loopback)
        defer { closeSheet() }
        return try await loopback.callback(timeout: .seconds(600))
    }

    private func open(_ url: URL, loopback: Loopback) {
        // The callback comes over the loopback, so the scheme is one nothing opens; the app closes the
        // sheet itself once the code is in. A sheet the player closed first ends the wait.
        let sheet = ASWebAuthenticationSession(url: url, callbackURLScheme: "fineprint-signin") { _, error in
            // Closed by the player, or never shown: either way the wait ends now.
            guard let error else { return }
            let closed = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
            loopback.end(closed ? Self.closed : "the sign-in sheet ended: \(error.localizedDescription)")
        }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            loopback.end("no window to show the sheet over")
            return
        }
        let anchor = SheetAnchor(scene.keyWindow ?? UIWindow(windowScene: scene))
        self.anchor = anchor
        sheet.presentationContextProvider = anchor
        sheet.prefersEphemeralWebBrowserSession = false
        self.sheet = sheet
        if !sheet.start() { loopback.end("the sign-in sheet did not open") }
    }

    private func closeSheet() {
        sheet?.cancel()
        sheet = nil
        anchor = nil
    }
}

/// The window the sheet is shown over, picked on the main actor before the sheet starts.
final class SheetAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let window: UIWindow

    init(_ window: UIWindow) {
        self.window = window
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window
    }
}
