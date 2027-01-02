import Foundation
import Security

/// The few values kept between launches: the host id, the client id, the refresh token, the account's token, and the
/// links of the last table and of the stories, with their tokens (picture-book system design §9). Never printed, never
/// logged, never on a wire but the one each is for.
public protocol SecretStore: Sendable {
    func get(_ key: SecretKey) -> String?
    /// Writes the value, or removes it when nil. Throws when the store refused.
    func set(_ key: SecretKey, _ value: String?) throws
}

public enum SecretKey: String, CaseIterable, Sendable {
    case hostId = "host"
    case clientId = "client_id"
    case refresh
    /// The last table's link: its seat and relay tokens live only as long as that run, but a token is a token.
    case lastTable = "last_table"
    /// The links of the stories the phone keeps, by the run's id, as JSON.
    case stories
    /// What opens the player's account in the cloud.
    case account
    /// Whose that account is, as ChatGPT names them, to tell the next one who signs in from them.
    case player
}

public struct KeychainError: Error, Equatable, CustomStringConvertible {
    public let status: OSStatus
    public var description: String { "the Keychain refused (\(status))" }
}

/// The Keychain, this device only, readable after the first unlock (a call may run while the phone is locked).
public struct KeychainStore: SecretStore {
    private let service: String

    public init(service: String = "dev.nat20.fineprint") {
        self.service = service
    }

    public func get(_ key: SecretKey) -> String? {
        var query = match(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(bytes: data, encoding: .utf8)
    }

    /// Updates the item when it is there and adds it when not, checking each status (the spike's
    /// review: a delete then an add could lose the refresh token between the two).
    public func set(_ key: SecretKey, _ value: String?) throws {
        guard let value else {
            let status = SecItemDelete(match(key) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
            return
        }
        let data = Data(value.utf8)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(match(key) as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw KeychainError(status: status) }
        var add = match(key)
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let added = SecItemAdd(add as CFDictionary, nil)
        guard added == errSecSuccess else { throw KeychainError(status: added) }
    }

    private func match(_ key: SecretKey) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
        ]
    }
}

/// A store in memory, for tests and previews.
public final class MemoryStore: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [SecretKey: String] = [:]

    public init(_ values: [SecretKey: String] = [:]) {
        self.values = values
    }

    public func get(_ key: SecretKey) -> String? {
        lock.withLock { values[key] }
    }

    public func set(_ key: SecretKey, _ value: String?) throws {
        lock.withLock { values[key] = value }
    }
}
