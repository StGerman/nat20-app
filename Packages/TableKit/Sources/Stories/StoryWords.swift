import Foundation

/// The words of one story on the screen, in the phone's language (design §7). A place's name comes from
/// the table as it stands, "The mill yard", so no line here bends it.
public struct StoryWords: Sendable {
    let russian: Bool
    let calendar: Calendar

    public init(russian: Bool, calendar: Calendar = .current) {
        self.russian = russian
        self.calendar = calendar
    }

    /// Under the story's name, on its page.
    public func line(_ story: Story) -> String {
        // Left before its first scene.
        if story.place.isEmpty { return russian ? "Ты \(story.heroName)." : "You are \(story.heroName)." }
        if russian { return "Ты \(story.heroName), и закладка лежит здесь:\n\(story.place)." }
        return "You are \(story.heroName),\nand you left off at \(Self.inside(story.place))."
    }

    /// Under the story's name, on its line in the list.
    public func row(_ story: Story) -> String { [story.heroName, story.place].filter { !$0.isEmpty }.joined(separator: " · ") }

    /// When it was played last: the part of the day for yesterday, the day of the week for a week, then the date.
    public func played(_ story: Story, now: Date) -> String {
        let when = story.played
        let (from, to) = (calendar.startOfDay(for: when), calendar.startOfDay(for: now))
        let days = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        switch days {
        case ..<1: return russian ? "Играли сегодня" : "Played today"
        case 1: return yesterday(hour: calendar.component(.hour, from: when))
        case 2...6:
            let day = calendar.component(.weekday, from: when) - 1
            return russian ? "Играли \(Self.russianDays[day])" : "Played on \(Self.englishDays[day])"
        default: return date(when)
        }
    }

    private func yesterday(hour: Int) -> String {
        let said = russian ? "Играли вчера" : "Played yesterday"
        switch hour {
        case ..<5: return said
        case ..<12: return said + (russian ? " утром" : " morning")
        case ..<18: return said + (russian ? " днём" : " afternoon")
        default: return said + (russian ? " вечером" : " evening")
        }
    }

    private func date(_ when: Date) -> String {
        var style = Date.FormatStyle(
            locale: Locale(identifier: russian ? "ru_RU" : "en_GB"), calendar: calendar, timeZone: calendar.timeZone)
        style = style.day().month(.wide)
        return (russian ? "Играли " : "Played on ") + when.formatted(style)
    }

    /// "The mill yard" inside a sentence: "the mill yard". Any other name stays as it is.
    private static func inside(_ place: String) -> String {
        place.hasPrefix("The ") ? "the " + place.dropFirst(4) : place
    }

    private static let englishDays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    private static let russianDays = ["в воскресенье", "в понедельник", "во вторник", "в среду", "в четверг", "в пятницу", "в субботу"]
}
