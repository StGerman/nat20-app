import Foundation
import Seat
import TableUI

/// Every line the app shows before and around the table, in Russian or English: by the phone's
/// language before a table, by the table's own at one. Each one goes to Vera before Stas (brief §6);
/// the table's own lines come from the table.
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
    /// No connection to a table that a phone reaches from any network.
    let noTable: String
    /// No connection to a table that is open on the home network only: its link names no other way.
    let noHomeTable: String
    let phoneSignedOut: String
    let otherPhone: String
    let oldApp: String
    let stories: StoriesWords
    let cloud: CloudWords
    let settings: SettingsWords

    /// The phone's first preferred language, not `Locale.current`: the app ships no localization
    /// bundles, so `Locale.current` would always be English.
    static let current: Words = isRussian ? .russian : .english
    static let isRussian = Locale.preferredLanguages.first?.hasPrefix("ru") == true

    /// At a table, the words of the language it plays in; the phone's until the table has said it.
    static func at(_ table: String?) -> Words {
        guard let table else { return current }
        return table == "ru" ? .russian : .english
    }

    static let russian = Words(
        appName: "Мелкий шрифт",
        signInLine: "Рассказчика и твоих спутников играет ChatGPT, на твоём собственном плане ChatGPT Plus или Pro. "
            + "Сама игра больше ничего не стоит.",
        scanLine: "Запусти игру на Mac и отсканируй круглый код, который она покажет.",
        scan: "Отсканировать код",
        pointCamera: "Наведи камеру на экран своего Mac.",
        cameraNeeded: "«Мелкому шрифту» нужна камера, чтобы прочитать код на твоём Mac.",
        allowCamera: "Разрешить камеру",
        sitDown: "Сесть за стол",
        lastTable: "Прошлый стол",
        linkFromOutside: "Ссылку на стол открыли из другого приложения. Игра за этим столом пойдёт через твою подписку ChatGPT. "
            + "Садись, только если ссылку скопировала игра на твоём Mac.",
        tableAt: "Сесть за этот стол?",
        cancel: "Отмена",
        chatGPT: "ChatGPT",
        signIn: "Войти через ChatGPT",
        signedIn: "Вход выполнен",
        signOut: "Выйти",
        signingIn: "Вход…",
        signInFailed: "Войти не получилось. Попробуй ещё раз.",
        leave: "Встать из-за стола",
        noTable: "Нет связи со столом. Телефону нужен интернет, а Mac должен быть включён и не спать. Тогда игра продолжится сама.",
        noHomeTable: "Нет связи. Этот стол открыт только дома. Телефону нужен тот же Wi-Fi, что у Mac, и Mac должен быть включён. "
            + "Тогда игра продолжится сама.",
        phoneSignedOut: "Войди в ChatGPT, чтобы стол мог продолжить.",
        otherPhone: "Этот стол теперь ведёт другой телефон.",
        oldApp: "Стол на Mac новее этого приложения. Обнови «Мелкий шрифт».",
        stories: .russian,
        cloud: .russian,
        settings: .russian
    )

    static let english = Words(
        appName: "Fine Print",
        signInLine: "The storyteller and your companions are played by ChatGPT, on your own ChatGPT Plus or Pro plan. "
            + "The game itself costs nothing more.",
        scanLine: "Start the game on your Mac and scan the round code it shows.",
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
        noTable: "No connection to the table. The phone needs internet, and the Mac must be on and awake. "
            + "Then the game goes on by itself.",
        noHomeTable: "No connection. This table is open at home only. The phone needs the same Wi-Fi as the Mac, and the Mac must be on. "
            + "Then the game goes on by itself.",
        phoneSignedOut: "Sign in with ChatGPT so the table can go on.",
        otherPhone: "Another phone carries this table now.",
        oldApp: "The table on the Mac is newer than this app. Update Fine Print.",
        stories: .english,
        cloud: .english,
        settings: .english
    )
}

