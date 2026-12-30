import Foundation

/// The words of Your stories (nat20-table `docs/design/your-stories-design.md` §7), read by Vera.
struct StoriesWords {
    /// For a story the table gave no name.
    let unnamed: String
    let others: String
    let goOn: String
    let opening: String
    let newStory: String
    let onMac: String
    let unanswered: String
    /// The same for a table that is open on the home network only.
    let unansweredAtHome: String
    /// The Mac is there, and could not open the story now.
    let unopened: String
    let tryAgain: String
    let gone: String
    let takeOff: String
    /// Asked before a story leaves the list; its name goes between the two.
    let askTakeOff: (String, String)
    let staysOnMac: String
    let keep: String
    let take: String
    let back: String

    static let russian = StoriesWords(
        unnamed: "История без названия", others: "Другие твои истории", goOn: "Продолжить", opening: "Открываем твою историю…",
        newStory: "Новая история",
        onMac: "На твоём Mac",
        unanswered: "Эта история на твоём Mac, но он не отвечает. Разбуди его, и она пойдёт дальше.",
        unansweredAtHome: "Эта история на твоём Mac, но он не отвечает. Разбуди его и проверь, что телефон в той же сети Wi-Fi.",
        unopened: "Твоя история цела, но не открылась. Подожди несколько минут.",
        tryAgain: "Попробовать ещё раз",
        gone: "Этой истории на твоём Mac больше нет, и продолжить её нельзя.",
        takeOff: "Убрать из списка",
        askTakeOff: ("Убрать историю «", "» с этого телефона?"),
        staysOnMac: "На Mac она останется. Чтобы вернуться, отсканируй там её код ещё раз.",
        keep: "Оставить", take: "Убрать", back: "Назад")

    static let english = StoriesWords(
        unnamed: "Unnamed story", others: "Your other stories", goOn: "Continue", opening: "Opening your story…", newStory: "New story",
        onMac: "On your Mac",
        unanswered: "This story is on your Mac, which does not answer. Wake it, and the story goes on.",
        unansweredAtHome: "This story is on your Mac, which does not answer. Wake it, and check that the phone is on the same Wi-Fi.",
        unopened: "Your story is safe, but it did not open. Give it a few minutes.",
        tryAgain: "Try again",
        gone: "This story is no longer on your Mac, so it can't be continued.",
        takeOff: "Take it off the list",
        askTakeOff: ("Take ", " off this phone?"), staysOnMac: "It stays on your Mac. To come back, scan its code there again.",
        keep: "Keep it", take: "Take it off", back: "Back")
}
