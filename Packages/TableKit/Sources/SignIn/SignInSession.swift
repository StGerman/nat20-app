import Foundation

public enum SignInError: Error, Equatable, CustomStringConvertible {
    case notSignedIn
    /// The callback was not this sign-in's, or brought an error instead of a code.
    case callback(String)

    public var description: String {
        switch self {
        case .notSignedIn: return "not signed in"
        case .callback(let why): return "the sign-in did not finish: \(why)"
        }
    }
}

/// What a finished sign-in says of the player, for our server and nobody else: the ID token as it came, and the
/// client id it was given to. It holds no leave to use ChatGPT.
public struct SignedInAs: Sendable, Equatable {
    public let idToken: String
    public let clientId: String

    public init(idToken: String, clientId: String) {
        (self.idToken, self.clientId) = (idToken, clientId)
    }

    /// Who the ID token names, to tell one player from another on this phone; nobody is let in by it, so nothing
    /// is checked here. Nil when the token can't be read.
    public var subject: String? {
        let parts = idToken.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, let claims = PKCE.data(base64url: String(parts[1])) else { return nil }
        return try? JSONDecoder().decode(Claims.self, from: claims).sub
    }

    private struct Claims: Decodable {
        let sub: String
    }
}

/// The phone's ChatGPT sign-in (AGT-148): the host id, client id and refresh token in a `SecretStore`,
/// the access token in memory only, refreshed when it has less than five minutes left or on a 401.
public actor SignInSession {
    /// An access token with less time than this left is refreshed before it is handed out.
    public static let margin: TimeInterval = 5 * 60

    private let store: SecretStore
    private let tokens: TokenClient
    private let now: @Sendable () -> Date
    private var access: (token: String, expires: Date, life: TimeInterval)?
    /// A refresh in flight, shared by every caller that needs a token meanwhile.
    private var refreshing: Task<String, Error>?
    /// Bumped by `signOut`: a refresh that started before it keeps nothing it brings back.
    private var signedOutCount = 0
    /// Set by `signOut` before the Keychain is touched: a refused sign-in is gone even when its refresh
    /// token could not be deleted.
    private var forgotten = false

    public init(store: SecretStore, tokens: TokenClient = TokenClient(), now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.tokens = tokens
        self.now = now
    }

    public var isSignedIn: Bool { !forgotten && store.get(.refresh) != nil }

    /// Starts a sign-in: the URL to open, and what the callback must match. `nonce` is our server's, when it will
    /// read the ID token.
    public func begin(nonce: String? = nil) throws -> PendingSignIn {
        let hostId: String
        if let kept = store.get(.hostId) {
            hostId = kept
        } else {
            hostId = "urn:uuid:\(UUID().uuidString.lowercased())"
            try store.set(.hostId, hostId)
        }
        return PendingSignIn(clientId: store.get(.clientId), hostId: hostId, nonce: nonce)
    }

    /// Finishes a sign-in from the callback's query, and gives who signed in, when the answer said so.
    @discardableResult
    public func finish(_ pending: PendingSignIn, callback query: [String: String]) async throws -> SignedInAs? {
        guard query["state"] == pending.state else { throw SignInError.callback("an older sign-in") }
        guard let code = query["code"] else { throw SignInError.callback(query["error"] ?? "no code") }
        guard let clientId = query["client_id"] ?? store.get(.clientId) else { throw SignInError.callback("no client id") }
        let before = signedOutCount
        let grant = try await tokens.exchange(code: code, clientId: clientId, verifier: pending.verifier)
        // The player signed out while the code was being exchanged: what it brought is not kept.
        guard signedOutCount == before else { throw SignInError.notSignedIn }
        try store.set(.clientId, clientId)
        try store.set(.refresh, grant.refresh)
        // Only a stored grant brings the sign-in back: a failed write leaves the old one forgotten.
        forgotten = false
        keep(grant)
        return grant.idToken.map { SignedInAs(idToken: $0, clientId: clientId) }
    }

    /// A token good for at least `margin`, refreshing first when needed.
    public func accessToken() async throws -> String {
        // A short-lived grant is good for half its life, so a token of five minutes is not refreshed on every call.
        if let access, access.expires.timeIntervalSince(now()) > min(Self.margin, access.life / 2) { return access.token }
        return try await refresh()
    }

    /// Refreshes now, as after a 401. Callers that ask while a refresh is in flight share it, so a
    /// rotated refresh token is spent once.
    public func refresh() async throws -> String {
        if let refreshing { return try await refreshing.value }
        let task = Task { try await self.refreshOnce() }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    /// One refresh. A refused one signs out; an unanswered one keeps the sign-in for the next try.
    private func refreshOnce() async throws -> String {
        guard !forgotten, let token = store.get(.refresh), let clientId = store.get(.clientId) else { throw SignInError.notSignedIn }
        let before = signedOutCount
        do {
            let grant = try await tokens.refresh(token, clientId: clientId)
            // The player signed out while this refresh was out: what it brought is not kept.
            guard signedOutCount == before else { throw SignInError.notSignedIn }
            if let next = grant.refresh { try store.set(.refresh, next) }
            keep(grant)
            return grant.access
        } catch TokenError.refused(let status, let error) {
            // Signed out whatever the Keychain says: the caller must learn the grant was refused. A refusal
            // that comes back after a sign-out and a new sign-in leaves the new one alone.
            if signedOutCount == before { try? signOut() }
            throw TokenError.refused(status: status, error: error)
        }
    }

    /// The model refused `token` right after a refresh: the sign-in is gone, unless a newer one has
    /// replaced the one that gave it.
    public func refused(_ token: String) {
        guard access?.token == token else { return }
        try? signOut()
    }

    /// Forgets the sign-in on this device; the host id stays, so the next sign-in is the same host.
    public func signOut() throws {
        signedOutCount += 1
        forgotten = true
        access = nil
        try store.set(.refresh, nil)
    }

    private func keep(_ grant: Grant) {
        access = (grant.access, now().addingTimeInterval(grant.expiresIn), grant.expiresIn)
    }
}
