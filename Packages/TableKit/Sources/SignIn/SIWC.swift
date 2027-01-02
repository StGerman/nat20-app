import CryptoKit
import Foundation
import Security

/// Sign in with ChatGPT, the open-source flow as the iPhone spike ran it (nat20-app #4; brief §3):
/// PKCE S256, and the sign-in page comes back to a listener on 127.0.0.1:1455 inside the app.
public enum SIWC {
    public static let authHost = "auth.openai.com"
    public static let api = "https://api.openai.com/v1"
    public static let port: UInt16 = 1455
    public static let redirect = "http://127.0.0.1:1455/auth/callback"
    public static let scope = "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct"
    /// What the sign-in page calls the app the first time, when the flow registers it.
    public static let agentName = "Fine Print"

    /// An https URL from its parts, so no URL is force-unwrapped from a string.
    public static func https(_ host: String, _ path: String, query: String? = nil) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.path = path
        parts.percentEncodedQuery = query
        guard let url = parts.url else { preconditionFailure("not a URL: https://\(host)\(path)") }
        return url
    }
}

/// RFC 7636 values.
public enum PKCE {
    /// `count` random bytes as base64url, no padding.
    public static func random(_ count: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        precondition(status == errSecSuccess, "the system random source failed: \(status)")
        return base64url(Data(bytes))
    }

    public static func challenge(_ verifier: String) -> String {
        base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    public static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// What `base64url` was made from; nil when it is none.
    static func data(base64url: String) -> Data? {
        let plain = base64url.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        return Data(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4))
    }
}

/// `application/x-www-form-urlencoded` and query strings: everything but RFC 3986 unreserved is escaped.
public enum Form {
    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    public static func encode(_ pairs: [(String, String)]) -> String {
        pairs.map { "\(escape($0.0))=\(escape($0.1))" }.joined(separator: "&")
    }

    public static func escape(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}

/// One sign-in in progress: what the callback must match and what the token exchange needs.
public struct PendingSignIn: Sendable {
    public let state: String
    public let verifier: String
    public let url: URL

    /// The authorize URL. With no client id yet, the flow registers one (`dynamic_agent_client`) and
    /// the callback brings it back as `client_id`. `nonce` comes back inside the ID token: whoever reads that
    /// token gives their own here.
    public init(clientId: String?, hostId: String, nonce: String? = nil) {
        state = PKCE.random(16)
        verifier = PKCE.random(32)
        url = Self.authorizeURL(clientId: clientId, hostId: hostId, state: state, verifier: verifier, nonce: nonce ?? PKCE.random(16))
    }

    static func authorizeURL(clientId: String?, hostId: String, state: String, verifier: String, nonce: String) -> URL {
        var pairs: [(String, String)] = [("client_id", clientId ?? "dynamic_agent_client")]
        if clientId == nil { pairs.append(("agent_name_hint", SIWC.agentName)) }
        pairs += [
            ("ext_agent_host_id", hostId),
            ("response_type", "code"),
            ("redirect_uri", SIWC.redirect),
            ("scope", SIWC.scope),
            ("resource", SIWC.api),
            ("state", state),
            ("nonce", nonce),
            ("code_challenge_method", "S256"),
            ("code_challenge", PKCE.challenge(verifier)),
        ]
        return SIWC.https(SIWC.authHost, "/api/accounts/authorize", query: Form.encode(pairs))
    }
}
