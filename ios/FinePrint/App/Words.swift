import Foundation

/// Every line the app shows before and around the table, in Russian or English by the phone's
/// language. Each one goes to Vera before Stas (brief §6); the table's own lines come from the table.
struct Words {
    let appName: String
    /// Under the name on Sign in: who plays the others, and on whose plan (spec S4).
    let signInLine: String
    let scanLine: String
    let scan: String
    let pointCamera: String
    let cameraNeeded: String
    let allowCamera: String
    let sitDown: String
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
    let settings: SettingsWords

    /// The phone's first preferred language, not `Locale.current`: the app ships no localization
    /// bundles, so `Locale.current` would always be English.
    static let current: Words = isRussian ? .russian : .english
    static let isRussian = Locale.preferredLanguages.first?.hasPrefix("ru") == true

    static let russian = Words(
        appName: "Мелкий шрифт",
        signInLine: "Рассказчика и ваших спутников играет ChatGPT, на вашем собственном плане ChatGPT Plus или Pro. "
            + "Сама игра больше ничего не стоит.",
        scanLine: "Запустите игру на Mac и отсканируйте квадратный код, который она покажет.",
        scan: "Отсканировать код",
        pointCamera: "Наведите камеру на экран вашего Mac.",
        cameraNeeded: "«Мелкому шрифту» нужна камера, чтобы прочитать код на вашем Mac.",
        allowCamera: "Разрешить камеру",
        sitDown: "Сесть за стол",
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
        oldApp: "Стол на Mac новее этого приложения. Обновите «Мелкий шрифт».",
        settings: .russian
    )

    static let english = Words(
        appName: "Fine Print",
        signInLine: "The storyteller and your companions are played by ChatGPT, on your own ChatGPT Plus or Pro plan. "
            + "The game itself costs nothing more.",
        scanLine: "Start the game on your Mac and scan the square code it shows.",
        scan: "Scan the code",
        pointCamera: "Point the camera at your Mac's screen.",
        cameraNeeded: "Fine Print needs the camera to read the code on your Mac.",
        allowCamera: "Allow the camera",
        sitDown: "Sit at the table",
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
        oldApp: "The table on the Mac is newer than this app. Update Fine Print.",
        settings: .english
    )
}

/// Settings and Credits (spec §5.4), three groups and no more.
struct SettingsWords {
    let title: String
    let done: String
    let plan: String
    let planLeft: String
    let reading: String
    let appearance: String
    let asPhone: String
    let light: String
    let dark: String
    let vibrate: String
    let about: String
    let version: String
    let credits: String

    static let russian = SettingsWords(
        title: "Настройки", done: "Готово", plan: "Игра идёт на вашем плане ChatGPT.", planLeft: "Сколько осталось на вашем плане",
        reading: "Чтение", appearance: "Оформление", asPhone: "Как на телефоне", light: "Светлое", dark: "Тёмное",
        vibrate: "Вибрация, когда ваш ход", about: "О приложении", version: "Версия", credits: "Авторы и лицензии")

    static let english = SettingsWords(
        title: "Settings", done: "Done", plan: "Playing on your ChatGPT plan.", planLeft: "How much of your plan is left",
        reading: "Reading", appearance: "Appearance", asPhone: "As on the phone", light: "Light", dark: "Dark",
        vibrate: "Vibrate when it is your turn", about: "About", version: "Version", credits: "Credits and licences")
}
