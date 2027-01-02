import Cloud
import SwiftUI
import UIKit

/// The New story page's state (nat20-table `docs/design/your-stories-design.md` §5): what the lobby offers, what is
/// picked, and the table on its way once the player begins.
@MainActor @Observable
final class Chooser {
    let cloud: CloudAccount
    private(set) var page: NewStory?
    /// Why there is nothing to choose from.
    private(set) var trouble: GoingBack.Trouble?
    /// The story or the book on its way, or why it did not open.
    let back = GoingBack()
    private var pictures: [String: UIImage] = [:]
    /// The name of this asking: sent again after a lost answer, it brings the same story and never a second one.
    private var request = UUID().uuidString

    init(cloud: CloudAccount) { self.cloud = cloud }

    var asking: Lobby.OpenStory? { page?.asking(in: Preferences.languageOfStories, request: request) }

    /// Asks the lobby what there is, each time the page comes up. An answer that comes after Begin changes nothing:
    /// the page waits for the story with what was picked on it.
    func look() async {
        do {
            async let adventures = cloud.adventures(in: Words.isRussian ? .ru : .en)
            let (heroes, offered) = (try await cloud.heroes(), try await adventures)
            guard !Task.isCancelled, !back.opening else { return }
            page = page?.renewed(adventures: offered, heroes: heroes) ?? NewStory(adventures: offered, heroes: heroes)
            trouble = nil
        } catch {
            guard !Task.isCancelled, !back.opening else { return }
            (page, trouble) = (nil, GoingBack.Trouble(error))
        }
    }

    func pick(_ adventure: Lobby.Offer) { choose { $0.pick(adventure) } }

    func pick(_ who: NewStory.Who) { choose { $0.pick(who) } }

    private func choose(_ change: (inout NewStory) -> Void) {
        guard var next = page else { return }
        change(&next)
        guard next != page else { return }
        page = next
        back.forget()
        request = UUID().uuidString
    }

    /// The story is on the screen: the next one is another.
    func begun() { request = UUID().uuidString }

    /// A hero's picture; nil when the lobby has none.
    func picture(_ path: String) async -> UIImage? {
        if let kept = pictures[path] { return kept }
        guard let image = (try? await cloud.picture(path)).flatMap(UIImage.init(data:)) else { return nil }
        pictures[path] = image
        return image
    }
}
