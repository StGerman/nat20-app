#if os(macOS)
    import Launcher
    import SwiftUI
    import TableUI

    /// No table open (design §3.2): who you play, the adventures, the arrivals book, the checkout.
    struct ListScreen: View {
        @Bindable var model: MenuModel

        var body: some View {
            Heading(text: "Open a table")
            if !people.isEmpty { WhoYouPlay(model: model, people: people) }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(model.choices.adventures, id: \.id) { adventure in
                    adventureLine(adventure)
                }
                arrivalsLine
            }
            Divider()
            CheckoutPrint(model: model)
            HStack {
                ActionLine(title: "Settings", systemImage: "gearshape") { model.showsSettings = true }
                if !model.fresh { SmallPrint(text: "No table server runs: the lists are the ones kept.") }
            }
        }

        /// The pack's own hero first, then the book's heroes, newest first.
        private var people: [Person] {
            let pack = model.choices.adventures.first?.hero.map { Person(id: $0, name: $0.capitalized, word: "the pack's", pack: true) }
            let made = model.choices.heroes.map { Person(id: $0.id, name: $0.name, word: $0.trade, pack: false) }
            return (pack.map { [$0] } ?? []) + made
        }

        private func adventureLine(_ adventure: Admin.AdventureInfo) -> some View {
            Button {
                model.play(adventure)
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(adventure.title).font(Typeface.literata(16, relativeTo: .body)).italic()
                    if let hero = model.hero, hero != adventure.hero, let made = model.choices.heroes.first(where: { $0.id == hero }) {
                        SmallPrint(text: "\(made.name) sits where \((adventure.hero ?? "the hero").capitalized) would.")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }

        private var arrivalsLine: some View {
            HStack {
                Button {
                    model.press(.arrivals(model.language))
                } label: {
                    Text("Write down a new hero").frame(maxWidth: .infinity, minHeight: 30, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Picker("The book's language", selection: $model.language) {
                    Text("English").tag(Admin.Language.en)
                    Text("Russian").tag(Admin.Language.ru)
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    /// One face in the row.
    struct Person: Identifiable {
        let id: String
        let name: String
        let word: String
        let pack: Bool
    }

    /// Who you play (design §3.2): faces in a row that scrolls sideways, the chosen one ringed, one told
    /// line under it.
    struct WhoYouPlay: View {
        @Bindable var model: MenuModel
        let people: [Person]

        var body: some View {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(people) { person in
                        Button {
                            model.hero = person.pack ? nil : person.id
                        } label: {
                            FaceTile(person: person, face: model.faces[person.id], chosen: chosen(person))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            Told(text: told)
        }

        private func chosen(_ person: Person) -> Bool {
            person.pack ? model.hero == nil : model.hero == person.id
        }

        private var told: String {
            guard let hero = model.hero, let made = model.choices.heroes.first(where: { $0.id == hero }) else {
                return "Each adventure's own hero."
            }
            return "\(made.name), a \(made.species) \(made.trade) of level \(made.level). Written down on \(Self.day(made.written))."
        }

        /// `2026-12-18` as "18 December".
        static func day(_ written: String) -> String {
            let parts = written.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3, (1...12).contains(parts[1]) else { return written }
            return "\(parts[2]) \(DateFormatter().standaloneMonthSymbols[parts[1] - 1])"
        }
    }

    /// A 54 pt face with its name and one word, the initial while there is no drawn one (spec E2).
    struct FaceTile: View {
        let person: Person
        let face: CGImage?
        let chosen: Bool

        var body: some View {
            VStack(spacing: 3) {
                ZStack {
                    Circle().fill(Theme.fill2)
                    if let face {
                        Image(decorative: face, scale: 1).resizable().scaledToFill()
                    } else {
                        Text(person.name.prefix(1).uppercased()).font(.system(size: 22, weight: .semibold))
                    }
                }
                .frame(width: 54, height: 54)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(chosen ? Theme.accent : .clear, lineWidth: 2.5).padding(-4))
                Text(person.name).font(.caption.weight(.semibold)).lineLimit(1)
                Text(person.word).font(.caption2).foregroundStyle(Theme.ink3).lineLimit(1)
            }
            .frame(width: 68)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
        }
    }

    /// The checkout in two lines of small print (design §3.2, rule 2).
    struct CheckoutPrint: View {
        let model: MenuModel

        var body: some View {
            if let checkout = model.checkout {
                VStack(alignment: .leading, spacing: 2) {
                    SmallPrint(text: "\(checkout.branch) at \(checkout.commit)")
                    HStack(spacing: 6) {
                        SmallPrint(text: sentence(checkout))
                        if checkout.canSwitch {
                            Button("Switch to main", action: model.switchToMain).buttonStyle(.link).font(.caption)
                        }
                    }
                }
            }
        }

        private func sentence(_ checkout: CheckoutState) -> String {
            if checkout.branch != "main" { return "Not main: the table is built from this branch as it stands." }
            if !checkout.clean { return "Changes not committed: the table is built as it stands." }
            if checkout.behind > 0 {
                let commits = checkout.behind == 1 ? "1 newer commit" : "\(checkout.behind) newer commits"
                return "\(commits) on main. The next table is built from them."
            }
            return "Up to date."
        }
    }
#endif
