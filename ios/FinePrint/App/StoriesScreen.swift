import ArtCache
import Stories
import SwiftUI
import TableLink
import TableUI

/// Your stories (nat20-table `docs/design/your-stories-design.md`, canvas page "Lobby", board A): the story
/// played last is the page, the others are lines under it, and nothing here sits the player down but
/// Continue or a tap on a line (spec A3, Y1).
struct StoriesScreen: View {
    let flow: AppFlow
    let settings: () -> Void
    /// The story the player is asked about before it leaves the list.
    @State private var leaving: Story?
    /// The story in the cloud that was to be deleted and was not.
    @State private var undeleted: Story?
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    private let words = Words.current.stories
    private let cloud = Words.current.cloud
    private let lines = StoryWords(russian: Words.isRussian)

    /// The lobby is asked whatever stands here: a new phone keeps no story, and the player may have some.
    var body: some View {
        Group { screen }.task(id: phase == .active) { if phase == .active { await flow.refresh() } }
    }

    @ViewBuilder private var screen: some View {
        if flow.scanning {
            // On Your stories the last table is a line of the list.
            LinkScreen(lastTable: flow.page == nil ? flow.shelf.lastTable : nil, sit: flow.sit(at:), settings: settings) {
                flow.scanning = false
            }
        } else if let chooser = flow.chooser, flow.choosing || flow.page == nil {
            NewStoryScreen(
                chooser: chooser, account: flow.account, begin: flow.begin, scan: { flow.scanning = true }, settings: settings,
                back: flow.page == nil ? nil : { flow.choosing = false })
        } else if let story = flow.page {
            page(story, others: flow.shelf.list.stories.filter { $0.id != story.id })
                .onChange(of: phase) { _, now in flow.back.phase(now) }
                .onChange(of: opening) { _, opens in
                    if opens { AccessibilityNotification.Announcement(words.opening).post() }
                }
                .onChange(of: flow.back.trouble) { _, trouble in
                    if trouble != nil { AccessibilityNotification.Announcement(note(story)).post() }
                }
                .onDisappear { flow.back.stop() }
        }
    }

    private func page(_ story: Story, others: [Story]) -> some View {
        ScrollView {
            VStack(spacing: 32) {
                KeptPicture(shelf: flow.shelf, story: story, face: false) { drawing in
                    StoryHead(
                        name: name(story), line: line(story), busy: opening, drawing: drawing)
                }
                .contentShape(Rectangle())
                .contextMenu { letGo(of: story) }
                .padding(.horizontal, 8)
                if !alone { going(story) }
                if !others.isEmpty || flow.shelf.lastTable != nil { list(others) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 118)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { foot(story) }
        .background(Theme.ground.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { SettingsButton(settings: settings).padding(.horizontal, 12) }
        .alert(
            leaving.map(asked) ?? "",
            isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }), presenting: leaving
        ) { story in
            Button(story.cloud ? cloud.delete : words.take, role: .destructive) {
                if story.cloud { delete(story) } else { flow.takeOff(story.id) }
            }
            Button(words.keep, role: .cancel) {}
        } message: {
            Text($0.cloud ? cloud.noWayBack : words.staysOnMac)
        }
        .alert(
            cloud.account.failed, isPresented: Binding(get: { undeleted != nil }, set: { if !$0 { undeleted = nil } }),
            presenting: undeleted
        ) { story in
            Button(words.tryAgain) { delete(story) }
            Button(words.keep, role: .cancel) {}
        }
    }

    private func delete(_ story: Story) {
        Task { if await !flow.delete(story.id) { undeleted = story } }
    }

    private func asked(_ story: Story) -> String {
        let ask = story.cloud ? cloud.askDelete : words.askTakeOff
        return ask.0 + name(story) + ask.1
    }

    private var opening: Bool { flow.back.opening }

    /// One story and nothing else to go back to: its button stands at the foot, by the thumb. The largest
    /// letters need the room, and there it scrolls with the page.
    private var alone: Bool { flow.shelf.list.stories.count == 1 && flow.shelf.lastTable == nil && !type.isAccessibilitySize }

    /// Who and where; a story that is gone from the Mac is not told as if it waited.
    private func line(_ story: Story) -> String {
        if opening { return words.opening }
        return flow.back.trouble == .gone ? lines.row(story) : lines.line(story)
    }

    private func name(_ story: Story) -> String { story.title.isEmpty ? words.unnamed : story.title }

    private func foot(_ story: Story) -> some View {
        VStack(spacing: 14) {
            if alone { going(story) }
            Button {
                flow.newStory()
            } label: {
                Text(words.newStory).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Theme.ink).background(Theme.fill2, in: Capsule())
            }
            .buttonStyle(PressStyle(in: Capsule()))
            .accessibilityIdentifier("stories.new")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Theme.ground)
    }

