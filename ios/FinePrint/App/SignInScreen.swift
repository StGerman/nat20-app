import SwiftUI
import TableUI

/// Sign in (design §7.6, spec §5.2): a title page with the name, the line that says who plays the
/// others and on whose plan, and one button with words alone until OpenAI says yes to its mark (S3).
struct SignInScreen: View {
    let account: Account
    private let words = Words.current
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TitlePage(name: words.appName, line: words.signInLine, busy: account.status == .signingIn) { foot }
    }

    private var foot: some View {
        VStack(spacing: 20) {
            if account.cloud != nil {
                Text(words.cloud.recorded).font(.footnote).foregroundStyle(Theme.ink3).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("signin.recorded")
            }
            if account.status == .failed {
                Text(words.signInFailed).font(.callout).foregroundStyle(Theme.harm).accessibilityIdentifier("signin.failed")
            }
            Button(action: account.signIn) {
                // No spinner: the hairline above draws while the sheet is out.
                Text(account.status == .signingIn ? words.signingIn : words.signIn).font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                    .background(scheme == .dark ? Color.white : Color.black, in: Capsule())
            }
            .buttonStyle(PressStyle(in: Capsule(), on: .ink))
            .disabled(account.status == .signingIn)
            .accessibilityIdentifier("signin.button")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }
}