/// Settings and Credits (spec §5.4): four groups.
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
    let speed: String
    /// After the number: "360 words a minute".
    let wordsAMinute: String
    let noLimit: String
    /// The line written at the chosen speed.
    let speedSample: String
    let inGame: String
    let animation: String
    /// The animation's stops, from slow to at once.
    let animations: [AnimationSpeed: String]
    let vibrate: String
    let lightEndTurn: String
    let sound: SoundWords
    let storyteller: String
    let voice: String
    let voiceChange: String
    /// Under the picker: what the chosen voice is like.
    let voices: VoiceWords
    let minds: MindWords
    let about: String
    let version: String
    let credits: String

    static let russian = SettingsWords(
        title: "Настройки", done: "Готово", plan: "Игра идёт на твоём плане ChatGPT.", planLeft: "Сколько осталось на твоём плане",
        reading: "Чтение", appearance: "Оформление", asPhone: "Как на телефоне", light: "Светлое", dark: "Тёмное",
        speed: "Скорость текста", wordsAMinute: "слов в минуту", noLimit: "сразу",
        speedSample: "С такой скоростью появляется рассказ. Не хочешь ждать? Коснись текста, и абзац появится целиком.",
        inGame: "В игре", animation: "Скорость анимаций",
        animations: [.slow: "медленно", .medium: "средне", .fast: "быстро", .atOnce: "сразу"],
        vibrate: "Вибрация в важные моменты",
        lightEndTurn: "Подсветка «Закончить ход» в бою", sound: .russian,
        storyteller: "Рассказчик", voice: "Манера",
        voiceChange: "Менять можно в любой момент: история останется той же.",
        voices: .russian, minds: .russian, about: "О приложении", version: "Версия", credits: "Авторы и лицензии")

    static let english = SettingsWords(
        title: "Settings", done: "Done", plan: "Playing on your ChatGPT plan.", planLeft: "How much of your plan is left",
        reading: "Reading", appearance: "Appearance", asPhone: "As on the phone", light: "Light", dark: "Dark",
        speed: "Text speed", wordsAMinute: "words a minute", noLimit: "at once",
        speedSample: "The story appears at this speed. Don't want to wait? Tap the text and you get the whole paragraph.",
        inGame: "In the game", animation: "Animation speed",
        animations: [.slow: "slow", .medium: "medium", .fast: "fast", .atOnce: "at once"],
        vibrate: "Vibrate at big moments",
        lightEndTurn: "Light up “End turn” in a fight", sound: .english,
        storyteller: "Storyteller", voice: "Manner",
        voiceChange: "Change it whenever you like: the story stays the same.",
        voices: .english, minds: .english, about: "About", version: "Version", credits: "Credits and licences")

    func speed(_ speed: TextSpeed) -> String { speed == .unlimited ? noLimit : "\(speed.rawValue) \(wordsAMinute)" }
}

/// The Narrator's five voices: a name, and one line on who is telling the story.
struct VoiceWords {
    struct Voice {
        let name: String
        let line: String
    }

    let plain: Voice
    let fireside: Voice
    let appetite: Voice
    let defence: Voice
    let dare: Voice

    static let russian = VoiceWords(
        plain: Voice(name: "Простой", line: "Свидетель с острым глазом: рассказывает, что видел, а выводы оставляет тебе."),
        fireside: Voice(name: "У костра", line: "Старик у огня: такие истории он любит больше всего."),
        appetite: Voice(name: "Аппетит", line: "Сообщник, который не пропустит ни запаха, ни урчания в животе."),
        defence: Voice(name: "Слово защиты", line: "Красноречивый адвокат: у него найдётся доброе слово для каждого."),
        dare: Voice(name: "На спор", line: "Азартный зритель: больше всего любит, когда слабый идёт против сильного."))

    static let english = VoiceWords(
        plain: Voice(name: "Plain", line: "A witness with a good eye, who says what happened and leaves the rest to you."),
        fireside: Voice(name: "Fireside", line: "An old man by the fire who loves a story like this one."),
        appetite: Voice(name: "Appetite", line: "An accomplice who never misses a smell or a rumbling stomach."),
        defence: Voice(name: "Defence", line: "A silver-tongued advocate with a good word for everybody."),
        dare: Voice(name: "Dare", line: "A delighted spectator who loves to see the small take on the great."))

    /// nil for a voice this build does not know.
    subscript(voice: Wire.NarratorVoice) -> Voice? {
        switch voice {
        case .plain: plain
        case .fireside: fireside
        case .appetite: appetite
        case .defence: defence
        case .dare: dare
        default: nil
        }
    }
}
