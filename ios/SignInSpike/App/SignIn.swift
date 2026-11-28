import CryptoKit
import Foundation
import Security

/// Sign in with ChatGPT, open-source flow, as the 2026-11-21 spike on Stas's Mac ran it
/// (project file engine/siwc/spike.mjs): PKCE S256, the browser comes back to 127.0.0.1:1455.
enum SIWC {
    static let auth = "https://auth.openai.com/api/accounts"
    static let api = "https://api.openai.com/v1"
    static let port: UInt16 = 1455
    static let redirect = "http://127.0.0.1:1455/auth/callback"
    static let scope = "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct"
    /// The Narrator's model (Stas, 2026-11-21).
    static let model = "gpt-6.1-terra"
    /// Never opened: the sheet is closed by the app once the loopback has the code.
    static let unusedScheme = "fineprint-spike"
}

enum PKCE {
    static func random(_ count: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return base64url(Data(bytes))
    }

    static func challenge(_ verifier: String) -> String {
        base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// `application/x-www-form-urlencoded` and query strings: everything but RFC 3986 unreserved is escaped.
enum Form {
    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func encode(_ pairs: [(String, String)]) -> String {
        pairs.map { "\(escape($0.0))=\(escape($0.1))" }.joined(separator: "&")
    }

    static func escape(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}

enum Token {
    /// The authorize URL. With no client id yet, the flow registers one (`dynamic_agent_client`)
    /// and the callback brings it back as `client_id`.
    static func authorizeURL(clientId: String?, hostId: String, state: String, verifier: String) -> URL {
        var pairs: [(String, String)] = [("client_id", clientId ?? "dynamic_agent_client")]
        if clientId == nil { pairs.append(("agent_name_hint", "Fine Print")) }
        pairs += [
            ("ext_agent_host_id", hostId),
            ("response_type", "code"),
            ("redirect_uri", SIWC.redirect),
            ("scope", SIWC.scope),
            ("resource", SIWC.api),
            ("state", state),
            ("nonce", PKCE.random(16)),
            ("code_challenge_method", "S256"),
            ("code_challenge", PKCE.challenge(verifier)),
        ]
        return URL(string: "\(SIWC.auth)/authorize?\(Form.encode(pairs))")!
    }

    /// POSTs to the token endpoint; returns the HTTP status and the JSON body.
    static func post(_ pairs: [(String, String)]) async throws -> (Int, [String: Any]) {
        var request = URLRequest(url: URL(string: "\(SIWC.auth)/oauth/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "content-type")
        request.httpBody = Data(Form.encode(pairs).utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, body)
    }
}

/// The few values kept between launches, in the Keychain. Never printed, never in the report.
enum Keychain {
    private static let service = "dev.nat20.signinspike"

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ key: String, _ value: String?) {
        let match: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(match as CFDictionary)
        guard let value else { return }
        var add = match
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}
