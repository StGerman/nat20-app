import SwiftUI
import TableUI

/// Sign in (design §7.6, spec §5.2): a title page with the name, the line that says who plays the
/// others and on whose plan, and one button with words alone until OpenAI says yes to its mark (S3).
struct SignInScreen: View {
    let account: Account
    private let words = Words.current
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text(words.appName).font(Typeface.title).foregroundStyle(Theme.ink)
            Text(words.signInLine).font(Typeface.line).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
            Spacer()
            if account.status == .failed {
                Text(words.signInFailed).font(.callout).foregroundStyle(Theme.harm).accessibilityIdentifier("signin.failed")
            }
            Button(action: account.signIn) {
                HStack(spacing: 10) {
                    if account.status == .signingIn { ProgressView().tint(scheme == .dark ? .black : .white) }
                    Text(account.status == .signingIn ? words.signingIn : words.signIn).font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                .background(scheme == .dark ? Color.white : Color.black, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(account.status == .signingIn)
            .accessibilityIdentifier("signin.button")
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .background(Theme.ground.ignoresSafeArea())
    }
}
