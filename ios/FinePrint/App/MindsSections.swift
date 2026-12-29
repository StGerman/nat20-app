import Seat
import SignIn
import SwiftUI

/// "Storyteller" (spec §5.4): the manner the story is told in, then the model of ChatGPT that tells it, each
/// with its own line under it.
struct StorytellerSections: View {
    let account: Account
    let words: SettingsWords
    @AppStorage(Preferences.voice) private var voice = Wire.NarratorVoice.plain

    var body: some View {
        Section {
            Picker(words.voice, selection: $voice) {
                ForEach([Wire.NarratorVoice.plain, .fireside, .appetite, .defence, .dare], id: \.self) {
                    Text(words.voices[$0]?.name ?? "").tag($0)
                }
            }
            .accessibilityIdentifier("settings.voice")
        } header: {
            Text(words.storyteller)
        } footer: {
            Text([words.voices[voice]?.line, words.voiceChange].compactMap(\.self).joined(separator: " "))
        }
        if account.status == .signedIn { ModelSection(account: account, words: words.minds) }
    }
}

/// The Narrator's model: the table's own, or one the player's sign-in offers.
private struct ModelSection: View {
    let account: Account
    let words: MindWords
    @AppStorage(Preferences.narratorModel) private var model: String?
    @State private var models: [ChatModel] = []
    /// The list did not come, and none was kept.
    @State private var late = false

    var body: some View {
        Section {
            Picker(words.model, selection: $model) {
                Text(words.gamesChoice).tag(String?.none)
                ForEach(offered) { Text($0.name).tag(Optional($0.id)) }
            }
            .accessibilityIdentifier("settings.model")
        } footer: {
            Text(late ? words.late : words.modelChange)
        }
        .task { await load() }
    }

    /// The kept choice stands in the list before the list comes.
    private var offered: [ChatModel] {
        guard let model, !models.contains(where: { $0.id == model }) else { return models }
        return models + [ChatModel(id: model, name: model)]
    }

    /// The list kept on the phone at once, then today's. A chosen model the plan has lost gives way to the
    /// table's own.
    private func load() async {
        models = await account.models.kept
        do {
            models = try await account.models.models()
            // The sheet is closed or the player signed out meanwhile: the choice is not this list's to change.
            if Task.isCancelled { return }
            late = false
            if let model, !models.contains(where: { $0.id == model }) { self.model = nil }
        } catch {
            late = models.isEmpty
            // A sign-in refused for good has signed itself out: the group above says so.
            await account.check()
        }
    }
}

/// "Companions": how hard every AI player thinks. The table's own is what it was made with.
struct CompanionsSection: View {
    let words: MindWords
    @AppStorage(Preferences.playersEffort) private var effort: Wire.PlayersEffort?

    var body: some View {
        Section {
            Picker(words.thinking, selection: $effort) {
                Text(words.gamesChoice).tag(Wire.PlayersEffort?.none)
                ForEach([Wire.PlayersEffort.low, .medium, .high], id: \.self) {
                    Text(words.efforts[$0] ?? "").tag(Optional($0))
                }
            }
            .accessibilityIdentifier("settings.thinking")
        } header: {
            Text(words.companions)
        } footer: {
            Text(words.thinkingChange)
        }
    }
}

/// The words of who thinks at the table, and how (Vera read them on 2026-12-29).
struct MindWords {
    /// The table's own model, or its own effort.
    let gamesChoice: String
    let model: String
    let modelChange: String
    /// The list of models did not come.
    let late: String
    let companions: String
    let thinking: String
    let efforts: [Wire.PlayersEffort: String]
    let thinkingChange: String

    static let russian = MindWords(
        gamesChoice: "Как решит игра", model: "Модель ChatGPT",
        modelChange: "Кто ведёт рассказ. Модели посильнее обычно думают дольше и быстрее расходуют лимит ChatGPT. "
            + "Новый выбор действует со следующей сцены.",
        late: "Список моделей не пришёл: проверь связь и открой настройки ещё раз.",
        companions: "Спутники", thinking: "Раздумья",
        efforts: [.low: "Короткие", .medium: "Средние", .high: "Долгие"],
        thinkingChange: "Если дать спутникам больше времени, они обычно играют вдумчивее, но и ждать их придётся. "
            + "Новый выбор действует со следующей сцены.")

    static let english = MindWords(
        gamesChoice: "The game's choice", model: "ChatGPT model",
        modelChange: "Who tells the story. Stronger models usually think longer and use up your ChatGPT plan sooner. "
            + "A new choice takes effect from the next scene.",
        late: "The list of models didn't come: check your connection and open Settings again.",
        companions: "Companions", thinking: "Thinking time",
        efforts: [.low: "Short", .medium: "Medium", .high: "Long"],
        thinkingChange: "With more time your companions usually play more carefully, and you wait longer for them. "
            + "A new choice takes effect from the next scene.")
}
