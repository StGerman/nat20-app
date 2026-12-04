import ArtCache
import Screen
import Seat
import SwiftUI

/// «Люди» (design §7.5, spec P4): everyone the character knows, grouped as the table groups them, a
/// face only once met; a tap opens their card with what the table recorded and nothing more.
struct PeoplePage: View {
    let screen: Screen
    let art: ArtCache?
    let open: (String) -> Void

    private var words: TableWords { TableWords(screen.chrome.language) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                Text(screen.chrome.tabs.people).font(Typeface.place).foregroundStyle(Theme.ink)
                ForEach(groups, id: \.title) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(group.title.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 16) {
                            ForEach(group.people, id: \.id) { person in tile(person) }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(Theme.ground)
        .accessibilityIdentifier("people")
    }

    private var people: [Person] { screen.view.people.map(Person.init) }

    /// With you, you have met, no longer alive, only heard of, as the table's `/кто` groups them; empty ones left out.
    private var groups: [(title: String, people: [Person])] {
        let order: [(String, (Person) -> Bool)] = [
            (words.withYou, { $0.state == "companion" }),
            (words.met, { ["here", "elsewhere", "unconscious"].contains($0.state) }),
            (words.dead, { $0.state == "dead" }),
            (words.heard, { $0.state == "heard" }),
        ]
        return order.map { title, test in (title, people.filter(test)) }.filter { !$0.1.isEmpty }
    }

    private func tile(_ person: Person) -> some View {
        Button {
            open(person.id)
        } label: {
            VStack(spacing: 6) {
                PersonFace(person: person, size: 84, art: art)
                Text(person.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center).lineLimit(2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("people.\(person.id)")
    }
}

/// One person as the table's people data holds them (`ui/people.ts`).
struct Person {
    let id: String
    let name: String
    let state: String
    let look: String?
    let lastSeen: String?
    let remembers: [String]

    init(_ json: JSONValue) {
        id = json["id"]?.string ?? ""
        name = json["name"]?.string ?? ""
        state = json["state"]?.string ?? ""
        look = json["look"]?.string
        lastSeen = json["lastSeen"]?.string
        remembers = (json["remembers"]?.array ?? []).compactMap(\.string)
    }
}

/// A face only once met: a person only heard of is an initial in a dashed ring, never a portrait (§7.5).
struct PersonFace: View {
    let person: Person
    let size: CGFloat
    let art: ArtCache?

    var body: some View {
        if person.state == "heard" {
            Text(person.name.prefix(1).uppercased()).font(.system(size: size * 0.38, weight: .semibold)).foregroundStyle(Theme.ink2)
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(Theme.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
        } else {
            Portrait(handle: person.id, name: person.name, size: size, art: art)
                .saturation(person.state == "dead" ? 0 : 1)
        }
    }
}

/// A person's card: the face large, the name in Literata, `look`, where they were last, and what the
/// table recorded that they remember.
struct PersonCard: View {
    let person: Person
    let words: TableWords
    let art: ArtCache?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PersonFace(person: person, size: 120, art: art).frame(maxWidth: .infinity)
            Text(person.name).font(Typeface.place)
            if let state = words.states[person.state] { Text(state).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink2) }
            if let look = person.look, person.state != "heard" { Text(look).font(Typeface.line).foregroundStyle(Theme.ink2) }
            if let seen = person.lastSeen {
                Text(words.lastSeen.replacingOccurrences(of: "{0}", with: seen)).font(.subheadline).foregroundStyle(Theme.ink2)
            }
            if !person.remembers.isEmpty {
                Text(words.remembers.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3)
                ForEach(person.remembers, id: \.self) { Text($0).font(Typeface.narration) }
            }
        }
    }
}
