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
                Text(screen.chrome.tabs.people).font(Typeface.place).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                ForEach(groups, id: \.title) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(group.title.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3)
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 16) {
                            ForEach(Array(group.people.enumerated()), id: \.offset) { _, person in tile(person) }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(Theme.ground)
        .accessibilityIdentifier("people")
    }

    /// With you, you have met, no longer alive, only heard of, as the table's `/кто` groups them; empty ones left out.
    private var groups: [(title: String, people: [Person])] {
        let order: [(String, (Person) -> Bool)] = [
            (words.withYou, { $0.state == "companion" }),
            (words.met, { ["here", "elsewhere", "unconscious"].contains($0.state) }),
            (words.dead, { $0.state == "dead" }),
            (words.heard, { $0.state == "heard" }),
        ]
        let people = screen.view.people.map(Person.init)
        return order.map { title, test in (title, people.filter(test)) }.filter { !$0.1.isEmpty }
    }

    /// A face darkens a little past itself under a finger.
    private static let around = EdgeInsets(top: -6, leading: -6, bottom: -6, trailing: -6)

    private func tile(_ person: Person) -> some View {
        Button {
            open(person.id)
        } label: {
            VStack(spacing: 6) {
                PersonFace(person: person, size: 84, art: art).accessibilityHidden(true)
                Text(person.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center).lineLimit(2)
            }
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 16), on: .other, inset: Self.around, shrinks: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(person.name)
        .accessibilityValue(words.states[person.state] ?? "")
        .accessibilityAddTraits(.isButton)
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
    /// What is said of a person only heard of: the one line the table gives for them.
    let heard: String?
    let health: String?

    init(_ json: JSONValue) {
        id = json["id"]?.string ?? ""
        name = json["name"]?.string ?? ""
        state = json["state"]?.string ?? ""
        look = json["look"]?.string
        lastSeen = json["lastSeen"]?.string
        remembers = (json["remembers"]?.array ?? []).compactMap(\.string)
        heard = json["heard"]?.string
        health = json["health"]?.string
    }

    /// The states a face may be shown for: met, in some way. Any other, the heard or one this app does
    /// not know, gets the initial (Rule 3 holds for faces).
    var seen: Bool { ["companion", "here", "elsewhere", "unconscious", "dead"].contains(state) }
}

/// A face only once met: a person only heard of is an initial in a dashed ring, never a portrait (§7.5).
struct PersonFace: View {
    let person: Person
    let size: CGFloat
    let art: ArtCache?

    var body: some View {
        if !person.seen {
            Text(person.name.prefix(1).uppercased()).font(.system(size: size * 0.38, weight: .semibold)).foregroundStyle(Theme.ink2)
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(Theme.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
        } else {
            Portrait(handle: person.id, name: person.name, size: size, art: art)
                .saturation(person.state == "dead" ? 0 : 1)
        }
    }
}

/// A person's card, row for row the table's `personCard` (`ui/people.ts`): the heard get what is said
/// of them; the dead their look; anyone else where they are, where last seen, their look, their health,
/// and what they remember.
struct PersonCard: View {
    let person: Person
    let words: TableWords
    let art: ArtCache?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PersonFace(person: person, size: 120, art: art).frame(maxWidth: .infinity).accessibilityHidden(true)
            Text(person.name).font(Typeface.place).accessibilityAddTraits(.isHeader)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                Text(row).font(index == 0 ? .subheadline.weight(.semibold) : Typeface.line).foregroundStyle(Theme.ink2)
            }
        }
    }

    private var rows: [String] {
        let state = words.states[person.state] ?? words.states["elsewhere"] ?? ""
        switch person.state {
        case "heard": return [state] + [person.heard].compactMap(\.self)
        case "dead": return [state] + [person.look].compactMap(\.self)
        default:
            var rows = [state]
            if let seen = person.lastSeen { rows.append(words.lastSeen.replacingOccurrences(of: "{0}", with: seen)) }
            if let look = person.look { rows.append(look) }
            if let health = person.health.flatMap({ words.states["health.\($0)"] }) { rows.append(health) }
            rows += person.remembers.map { "\(words.remembers): \($0.prefix(1).lowercased())\($0.dropFirst())" }
            return rows
        }
    }
}
