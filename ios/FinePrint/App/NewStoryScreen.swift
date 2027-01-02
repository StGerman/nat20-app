import Cloud
import SwiftUI
import TableUI

/// New story (nat20-table `docs/design/your-stories-design.md` §5, canvas page "Lobby", board LobbyNew): who the
/// player is, which story, and Begin. The code of a story on a Mac is a small button at the top.
struct NewStoryScreen: View {
    let chooser: Chooser
    let account: Account
    let begin: () -> Void
    let scan: () -> Void
    let settings: () -> Void
    /// The way back to Your stories, when there are any.
    var back: (() -> Void)?
    @Environment(\.scenePhase) private var phase
    private let words = Words.current.cloud

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(Words.current.stories.newStory).font(Typeface.titleSmall).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                if let page = chooser.page {
                    heroes(page)
                    adventures(page)
                } else if chooser.trouble == nil {
                    Text(words.looking).font(Typeface.line).foregroundStyle(Theme.ink2)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 72)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(chooser.back.opening)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { foot }
        .background(Theme.ground.ignoresSafeArea())
        .overlay(alignment: .top) { bar }
        .task(id: phase == .active) { if phase == .active, !chooser.back.opening { await chooser.look() } }
        .onChange(of: phase) { _, now in chooser.back.phase(now) }
        .onChange(of: note) { _, now in
            if let now { AccessibilityNotification.Announcement(now).post() }
        }
        .onDisappear { chooser.back.forget() }
    }

    private var bar: some View {
        HStack {
            if let back {
                Button(action: back) {
                    Image(systemName: "chevron.backward").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                }
                .foregroundStyle(Theme.ink)
                .glassButton(in: Circle())
                .accessibilityLabel(Words.current.stories.back)
                .accessibilityIdentifier("new.back")
            }
            Spacer()
            Button(action: scan) { Text(words.scan).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 44) }
                .foregroundStyle(Theme.ink)
                .glassButton(in: Capsule())
                .accessibilityIdentifier("new.scan")
            SettingsButton(settings: settings)
        }
        .padding(.horizontal, 12)
    }

    private func heroes(_ page: NewStory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            head(words.whoYouPlay)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(page.offered, id: \.self) { who in
                        HeroChoice(who: who, picked: who == page.who, free: page.mayPlay(who), chooser: chooser) { chooser.pick(who) }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private func adventures(_ page: NewStory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            head(words.whichStory)
            VStack(spacing: 0) {
                ForEach(page.adventures, id: \.id) { offer in
                    StoryChoice(title: offer.title, line: offer.line, picked: offer.id == page.adventure?.id) { chooser.pick(offer) }
                        .accessibilityIdentifier("new.story")
                }
            }
        }
    }

    private func head(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink3).accessibilityAddTraits(.isHeader)
    }

    private var foot: some View {
        VStack(spacing: 12) {
            if let note {
                Text(note).font(.subheadline).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("new.note")
            }
            Button(action: act) {
                Text(label).font(.headline).frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Capsule())
            }
            .buttonStyle(PressStyle(in: Capsule(), on: .other))
            .disabled(busy)
            .opacity(busy ? 0.5 : 1)
            .accessibilityIdentifier("new.begin")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Theme.ground)
    }

    private var trouble: GoingBack.Trouble? { chooser.trouble ?? chooser.back.trouble }

    private var busy: Bool { chooser.back.opening || (chooser.page == nil && chooser.trouble == nil) }

    private var makesHero: Bool { chooser.page?.who == .new }

    /// What the button does now: what is wrong is put right first.
    private func act() {
        if trouble == .nobody {
            account.signIn()
        } else if chooser.trouble != nil {
            Task { await chooser.look() }
        } else {
            begin()
        }
    }

    private var label: String {
        if trouble == .nobody { return Words.current.signIn }
        if chooser.trouble != nil { return Words.current.stories.tryAgain }
        return makesHero ? words.makeHero : words.begin
    }

    private var note: String? {
        if chooser.back.opening { return makesHero ? words.openingBook : words.beginning }
        return switch trouble {
        case nil: nil
        case .nobody: words.signInAgain
        case .noLobby: words.unreachable
        case .busy: words.busy
        case .oldApp: words.oldApp
        case .unfinished: words.unfinished
        case .unanswered, .unopened, .gone: words.notOpened
        }
    }
}

/// One of those the player may be: the face, the name, and the trade or why not.
private struct HeroChoice: View {
    let who: NewStory.Who
    let picked: Bool
    let free: Bool
    let chooser: Chooser
    let pick: () -> Void
    @State private var image: UIImage?
    @Environment(\.colorScheme) private var scheme
    private let words = Words.current.cloud

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 4) {
                face
                    .frame(width: 72, height: 72)
                    .clipShape(Circle())
                    .overlay { if picked { Circle().stroke(Theme.accent, lineWidth: 2.5).padding(-4) } }
                    .opacity(free ? 1 : 0.4)
                    .padding(.bottom, 6)
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(under).font(.footnote).foregroundStyle(Theme.ink3)
            }
            .multilineTextAlignment(.center)
            .frame(width: 92)
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 12), on: .other))
        .disabled(!free)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("new.hero")
        .task(id: path) { if let path { image = await chooser.picture(path) } }
    }

    @ViewBuilder private var face: some View {
        if let image {
            Circle().fill(Theme.fill2).overlay { Image(uiImage: image).resizable().scaledToFill() }
        } else if who == .new {
            Circle().strokeBorder(Theme.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .overlay { Image(systemName: "pencil").font(.title2).foregroundStyle(Theme.ink2) }
        } else {
            Circle().fill(Theme.fill2)
                .overlay { Text(name.prefix(1).uppercased()).font(.title2.weight(.semibold)).foregroundStyle(Theme.ink) }
        }
    }

    private var name: String {
        switch who {
        case .theirs(let hero): hero.name
        case .own(let hero): hero.name
        case .new: words.newHero
        }
    }

    private var under: String {
        switch who {
        case .theirs: words.ofTheStory
        case .own(let hero) where hero.story != nil: words.inAStory
        case .own where !free: words.hasTravelled
        case .own(let hero): Trades.name(hero.trade, russian: Words.isRussian)
        case .new: words.makeOne
        }
    }

    private var path: String? {
        switch who {
        case .theirs(let hero): "portraits/\(hero.id).jpg"
        case .own(let hero): scheme == .dark ? hero.doodle?.dark : hero.doodle?.light
        case .new: nil
        }
    }
}

/// One story to begin: its name, a line about it, and a tick on the one that is picked.
private struct StoryChoice: View {
    let title: String
    let line: String
    let picked: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(Typeface.literata(20, relativeTo: .title3).weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(line).font(Typeface.literata(15, relativeTo: .subheadline).italic()).foregroundStyle(Theme.ink2)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.accent)
                    .opacity(picked ? 1 : 0).accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.pressRow)
        .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}
