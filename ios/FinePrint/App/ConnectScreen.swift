import SwiftUI
import TableLink
import UIKit

/// Where the player pastes the table's link, and signs in with ChatGPT.
struct ConnectScreen: View {
    let account: Account
    /// The last table's link, offered again.
    let kept: TableLink?
    let sit: (TableLink) -> Void

    @State private var text = ""
    @State private var refused = false
    private let words = Words.current

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(words.linkPrompt).foregroundStyle(.secondary)
                    TextField(words.linkPlaceholder, text: $text, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .lineLimit(1...3)
                    Button(words.paste) { text = UIPasteboard.general.string ?? "" }
                    Button(words.sitDown) { sitDown() }
                        .disabled(text.isEmpty)
                    if refused { Text(words.notALink).foregroundStyle(.red) }
                }
                if let kept {
                    Section {
                        Button("\(words.lastTable): \(kept.host)") { sit(kept) }
                    }
                }
                Section(words.chatGPT) { AccountRow(account: account, words: words) }
            }
            .navigationTitle(words.appName)
        }
    }

    private func sitDown() {
        guard let link = TableLink(text) else {
            refused = true
            return
        }
        refused = false
        sit(link)
    }
}

private struct AccountRow: View {
    let account: Account
    let words: Words

    var body: some View {
        switch account.status {
        case .signedIn:
            Label(words.signedIn, systemImage: "checkmark.circle")
            Button(words.signOut, role: .destructive) { account.signOut() }
        case .signingIn:
            HStack {
                ProgressView()
                Text(words.signingIn)
            }
        case .signedOut, .failed:
            if account.status == .failed { Text(words.signInFailed).foregroundStyle(.red) }
            Button(words.signIn) { account.signIn() }
        }
    }
}
