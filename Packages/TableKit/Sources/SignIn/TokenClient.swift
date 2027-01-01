import Foundation

/// What the token endpoint gave back.
public struct Grant: Sendable, Equatable {
    public let access: String
    /// Rotated on refresh when the server sends a new one.
    public let refresh: String?
    public let expiresIn: TimeInterval
    /// Who signed in, signed by OpenAI: our server makes the account of it (nat20-table decision 0139). Never kept.
    public var idToken: String?
}

public enum TokenError: Error, Equatable, CustomStringConvertible {
    /// The server refused the code or the refresh token (`invalid_grant` and the like): sign in again.
    case refused(status: Int, error: String)
    /// No answer, or one that was not JSON with an access token: try again later.
    case unavailable(String)

    public var description: String {
        switch self {
        case .refused(let status, let error): return "the sign-in was refused (HTTP \(status) \(error))"
        case .unavailable(let why): return "the sign-in server did not answer: \(why)"
        }
    }
}

/// The token endpoint: the code exchange and the refresh.
public struct TokenClient: Sendable {
    public let endpoint: URL
    private let session: URLSession

    public init(endpoint: URL = SIWC.https(SIWC.authHost, "/api/accounts/oauth/token"), session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    public func exchange(code: String, clientId: String, verifier: String) async throws -> Grant {
        try await post([
            ("grant_type", "authorization_code"), ("client_id", clientId), ("code", code),
            ("code_verifier", verifier), ("redirect_uri", SIWC.redirect), ("resource", SIWC.api),
        ])
    }

    public func refresh(_ token: String, clientId: String) async throws -> Grant {
        try await post([("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", token), ("resource", SIWC.api)])
    }

    private func post(_ pairs: [(String, String)]) async throws -> Grant {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "content-type")
        request.httpBody = Data(Form.encode(pairs).utf8)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw TokenError.unavailable(error.localizedDescription)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        // Only a refused grant signs out; a 408, a 429 or any other 4xx is tried again later.
        if status == 400 || status == 401 {
            throw TokenError.refused(status: status, error: body["error"] as? String ?? "")
        }
        guard status == 200, let access = body["access_token"] as? String else {
            throw TokenError.unavailable("HTTP \(status)")
        }
        let expires = (body["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        return Grant(access: access, refresh: body["refresh_token"] as? String, expiresIn: expires, idToken: body["id_token"] as? String)
    }
}
