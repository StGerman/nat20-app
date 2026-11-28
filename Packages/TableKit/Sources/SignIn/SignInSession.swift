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

/// The phone's ChatGPT sign-in (AGT-148): the host id, client id and refresh token in a `SecretStore`,
/// the access token in memory only, refreshed when it has less than five minutes left or on a 401.
public actor SignInSession {
    /// An access token with less time than this left is refreshed before it is handed out.
    public static let margin: TimeInterval = 5 * 60

    private let store: SecretStore
    private let tokens: TokenClient
    private let now: @Sendable () -> Date
    private var access: (token: String, expires: Date)?
    /// A refresh in flight, shared by every caller that needs a token meanwhile.
    private var refreshing: Task<String, Error>?

    public init(store: SecretStore, tokens: TokenClient = TokenClient(), now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.tokens = tokens
        self.now = now
    }

    public var isSignedIn: Bool { store.get(.refresh) != nil }

    /// Starts a sign-in: the URL to open, and what the callback must match.
    public func begin() throws -> PendingSignIn {
        let hostId: String
        if let kept = store.get(.hostId) {
            hostId = kept
        } else {
            hostId = "urn:uuid:\(UUID().uuidString.lowercased())"
            try store.set(.hostId, hostId)
        }
        return PendingSignIn(clientId: store.get(.clientId), hostId: hostId)
    }

    /// Finishes a sign-in from the callback's query.
    public func finish(_ pending: PendingSignIn, callback query: [String: String]) async throws {
        guard query["state"] == pending.state else { throw SignInError.callback("an older sign-in") }
        guard let code = query["code"] else { throw SignInError.callback(query["error"] ?? "no code") }
        guard let clientId = query["client_id"] ?? store.get(.clientId) else { throw SignInError.callback("no client id") }
        let grant = try await tokens.exchange(code: code, clientId: clientId, verifier: pending.verifier)
        try store.set(.clientId, clientId)
        try store.set(.refresh, grant.refresh)
        keep(grant)
    }

    /// A token good for at least `margin`, refreshing first when needed.
    public func accessToken() async throws -> String {
        if let access, access.expires.timeIntervalSince(now()) > Self.margin { return access.token }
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
        guard let token = store.get(.refresh), let clientId = store.get(.clientId) else { throw SignInError.notSignedIn }
        do {
            let grant = try await tokens.refresh(token, clientId: clientId)
            if let next = grant.refresh { try store.set(.refresh, next) }
            keep(grant)
            return grant.access
        } catch TokenError.refused(let status, let error) {
            try signOut()
            throw TokenError.refused(status: status, error: error)
        }
    }

    /// Forgets the sign-in on this device; the host id stays, so the next sign-in is the same host.
    public func signOut() throws {
        access = nil
        try store.set(.refresh, nil)
    }

    private func keep(_ grant: Grant) {
        access = (grant.access, now().addingTimeInterval(grant.expiresIn))
    }
}
