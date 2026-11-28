import AuthenticationServices
import SwiftUI
import UIKit

@main
struct SignInSpikeApp: App {
    @StateObject private var spike = Spike()

    var body: some Scene {
        WindowGroup { ContentView(spike: spike) }
    }
}

/// One line of the report. Never holds a token.
struct Step: Identifiable {
    let id = UUID()
    let name: String
    let ok: Bool
    let detail: String
}

enum Browser: String, CaseIterable, Identifiable {
    case sheet = "Sheet in the app"
    case safari = "Safari app"
    var id: String { rawValue }
}

/// The window the sheet is shown over, picked on the main actor before the sheet starts.
final class Anchor: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let window: UIWindow

    init(_ window: UIWindow) {
        self.window = window
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window
    }
}

@MainActor
final class Spike: ObservableObject {
    @Published var steps: [Step] = []
    @Published var busy = false
    @Published var browser: Browser = .sheet
    private var session: ASWebAuthenticationSession?
    /// The sheet holds its context provider weakly, so the spike keeps it.
    private var anchor: Anchor?
    private var background: UIBackgroundTaskIdentifier = .invalid

    private func record(_ name: String, _ ok: Bool, _ detail: String) {
        steps.append(Step(name: name, ok: ok, detail: detail))
    }

    private func done() {
        busy = false
        endBackground()
    }

    private func endBackground() {
        if background != .invalid {
            UIApplication.shared.endBackgroundTask(background)
            background = .invalid
        }
    }

