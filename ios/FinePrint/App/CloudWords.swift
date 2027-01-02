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
    /// The visit to make a hero was lost before its end.
    let unfinished: String
    /// The story on the page is no more in the cloud.
    let gone: String
    /// At the table, no connection to it.
    let offline: String
    /// The same while a hero is made.
    let offlineAtBook: String
    let oldApp: String
    /// Asked before a story is deleted; its name goes between the two.
    let askDelete: (String, String)
    let noWayBack: String
    let delete: String
    let account: AccountWords

    static let russian = CloudWords(
        recorded: "Мы сохраняем твоё имя и почту из ChatGPT, а ещё запись твоих игр: что в них происходит и что ты пишешь. "
            + "Это помогает сделать игру лучше. Всё можно удалить в настройках.",
        whoYouPlay: "За кого ты играешь", whichStory: "Какая история", begin: "Начать",
        newHero: "Новый герой", makeOne: "создать", ofTheStory: "герой этой истории", inAStory: "сейчас в другой истории",
        hasTravelled: "здесь нужен новый герой", makeHero: "Создать героя",
        scan: "Отсканировать код с Mac", looking: "Смотрим, какие истории есть…", beginning: "Начинаем твою историю…",
        openingBook: "Готовим всё, чтобы создать героя…",
        unreachable: "Нет связи с игрой. Проверь интернет и попробуй ещё раз.",
        busy: "Сейчас играют слишком много людей. Попробуй ещё раз через несколько минут.",
        signInAgain: "Чтобы начать историю, войди через ChatGPT ещё раз.",
        notOpened: "Не получилось. Попробуй ещё раз через несколько минут.",
        unfinished: "Связь прервалась, и твои ответы о герое не сохранились. Можно начать заново.",
        gone: "Этой истории больше нет, и продолжить её нельзя.",
        offline: "Нет связи. Телефону нужен интернет. История сохранена и откроется, как только связь вернётся.",
        offlineAtBook: "Нет связи. Телефону нужен интернет.",
        oldApp: "Это приложение устарело. Обнови «Мелкий шрифт», чтобы играть дальше.",
        askDelete: ("Удалить историю «", "»?"), noWayBack: "Вернуться к ней будет нельзя.", delete: "Удалить", account: .russian)

    static let english = CloudWords(
        recorded: "We keep your name and email from ChatGPT, and a record of your games: what happens in them and what you type. "
            + "It helps us make the game better. You can delete it all in Settings.",
        whoYouPlay: "Who you play", whichStory: "Which story", begin: "Begin",
        newHero: "New hero", makeOne: "make one", ofTheStory: "the hero of this story", inAStory: "in another story now",
        hasTravelled: "this story takes a new hero", makeHero: "Make a hero",
        scan: "Scan a code from a Mac", looking: "Looking for stories…", beginning: "Beginning your story…",
        openingBook: "Getting ready to make your hero…",
        unreachable: "No connection to the game. Check the internet and try again.",
        busy: "Too many people are playing right now. Try again in a few minutes.",
        signInAgain: "To begin a story, sign in with ChatGPT once more.",
        notOpened: "That did not work. Try again in a few minutes.",
        unfinished: "The connection was lost, and your answers about the hero were not kept. You can begin again.",
        gone: "This story is no longer there, so it can't be continued.",
        offline: "No connection. The phone needs internet. Your story is kept, and opens again when the connection is back.",
        offlineAtBook: "No connection. The phone needs internet.",
        oldApp: "This app is out of date. Update the Fine Print app to play on.",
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
        whatGoes: "Вместе с ним навсегда удалятся твои истории, твои герои и записи твоих игр. "
            + "Истории, в которые ты играешь через Mac, останутся.",
        keep: "Оставить", failed: "Удалить не получилось. Проверь интернет и попробуй ещё раз.")

    static let english = AccountWords(
        title: "Your stories", language: "Language of new stories", asPhone: "As on the phone",
        languageNote: "A story you have begun stays in its language.",
        delete: "Delete my account", ask: "Delete your account?",
        whatGoes: "Your stories, the heroes you made and the records of your games are deleted with it, for good. "
            + "Stories you play through a Mac stay.",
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
