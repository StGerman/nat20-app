import Screen
import Seat
import SwiftUI

/// The level-up page (CON-88, canvas page "LevelUp"): the hero has learned more, and each option by
/// its name with the line on it, the suggested one marked. No numbers. It draws a `LevelUpScreen`.
struct LevelUpPage: View {
    let page: LevelUpScreen
    let language: String
    let send: (Wire.PlayerIntent) -> Void

    private var words: LevelUpWords { LevelUpWords(language) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(words.learned(page.hero)).font(Typeface.literata(28, relativeTo: .title).weight(.semibold))
                    .foregroundStyle(Theme.ink).frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Rectangle().fill(Theme.rule).frame(height: 1.5).accessibilityHidden(true)
                Text(page.lead ?? words.choose).font(Typeface.narration).foregroundStyle(Theme.ink)
                VStack(spacing: 8) {
                    ForEach(page.options, id: \.number) { option in row(option) }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .accessibilityIdentifier("levelUp")
    }

    private func row(_ option: LevelUpScreen.Option) -> some View {
        Button {
            send(.option(.init(number: option.number)))
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(option.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    if option.suggested {
                        Text(words.suggested).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                }
                if let line = option.line {
                    Text(line).font(.subheadline).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).stroke(option.suggested ? Theme.accent : Theme.rule, lineWidth: option.suggested ? 2 : 1)
            }
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 14)))
        .accessibilityHint(option.suggested ? words.suggested : "")
    }
}

/// The level-up page's own words the table does not send, in the table's language. Each goes to Vera
/// before Stas.
struct LevelUpWords {
    let choose: String
    let suggested: String
    private let learnedLine: String

    init(_ language: String) {
        let ru = language == "ru"
        learnedLine = ru ? "{0} умеет больше" : "{0} has learned more"
        choose = ru ? "Выбери, что взять." : "Choose what to take."
        suggested = ru ? "Предложено" : "Suggested"
    }

    func learned(_ name: String) -> String { learnedLine.replacingOccurrences(of: "{0}", with: name) }
}
