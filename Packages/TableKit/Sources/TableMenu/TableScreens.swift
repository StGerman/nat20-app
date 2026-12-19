#if os(macOS)
    import AppKit
    import Launcher
    import SwiftUI
    import TableUI

    /// Opening (design §3.3): four steps with a mark each, cargo's last line under the step in hand.
    struct OpeningScreen: View {
        let model: MenuModel
        let step: Step
        let choice: Choice
        let line: String?

        var body: some View {
            Heading(text: "Opening \(model.title(choice))")
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Step.allCases, id: \.self) { each in
                    HStack(spacing: 8) {
                        mark(each).frame(width: 18)
                        Text(Self.words(each)).foregroundStyle(each == step ? Theme.ink : Theme.ink2)
                    }
                    if each == step, let line {
                        Text(line).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.ink3).lineLimit(1)
                            .truncationMode(.middle).padding(.leading, 26)
                    }
                }
            }
            Told(text: "A first build takes several minutes. After that, a few seconds.")
            if model.askedByClaude { SmallPrint(text: "Asked by Claude") }
            ActionLine(title: "Cancel", systemImage: "xmark", action: model.cancel)
        }

        @ViewBuilder private func mark(_ each: Step) -> some View {
            let done = (Step.allCases.firstIndex(of: each) ?? 0) < (Step.allCases.firstIndex(of: step) ?? 0)
            if done {
                Image(systemName: "checkmark").foregroundStyle(Theme.ink2)
            } else if each == step {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "circle").foregroundStyle(Theme.ink3)
            }
        }

        static func words(_ step: Step) -> String {
            switch step {
            case .pulling: "Pulled"
            case .building: "Building"
            case .starting: "Starting the server"
            case .opening: "Opening the table"
            }
        }
    }

    /// A table is open (design §3.4 to §3.6): the code, a phone at it, or its game over.
    struct TableScreen: View {
        let model: MenuModel
        let opened: Admin.TableOpened

        var body: some View {
            let table = opened.table
            if table.state == .ended {
                EndedScreen(model: model, table: table)
            } else if table.seated && !model.showsCode {
                Heading(text: "A phone is at the table")
                Told(text: "\(table.title). The Mac stays awake while the table is open.")
                ActionLine(title: "Show the code", systemImage: "qrcode") { model.showsCode = true }
                ActionLine(title: "Stop the table", systemImage: "stop.circle", action: model.stop)
                if let refusal = model.stopRefusal { SmallPrint(text: refusal) }
            } else {
                CodeScreen(model: model, opened: opened)
            }
        }
    }

    /// The code (design §3.4): dark squares on light paper in both themes.
    struct CodeScreen: View {
        let model: MenuModel
        let opened: Admin.TableOpened

        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                Heading(text: opened.table.title)
                SmallPrint(text: "\(opened.table.id), \(opened.table.seated ? "a phone is at it" : "waiting for a phone")")
            }
            VStack(spacing: 8) {
                if let code = QRCode.image(opened.link) {
                    Image(decorative: code, scale: 1).interpolation(.none).resizable().frame(width: 232, height: 232)
                        .accessibilityLabel("The table's code")
                }
                Text("Point the iPhone's camera at this code.").font(Typeface.literata(14, relativeTo: .body))
                    .foregroundStyle(Color(white: 0.2))
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color(white: 0.98), in: RoundedRectangle(cornerRadius: 10))
            ActionLine(title: "Copy the link", systemImage: "link") { model.copy(opened.link) }
            ActionLine(title: "Stop the table", systemImage: "stop.circle", action: model.stop)
            if let refusal = model.stopRefusal { SmallPrint(text: refusal) }
            if let host = Self.host(opened.link) { SmallPrint(text: "The link names \(host). The phone must be on this Wi-Fi.") }
            if model.askedByClaude { SmallPrint(text: "Asked by Claude") }
        }

        /// The address the link carries, as the server wrote it.
        static func host(_ link: String) -> String? {
            URLComponents(string: link)?.queryItems?.first { $0.name == "host" }?.value
        }
    }

    /// The game is over (design §3.6): after the book, the hero and "Play … as"; after an adventure, the list.
    struct EndedScreen: View {
        let model: MenuModel
        let table: Admin.TableInfo

        var body: some View {
            if table.kind == .arrivals {
                Heading(text: "The book is closed")
                if let id = table.hero {
                    let made = model.choices.heroes.first { $0.id == id }
                    let name = made?.name ?? id.capitalized
                    HStack(spacing: 12) {
                        let person = Person(id: id, name: name, word: made?.trade ?? "", pack: false)
                        FaceTile(person: person, face: model.faces[id], chosen: false)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name).font(Typeface.literata(17, relativeTo: .body).weight(.semibold))
                            if let made { SmallPrint(text: "\(made.species.capitalized) \(made.trade), level \(made.level)") }
                        }
                    }
                    Told(text: "\(name) is written down.")
                    NextStep(title: "Play \(adventureTitle) as \(name)") { model.play(as: id) }
                } else {
                    Told(text: "The book is closed, but no hero was saved.")
                    ActionLine(title: "Show the log", systemImage: "doc.text") { model.showLog() }
                }
            } else {
                Heading(text: "The game is over")
            }
            ActionLine(title: "Another table", systemImage: "list.bullet", action: model.backToList)
            if let refusal = model.stopRefusal { SmallPrint(text: refusal) }
        }

        private var adventureTitle: String {
            let id = model.lastAdventure ?? model.choices.adventures.first?.id
            return model.choices.adventures.first { $0.id == id }?.title ?? "The Silent Mill"
        }
    }

    extension MenuModel {
        /// The server's whole log, in Console.
        func showLog() {
            Task {
                let log = await launcher.logFile
                NSWorkspace.shared.open(log)
            }
        }
    }
#endif
