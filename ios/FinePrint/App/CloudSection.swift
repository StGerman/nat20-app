import Cloud
import SwiftUI

/// The player's stories in the cloud, in Settings: the language the next one is told in, and the end of the account
/// (App Store guideline 5.1.1(v)).
struct CloudSection: View {
    let words: AccountWords
    let status: Account.Status
    let cloud: CloudAccount
    let delete: @MainActor () async throws -> Void
    @AppStorage(Preferences.storyLanguage) private var language: String?
    /// The account is there to be deleted.
    @State private var open = false
    @State private var asking = false
    @State private var deleting = false
    @State private var failed = false

    var body: some View {
        Section {
            Picker(words.language, selection: $language) {
                Text(words.asPhone).tag(String?.none)
                Text(verbatim: "English").tag(Optional(Lobby.Language.en.rawValue))
                Text(verbatim: "Русский").tag(Optional(Lobby.Language.ru.rawValue))
            }
            .accessibilityIdentifier("settings.storyLanguage")
            if open {
                Button(words.delete, role: .destructive) { asking = true }.disabled(deleting || status == .signingIn)
                    .accessibilityIdentifier("settings.deleteAccount")
            }
        } header: {
            Text(words.title)
        } footer: {
            Text(failed ? words.failed : words.languageNote)
        }
        .task(id: status) { open = await cloud.isOpen }
        .alert(words.ask, isPresented: $asking) {
            Button(words.delete, role: .destructive, action: goAway)
            Button(words.keep, role: .cancel) {}
        } message: {
            Text(words.whatGoes)
        }
    }

    private func goAway() {
        (deleting, failed) = (true, false)
        Task {
            do { try await delete() } catch { failed = true }
            deleting = false
        }
    }
}