    private func appState() -> String {
        switch UIApplication.shared.applicationState {
        case .active: return "active"
        case .inactive: return "inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }

    // MARK: Sign in, one call, one refresh

    func signIn() {
        busy = true
        steps = []
        let browser = self.browser
        Task {
            defer { done() }
            do {
                let hostId = Keychain.get("host") ?? {
                    let id = "urn:uuid:\(UUID().uuidString.lowercased())"
                    Keychain.set("host", id)
                    return id
                }()
                let knownClient = Keychain.get("client_id")
                let verifier = PKCE.random(32)
                let state = PKCE.random(16)
                let loopback = Loopback(expecting: state)
                try await loopback.start()
                record("1 listener on 127.0.0.1:1455", true, "ready, client id \(knownClient == nil ? "to be registered" : "kept from an earlier sign-in")")

                let url = Token.authorizeURL(clientId: knownClient, hostId: hostId, state: state, verifier: verifier)
                let opened = Date()
                open(url, in: browser, loopback: loopback)
                record("2 browser opened", true, browser.rawValue)

                let query: [String: String]
                do {
                    query = try await loopback.callback(timeout: 600)
                } catch {
                    // Close the sheet with the listener, or it stays up on a page whose callback is gone.
                    session?.cancel()
                    session = nil
                    loopback.stop()
                    record("3 callback reached the app", false, "\(error)")
                    return
                }
                let appNow = appState()
                session?.cancel()
                session = nil
                loopback.stop()
                let seconds = Int(Date().timeIntervalSince(opened))
                guard let code = query["code"] else {
                    record("3 callback reached the app", false, "no code: \(query["error"] ?? "?") \(query["error_description"] ?? "")")
                    return
                }
                let clientId = query["client_id"] ?? knownClient ?? ""
                record("3 callback reached the app", true, "after \(seconds) s, app \(appNow), client id \(clientId.hasPrefix("oaiapp_") ? "oaiapp_…" : "other")")

                let (status, body) = try await Token.post([
                    ("grant_type", "authorization_code"), ("client_id", clientId), ("code", code),
                    ("code_verifier", verifier), ("redirect_uri", SIWC.redirect), ("resource", SIWC.api),
                ])
                guard status == 200, let access = body["access_token"] as? String else {
                    record("4 token", false, "HTTP \(status) \(body["error"] ?? "") \(body["error_description"] ?? "")")
                    return
                }
                Keychain.set("client_id", clientId)
                Keychain.set("refresh", body["refresh_token"] as? String)
                record("4 token", true, "expires in \(body["expires_in"] ?? "?") s, refresh token \(body["refresh_token"] == nil ? "no" : "yes")")

                await callModel(access, step: "5 one model call")
                await refresh(step: "6 refresh", thenCall: false)
            } catch {
                record("error", false, "\(error)")
            }
        }
    }

    /// The second launch's check: the kept refresh token gives a new access token, which works.
    func refreshOnly() {
        busy = true
        steps = []
        Task {
            defer { done() }
            await refresh(step: "refresh from the Keychain", thenCall: true)
        }
    }

    func forget() {
        for key in ["host", "client_id", "refresh"] { Keychain.set(key, nil) }
        steps = [Step(name: "forgotten", ok: true, detail: "host id, client id and refresh token removed")]
    }

    private func refresh(step: String, thenCall: Bool) async {
        guard let clientId = Keychain.get("client_id"), let token = Keychain.get("refresh") else {
            record(step, false, "nothing kept: sign in first")
            return
        }
        do {
            let (status, body) = try await Token.post([
                ("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", token), ("resource", SIWC.api),
            ])
            guard status == 200, let access = body["access_token"] as? String else {
                record(step, false, "HTTP \(status) \(body["error"] ?? "")")
                return
            }
            if let next = body["refresh_token"] as? String { Keychain.set("refresh", next) }
            record(step, true, "new access token, expires in \(body["expires_in"] ?? "?") s")
            if thenCall { await callModel(access, step: "one model call after refresh") }
        } catch {
            record(step, false, "\(error)")
        }
    }

    private func callModel(_ token: String, step: String) async {
        let report = await Responses.call(
            token: token,
            instructions: "Ты Рассказчик за столом. Одна короткая фраза по-русски, простым голосом.",
            input: "Скажи игроку, что вход прошёл и стол ждёт."
        )
        if let error = report.error {
            record(step, false, "HTTP \(report.status), \(report.msTotal) ms: \(error)")
            return
        }
        let f = report.fold
        let tokens = "in \(f.inputTokens ?? -1), cached \(f.cachedTokens ?? -1), out \(f.outputTokens ?? -1)"
        record(step, true, "\(f.model ?? SIWC.model), first token \(report.msFirstToken ?? -1) ms, total \(report.msTotal) ms, \(tokens): «\(f.text.prefix(160))»")
    }

    private func open(_ url: URL, in browser: Browser, loopback: Loopback) {
        switch browser {
        case .sheet:
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: SIWC.unusedScheme) { _, error in
                // The app closes the sheet itself once the loopback has the code; a sheet the player
                // closed first ends the wait.
                if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    loopback.fail(LoopbackError.closed)
                }
            }
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
                loopback.fail(LoopbackError.sheet("no window to show it over"))
                return
            }
            let anchor = Anchor(scene.keyWindow ?? UIWindow(windowScene: scene))
            self.anchor = anchor
            session.presentationContextProvider = anchor
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            if !session.start() { loopback.fail(LoopbackError.sheet("start() returned false")) }
        case .safari:
            // The app goes to the background while Safari is up: ask for time so the listener lives.
            let asked = Date()
            background = UIApplication.shared.beginBackgroundTask(withName: "sign-in") {
                // iOS calls this on the main thread when the time is up, and wants the task ended
                // before it returns. The wait ends here too, so the attempt finishes when the app is
                // back instead of holding the buttons until the ten-minute deadline.
                MainActor.assumeIsolated {
                    self.record("background time ran out", false, "after \(Int(Date().timeIntervalSince(asked))) s in Safari")
                    loopback.fail(LoopbackError.backgroundTimeUp)
                    loopback.stop()
                    self.endBackground()
                }
            }
            UIApplication.shared.open(url)
        }
    }

    // MARK: Report

    func report() -> String {
        let device = UIDevice.current
        var lines = ["Sign-in spike, \(device.model), iOS \(device.systemVersion), \(Date().formatted(.iso8601))"]
        lines += steps.map { "\($0.ok ? "ok  " : "FAIL") \($0.name): \($0.detail)" }
        return lines.joined(separator: "\n")
    }
}

struct ContentView: View {
    @ObservedObject var spike: Spike

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Browser", selection: $spike.browser) {
                        ForEach(Browser.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Button("Sign in with ChatGPT") { spike.signIn() }
                        .disabled(spike.busy)
                    Button("Refresh and call again") { spike.refreshOnly() }
                        .disabled(spike.busy)
                    Button("Forget the sign-in", role: .destructive) { spike.forget() }
                        .disabled(spike.busy)
                }
                Section("Report") {
                    if spike.busy { ProgressView() }
                    ForEach(spike.steps) { step in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(step.ok ? "✓" : "✗") \(step.name)").font(.headline)
                            Text(step.detail).font(.footnote).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                    Button("Copy the report") { UIPasteboard.general.string = spike.report() }
                        .disabled(spike.steps.isEmpty)
                }
            }
            .navigationTitle("Sign-in spike")
        }
    }
}
