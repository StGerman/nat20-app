import SwiftUI
import TableUI

extension Sounds {
    /// The iPhone's things, from the files the build copied in. A build without them is silent (design §8.2).
    static let phone: Sounds = {
        let shelf = SoundShelf(folder: Bundle.main.url(forResource: "Sounds", withExtension: nil))
        let speaker = Speaker(shelf)
        let out = SoundOut(play: speaker.play, hush: speaker.hush, fade: speaker.fade, othersPlay: { speaker.othersPlay })
        return Sounds(shelf: shelf, out: out, told: { if Hooks.testing { Played.shared.sounds.append($0) } })
    }()
}

/// "Sound" (design §8.2, decisions 65 and 66): how loud the things are, which of three the player hears at the
/// moments that come most, how loud the bass is, and whether the Narrator's pen is heard.
struct SoundSection: View {
    let words: SoundWords

    var body: some View {
        Section {
            SoundVolume(title: words.effects, key: Sounds.effects) { Sounds.phone.sample(.turn) }
                .accessibilityIdentifier("settings.effects")
            SoundChoice(title: words.turn, names: words.turns, sound: .turn)
            SoundChoice(title: words.worked, names: words.successes, sound: .worked)
            VStack(alignment: .leading, spacing: 12) {
                SoundChoice(title: words.healed, names: words.healings, sound: .healed)
                Text(words.tap).font(.footnote).foregroundStyle(.secondary)
            }
            SoundVolume(title: words.music, key: Sounds.music) { Sounds.phone.sampleTune() }
                .accessibilityIdentifier("settings.music")
            PenRow(words: words)
        } header: {
            Text(words.title)
        } footer: {
            Text(words.silent)
        }
    }
}

/// The Narrator's pen: off until the player turns it on, and silent with the bass's volume at zero. Turned on, it
/// writes four words.
private struct PenRow: View {
    let words: SoundWords
    @AppStorage(Sounds.pen) private var on = false
    @AppStorage(Sounds.music) private var music = Sounds.usualVolume
    @State private var sample: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(words.pen, isOn: $on).accessibilityIdentifier("settings.pen")
            Text(words.penVolume).font(.footnote).foregroundStyle(.secondary)
        }
        .disabled(music == 0)
        .onChange(of: on) { _, now in
            sample?.cancel()
            sample = now ? Task { await Sounds.phone.samplePen() } : nil
        }
        .onDisappear { sample?.cancel() }
    }
}

/// A volume under the phone's own. Let go, it is heard as it is set.
private struct SoundVolume: View {
    let title: String
    let sample: () -> Void
    @AppStorage private var volume: Double

    init(title: String, key: String, sample: @escaping () -> Void) {
        (self.title, self.sample) = (title, sample)
        _volume = AppStorage(wrappedValue: Sounds.usualVolume, key)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).accessibilityHidden(true)
            Slider(value: $volume, in: 0...100) {
                Text(title)
            } onEditingChanged: { moving in
                if !moving { sample() }
            }
        }
    }
}

/// Three sounds in sight. A tap plays one and sets it, and the one that is set plays again, which the system's
/// segmented control does not do.
private struct SoundChoice: View {
    let title: String
    let names: [String]
    let sound: Sound
    @AppStorage private var kept: String
    @Environment(\.dynamicTypeSize) private var size

    init(title: String, names: [String], sound: Sound) {
        (self.title, self.names, self.sound) = (title, names, sound)
        _kept = AppStorage(wrappedValue: sound.choices[0], sound.key)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
            row {
                ForEach(Array(zip(sound.choices, names)), id: \.0) { file, name in choice(file, name) }
            }
            .padding(2)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 22))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        }
    }

    private var chosen: String { sound.choices.contains(kept) ? kept : sound.choices[0] }

    /// Side by side; under each other in the largest type, where three words do not fit.
    private var row: AnyLayout { size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2)) }

    private func choice(_ file: String, _ name: String) -> some View {
        let set = file == chosen
        return Button {
            kept = file
            Sounds.phone.sample(sound)
        } label: {
            Text(name).font(.subheadline.weight(set ? .semibold : .regular)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background { if set { Capsule().fill(Color(.systemBackground)).shadow(color: .black.opacity(0.12), radius: 3, y: 1) } }
        }
        .buttonStyle(PressStyle(in: Capsule(), on: .other))
        .accessibilityAddTraits(set ? .isSelected : [])
        .accessibilityIdentifier("settings.\(file)")
    }
}

/// The group's words (design §9): Vera read them three times.
struct SoundWords {
    let title: String
    let effects: String
    let turn: String
    let turns: [String]
    let worked: String
    let successes: [String]
    let healed: String
    let healings: [String]
    let tap: String
    let music: String
    let pen: String
    let penVolume: String
    let silent: String

    static let russian = SoundWords(
        title: "Звук", effects: "Эффекты", turn: "Твой ход", turns: ["Стук", "Кубики", "Чернильница"],
        worked: "Получилось", successes: ["Сталь", "Кружки", "Монета"], healed: "Полегчало", healings: ["Выдох", "Склянки", "Глоток"],
        tap: "Нажми, чтобы послушать.", music: "Музыка", pen: "Перо Рассказчика",
        penVolume: "Громкость как у «Музыки».", silent: "Когда телефон в беззвучном режиме, игра молчит.")

    static let english = SoundWords(
        title: "Sound", effects: "Effects", turn: "Your turn", turns: ["Knock", "Dice", "Inkwell"],
        worked: "It worked", successes: ["Steel", "Tankards", "Coin"], healed: "You feel better", healings: ["Breath", "Vials", "Gulp"],
        tap: "Tap a sound to hear it.", music: "Music", pen: "The Narrator's pen",
        penVolume: "Its volume follows “Music”.", silent: "When the phone is on silent, the game makes no sound.")
}
