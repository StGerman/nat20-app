import Foundation

/// Every line the app shows, in Russian or English by the phone's language. Each one goes to Vera
/// before Stas (brief §6); the page's own lines come from the table.
struct Words {
    let appName: String
    let linkPrompt: String
    let linkPlaceholder: String
    let paste: String
    let sitDown: String
    let notALink: String
    let lastTable: String
    /// Asked before a link opened from another app sits the player at its table.
    let linkFromOutside: String
    let tableAt: String
    let cancel: String
    let chatGPT: String
    let signIn: String
    let signedIn: String
    let signOut: String
    let signingIn: String
    let signInFailed: String
    let leave: String
    let noTable: String
    let phoneSignedOut: String
    let otherPhone: String
    let oldApp: String

    /// The phone's first preferred language, not `Locale.current`: the app ships no localization
    /// bundles, so `Locale.current` would always be English.
    static let current: Words = Locale.preferredLanguages.first?.hasPrefix("ru") == true ? .russian : .english

    static let russian = Words(
        appName: "Мелкий шрифт",
        linkPrompt: "Запустите игру на Mac. Она скопирует ссылку, и её можно вставить здесь.",
        linkPlaceholder: "Ссылка на стол",
        paste: "Вставить",
        sitDown: "Сесть за стол",
        notALink: "Это не ссылка на стол. Скопируйте её ещё раз на Mac.",
        lastTable: "Прошлый стол",
        linkFromOutside: "Ссылку на стол открыли из другого приложения. Игра за этим столом пойдёт через вашу подписку ChatGPT. "
            + "Садитесь, только если ссылку скопировала игра на вашем Mac.",
        tableAt: "Сесть за этот стол?",
        cancel: "Отмена",
        chatGPT: "ChatGPT",
        signIn: "Войти через ChatGPT",
        signedIn: "Вход выполнен",
        signOut: "Выйти",
        signingIn: "Вход…",
        signInFailed: "Войти не получилось. Попробуйте ещё раз.",
        leave: "Встать из-за стола",
        noTable: "Нет связи со столом. Mac включён и в той же сети?",
        phoneSignedOut: "Войдите в ChatGPT, чтобы стол мог продолжить.",
        otherPhone: "Этот стол теперь ведёт другой телефон.",
        oldApp: "Стол на Mac новее этого приложения. Обновите «Мелкий шрифт»."
    )

    static let english = Words(
        appName: "Fine Print",
        linkPrompt: "Start the game on your Mac. It copies a link you can paste here.",
        linkPlaceholder: "Link to the table",
        paste: "Paste",
        sitDown: "Sit at the table",
        notALink: "That is not a link to a table. Copy it again on the Mac.",
        lastTable: "Last table",
        linkFromOutside: "This table link was opened from another app. The game at this table runs on your ChatGPT subscription. "
            + "Sit down only if the game on your Mac copied this link.",
        tableAt: "Sit at this table?",
        cancel: "Cancel",
        chatGPT: "ChatGPT",
        signIn: "Sign in with ChatGPT",
        signedIn: "Signed in",
        signOut: "Sign out",
        signingIn: "Signing in…",
        signInFailed: "The sign-in did not work. Try again.",
        leave: "Leave the table",
        noTable: "No connection to the table. Is the Mac on, and on the same network?",
        phoneSignedOut: "Sign in with ChatGPT so the table can go on.",
        otherPhone: "Another phone carries this table now.",
        oldApp: "The table on the Mac is newer than this app. Update Fine Print."
    )
}
