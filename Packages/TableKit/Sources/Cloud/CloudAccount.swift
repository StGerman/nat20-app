import Foundation
import SignIn

/// The player's account with our lobby (nat20-table decision 0139): its token is in the Keychain, and goes to the
/// lobby and nowhere else. A lobby that no longer knows the token ends it here too.
public actor CloudAccount {
    private let store: SecretStore
    private let lobby: LobbyClient
    /// Bumped by `forget`: a sign-up that started before it keeps nothing it brings back.
    private var forgotten = 0

    public init(store: SecretStore, lobby: LobbyClient) {
        (self.store, self.lobby) = (store, lobby)
    }

    /// Whether this phone has an account's token.
    public var isOpen: Bool { store.get(.account) != nil }

    /// What the next ChatGPT sign-in must carry to be good for a sign-up.
    public func nonce() async throws -> String { try await lobby.nonce().nonce }

    /// Makes the account of a finished sign-in, or finds it again.
    public func signUp(_ player: SignedInAs) async throws {
        let before = forgotten
        let made = try await lobby.signUp(Lobby.SignUp(clientId: player.clientId, idToken: player.idToken))
        guard before == forgotten else { throw SignInError.notSignedIn }
        try store.set(.account, made.accountToken)
    }

    /// Somebody has just signed in with ChatGPT. False when they may be another player than the account here is of:
    /// its token goes then. Theirs comes from a sign-up, for a sign-in that carried the lobby's nonce; without one,
    /// or with no answer, the app asks for a sign-in again.
    public func signedIn(_ player: SignedInAs?, withNonce: Bool) async -> Bool {
        let subject = player?.subject
        let same = subject != nil && subject == store.get(.player)
        if !same { forget() }
        try? store.set(.player, subject)
        if withNonce, let player { try? await signUp(player) }
        return same
    }

    /// Forgets the account on this phone; its stories stay in the cloud.
    public func forget() {
        forgotten += 1
        for key in [SecretKey.account, .player] { try? store.set(key, nil) }
    }

    public func stories() async throws -> [Lobby.StoryInfo] { try await asked { try await $0.stories($1).stories } }

    public func heroes() async throws -> [Lobby.OwnHero] { try await asked { try await $0.heroes($1).heroes } }

    public func adventures(in language: Lobby.Language) async throws -> [Lobby.Offer] {
        try await asked { try await $0.adventures(in: language, $1).adventures }
    }

    public func open(_ story: Lobby.OpenStory) async throws -> Lobby.StoryOpened { try await asked { try await $0.open(story, $1) } }

    public func picture(_ path: String) async throws -> Data { try await asked { try await $0.picture(path, $1) } }

    /// Deletes the story with its save. One the lobby no longer has is deleted already.
    public func deleteStory(_ id: String) async throws {
        do {
            _ = try await asked { try await $0.deleteStory(id, $1) }
        } catch LobbyFailure.refused(.noStory) {}
    }

    /// Deletes the account with all it has, and forgets it here. One the lobby no longer knows is deleted already.
    public func delete() async throws {
        let token = store.get(.account)
        do {
            _ = try await asked { try await $0.deleteAccount($1) }
        } catch LobbyFailure.refused(.noAccount) {}
        // Another player may have signed in meanwhile: theirs stays.
        if store.get(.account) == token { forget() }
    }

    private func asked<T: Sendable>(_ call: @Sendable (LobbyClient, String) async throws -> T) async throws -> T {
        guard let token = store.get(.account) else { throw LobbyFailure.refused(.noAccount) }
        do {
            return try await call(lobby, token)
        } catch LobbyFailure.refused(.noAccount) {
            // A sign-up may have brought another meanwhile: that one stays.
            if store.get(.account) == token { forget() }
            throw LobbyFailure.refused(.noAccount)
        }
    }
}
