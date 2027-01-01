import Foundation

/// The words of the cloud: the New story page, a story kept there, and the player's account (nat20-table
/// `docs/design/your-stories-design.md` §7), read by Vera.
struct CloudWords {
    /// On Sign in, after the line on whose plan the game runs.
    let recorded: String
    let whoYouPlay: String
    let whichStory: String
    let begin: String
    let newHero: String
    let makeOne: String
    /// Under the hero a story has of its own.
    let ofTheStory: String
    /// Under a hero who can't be picked.
    let inAStory: String
    let hasTravelled: String
    /// On the button, when the player is to make a hero first.
    let makeHero: String
    let scan: String
    let looking: String
    let beginning: String
    let openingBook: String
    /// No internet, or the lobby is down.
    let unreachable: String
    /// As many games run as may.
    let busy: String
    /// The ChatGPT sign-in has to be done once more, for the account.
    let signInAgain: String
    /// The story or the book did not open.
    let notOpened: String
    /// The story on the page is no more in the cloud.
    let gone: String
    /// At the table, no connection to it.
    let offline: String
    let oldApp: String
    /// Asked before a story is deleted; its name goes between the two.
    let askDelete: (String, String)
    let noWayBack: String
    let delete: String
    let account: AccountWords

    static let russian = CloudWords(
        recorded: "Мы сохраняем твоё имя и почту из ChatGPT и записи твоих игр вместе с тем, что ты в них пишешь: "
            + "так мы делаем игру лучше. Всё это можно удалить в настройках.",
        whoYouPlay: "За кого ты играешь", whichStory: "Какая история", begin: "Начать",
        newHero: "Новый герой", makeOne: "создать", ofTheStory: "герой истории", inAStory: "в истории",
        hasTravelled: "уже в пути", makeHero: "Создать героя",
        scan: "Отсканировать код", looking: "Смотрим, какие истории есть…", beginning: "Начинаем твою историю…",
        openingBook: "Открываем книгу прибывших…",
        unreachable: "Нет связи с игрой. Проверь интернет и попробуй ещё раз.",
        busy: "Сейчас играют слишком много людей. Попробуй ещё раз через несколько минут.",
        signInAgain: "Войди через ChatGPT ещё раз, чтобы начать историю здесь.",
        notOpened: "Не получилось открыть. Попробуй ещё раз через несколько минут.",
        gone: "Этой истории больше нет, и продолжить её нельзя.",
        offline: "Нет связи. Телефону нужен интернет. История сохранена и продолжится сама.",
        oldApp: "Игра новее этого приложения. Обнови «Мелкий шрифт».",
        askDelete: ("Удалить историю «", "»?"), noWayBack: "Вернуться к ней будет нельзя.", delete: "Удалить", account: .russian)

    static let english = CloudWords(
        recorded: "We keep your name and email from ChatGPT and a record of your games, with what you type in them, "
            + "to make the game better. You can delete it all in Settings.",
        whoYouPlay: "Who you play", whichStory: "Which story", begin: "Begin",
        newHero: "New hero", makeOne: "make one", ofTheStory: "the story's own", inAStory: "in a story",
        hasTravelled: "already on the road", makeHero: "Make a hero",
        scan: "Scan a code", looking: "Looking for stories…", beginning: "Beginning your story…",
        openingBook: "Opening the arrivals book…",
        unreachable: "No connection to the game. Check the internet and try again.",
        busy: "Too many people are playing right now. Try again in a few minutes.",
        signInAgain: "Sign in with ChatGPT once more to begin a story here.",
        notOpened: "It did not open. Try again in a few minutes.",
        gone: "This story is no longer there, so it can't be continued.",
        offline: "No connection. The phone needs internet. Your story is kept, and it goes on by itself.",
        oldApp: "The game is newer than this app. Update Fine Print.",
        askDelete: ("Delete ", "?"), noWayBack: "You will not be able to go back to it.", delete: "Delete", account: .english)
}

/// The player's account, in Settings.
struct AccountWords {
    let title: String
    /// The language the next story is told in.
    let language: String
    let asPhone: String
    let languageNote: String
    let delete: String
    let ask: String
    let whatGoes: String
    let keep: String
    let failed: String

    static let russian = AccountWords(
        title: "Твои истории", language: "Язык новых историй", asPhone: "Как на телефоне",
        languageNote: "Начатая история остаётся на своём языке.",
        delete: "Удалить мой аккаунт", ask: "Удалить твой аккаунт?",
        whatGoes: "Вместе с ним навсегда удалятся твои истории, твои герои и записи твоих игр. Истории на твоём Mac останутся.",
        keep: "Оставить", failed: "Удалить не получилось. Проверь интернет и попробуй ещё раз.")

    static let english = AccountWords(
        title: "Your stories", language: "Language of new stories", asPhone: "As on the phone",
        languageNote: "A story you have begun stays in its language.",
        delete: "Delete my account", ask: "Delete your account?",
        whatGoes: "Your stories, the heroes you made and the records of your games are deleted with it, for good. "
            + "Stories on your Mac stay.",
        keep: "Keep it", failed: "It was not deleted. Check the internet and try again.")
}

/// The trades a made hero may have, which the lobby names in English.
enum Trades {
    static func name(_ trade: String, russian: Bool) -> String { russian ? names[trade] ?? trade : trade }

    private static let names = [
        "barbarian": "варвар", "bard": "бард", "cleric": "жрец", "druid": "друид", "fighter": "воин", "monk": "монах",
        "paladin": "паладин", "ranger": "следопыт", "rogue": "плут", "sorcerer": "чародей", "warlock": "колдун", "wizard": "волшебник",
    ]
}
