#if os(macOS)
    import AppKit
    import Launcher
    import SwiftUI
    import TableUI

    /// The menu's one window under the mark (design §3): 344 pt of paper, one screen for the state.
    public struct MenuView: View {
        @Bindable var model: MenuModel

        public init(model: MenuModel) {
            self.model = model
        }

        public var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                if let question = model.question {
                    QuestionScreen(model: model, question: question)
                } else if model.showsSettings {
                    SettingsScreen(model: model)
                } else {
                    screen
                }
            }
            .padding(16)
            .frame(width: 344, alignment: .topLeading)
            .overlay(alignment: .topTrailing) {
                if model.question == nil, !model.showsSettings {
                    Button {
                        model.showsSettings = true
                    } label: {
                        Image(systemName: "gearshape").frame(width: 26, height: 26).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(Theme.ink3).accessibilityLabel("Settings").padding(12)
                }
            }
            .background(Theme.ground)
            .foregroundStyle(Theme.ink)
            .onAppear(perform: model.opened)
            .onDisappear(perform: model.closed)
        }

        @ViewBuilder private var screen: some View {
            switch model.state {
            case .idle:
                if model.preflight.map({ !$0.checkout || !$0.cargo }) ?? false {
                    FirstRunScreen(model: model)
                } else {
                    ListScreen(model: model)
                }
            case .opening(let step, let choice, let line):
                OpeningScreen(model: model, step: step, choice: choice, line: line)
            case .open(let opened):
                TableScreen(model: model, opened: opened)
            case .failed(let failure):
                FailedScreen(model: model, failure: failure)
            }
        }
    }

    /// The title of a screen, in the told voice.
    struct Heading: View {
        let text: String

        var body: some View {
            Text(text).font(Typeface.literata(20, relativeTo: .title3).weight(.semibold)).accessibilityAddTraits(.isHeader)
        }
    }

    /// A told line: Literata, the narration's colour.
    struct Told: View {
        let text: String

        var body: some View {
            Text(text).font(Typeface.literata(14, relativeTo: .body)).foregroundStyle(Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The fine print at a screen's foot.
    struct SmallPrint: View {
        let text: String

        var body: some View {
            Text(text).font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The one next step, in the accent.
    struct NextStep: View {
        let title: String
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 34).background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    /// A quiet line that does something.
    struct ActionLine: View {
        let title: String
        var systemImage: String?
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: 8) {
                    if let systemImage { Image(systemName: systemImage).frame(width: 18) }
                    Text(title)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .frame(minHeight: 26)
            }
            .buttonStyle(.plain)
        }
    }

    /// Lines in the fixed-width face on a paper card: cargo's or the server's.
    struct LogCard: View {
        let lines: [String]

        var body: some View {
            Text(lines.joined(separator: "\n")).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.ink2)
                .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    /// A question asked in the window itself (design §3.5, §3.7, rule 4).
    struct QuestionScreen: View {
        let model: MenuModel
        let question: Question

        var body: some View {
            let words = words
            Heading(text: words.title)
            Told(text: words.told)
            HStack(spacing: 10) {
                Button(words.no) { model.answer(false) }.keyboardShortcut(.cancelAction)
                NextStep(title: words.yes) { model.answer(true) }
            }
        }

        private struct Words {
            let title, told, yes, no: String
        }

        private var words: Words {
            switch question {
            case .replace(let title, let choice):
                Words(
                    title: "Stop \(title) and open \(model.title(choice))?", told: "Its game ends; the new table opens in its place.",
                    yes: "Stop and open", no: "Keep it")
            case .stopGame(let title):
                Words(title: "Stop the game?", told: "\(title) is in play. Stopping it ends the game.", yes: "Stop", no: "Keep playing")
            case .outsideServer:
                Words(title: "Start the new build?", told: outsideWords, yes: "Stop and start", no: "Keep it")
            case .quit(let words):
                Words(title: "Quit?", told: words, yes: "Stop them and quit", no: "Quit, keep them")
            case .move(_, let words):
                Words(title: "Move the checkout?", told: words, yes: "Stop and move", no: "Keep it")
            }
        }

        private var outsideWords: String {
            if case .failed(let failure) = model.state { return failure.words }
            return "A server started outside the menu is running on an older build."
        }
    }

    extension MenuModel {
        /// A choice's name as a line says it.
        func title(_ choice: Choice) -> String {
            switch choice {
            case .arrivals: "the arrivals book"
            case .adventure(let id, _, _): choices.adventures.first { $0.id == id }?.title ?? id
            }
        }

        /// Puts `text` on the pasteboard.
        func copy(_ text: String) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
    }
#endif