    /// Continue, and when it was played; or why it did not open, and what can be done (Y4, Y5).
    private func going(_ story: Story) -> some View {
        let quiet = flow.back.trouble != nil
        return VStack(spacing: 10) {
            if flow.back.trouble != .gone {
                Button {
                    flow.goBack(to: story.id)
                } label: {
                    // Quiet once the Mac did not answer: waking it comes first, and the accent would say press here.
                    Text(quiet ? words.tryAgain : words.goOn).font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(quiet ? Theme.ink : Theme.onAccent)
                        .background(quiet ? Theme.fill2 : Theme.accent, in: Capsule())
                }
                .buttonStyle(PressStyle(in: Capsule(), on: quiet ? .fill : .other))
                .disabled(opening)
                .opacity(opening ? 0.5 : 1)
                .accessibilityIdentifier("stories.continue")
            }
            Text(note(story)).font(quiet ? .subheadline : .footnote)
                .foregroundStyle(quiet ? Theme.ink2 : Theme.ink3).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("stories.note")
            // A story that is safe is not offered to be let go of in the same breath.
            if flow.back.trouble == .nobody {
                Button {
                    flow.account.signIn()
                } label: {
                    Text(Words.current.signIn).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
            }
            if let trouble = flow.back.trouble, trouble == .gone || trouble == .unanswered {
                Button {
                    // Gone from the Mac too: there is nothing left to ask about.
                    if trouble == .gone { flow.takeOff(story.id) } else { leaving = story }
                } label: {
                    Text(words.takeOff).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("stories.off")
            }
        }
    }

    private func note(_ story: Story) -> String {
        switch flow.back.trouble {
        case .unanswered: flow.shelf.link(of: story.id)?.away == nil ? words.unansweredAtHome : words.unanswered
        case .unopened, .unfinished: words.unopened
        case .gone: story.cloud ? cloud.gone : words.gone
        case .noLobby: cloud.unreachable
        case .busy: cloud.busy
        case .oldApp: cloud.oldApp
        case .nobody: cloud.signInAgain
        case nil: note(line: story)
        }
    }

    private func list(_ others: [Story]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(words.others).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink3)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(others) { row($0) }
                if let last = flow.shelf.lastTable { lastTable(last.name) { flow.sit(at: last) } }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(opening)
    }

    private func row(_ story: Story) -> some View {
        ShelfRow(name: name(story), row: lines.row(story), note: note(line: story)) {
            KeptPicture(shelf: flow.shelf, story: story, face: true) { StoryFace(name: story.heroName, picture: $0) }
        } action: {
            flow.goBack(to: story.id)
        }
        .contextMenu { letGo(of: story) }
        .accessibilityIdentifier("stories.line")
    }

    private func letGo(of story: Story) -> some View {
        Button(story.cloud ? cloud.delete : words.takeOff, systemImage: "trash", role: .destructive) { leaving = story }
            .disabled(opening)
    }

    /// When it was played; a story on a Mac says so, as a Mac may sleep.
    private func note(line story: Story) -> String {
        lines.played(story, now: .now) + (story.cloud ? "" : " · \(words.onMac)")
    }

    /// A table the player sat at that is no story yet, the arrivals book say: the way back to it is kept.
    private func lastTable(_ mac: String, _ sit: @escaping () -> Void) -> some View {
        ShelfRow(name: Words.current.lastTable, row: "\(words.onMac), \(mac)", note: nil) {
            StoryFace(name: mac, picture: nil)
        } action: {
            sit()
        }
        .accessibilityIdentifier("link.last")
    }
}

/// A picture the phone kept for a story: the hero's face, or the place's drawing for the colour scheme.
/// It is read off the disk, away from the main thread, and again when another was kept.
private struct KeptPicture<Content: View>: View {
    let shelf: Shelf
    let story: Story
    let face: Bool
    @ViewBuilder let content: (CGImage?) -> Content
    @State private var picture: CGImage?
    @Environment(\.colorScheme) private var scheme

    private struct Asked: Equatable {
        let id: Story.ID
        let picture: StoryFolder.Picture
        let kept: Int
    }

    var body: some View {
        let asked = Asked(id: story.id, picture: face ? .face : scheme == .dark ? .dark : .light, kept: shelf.pictures)
        content(picture).task(id: asked) {
            let read = await shelf.picture(asked.picture, of: asked.id, pixels: face ? 180 : 1200)
            if !Task.isCancelled { picture = read }
        }
    }
}

extension Shelf {
    /// A picture kept for a story, read and made small away from the main thread.
    fileprivate func picture(_ picture: StoryFolder.Picture, of id: Story.ID, pixels: Int) async -> CGImage? {
        let folder = folder
        return await Task.detached {
            folder.picture(picture, of: id).flatMap { try? ArtCache.downsample($0, pixels: pixels) }
        }.value
    }
}
