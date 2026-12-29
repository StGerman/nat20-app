import SafariServices
import Seat
import SwiftUI
import TableUI

/// Settings (spec §5.4): ChatGPT, Storyteller, Reading and About (T1). From Table link and from the
/// table's top right; at the table, the table keeps playing under it.
struct SettingsSheet: View {
    let account: Account
    let developer: () -> Void
    @AppStorage(Preferences.appearance) private var appearance = Preferences.Appearance.phone
    @AppStorage(Preferences.voice) private var voice = Wire.NarratorVoice.plain
    @AppStorage(Preferences.developer) private var developerMode = Preferences.developerByDefault
    @State private var taps = 0
    @State private var usage = false
    @Environment(\.dismiss) private var dismiss
    private let words = Words.current

    var body: some View {
        NavigationStack {
            Form {
                Section(words.chatGPT) { chatGPT }
                Section {
                    Picker(words.settings.voice, selection: $voice) {
                        ForEach([Wire.NarratorVoice.plain, .fireside, .appetite, .defence, .dare], id: \.self) {
                            Text(words.settings.voices[$0]?.name ?? "").tag($0)
                        }
                    }
                    .accessibilityIdentifier("settings.voice")
                } header: {
                    Text(words.settings.storyteller)
                } footer: {
                    Text([words.settings.voices[voice]?.line, words.settings.voiceChange].compactMap(\.self).joined(separator: " "))
                }
                Section(words.settings.reading) {
                    Picker(words.settings.appearance, selection: $appearance) {
                        Text(words.settings.asPhone).tag(Preferences.Appearance.phone)
                        Text(words.settings.light).tag(Preferences.Appearance.light)
                        Text(words.settings.dark).tag(Preferences.Appearance.dark)
                    }
                }
                SpeedSection(words: words.settings)
                GameSection(words: words.settings)
                SoundSection(words: words.settings.sound)
                Section(words.settings.about) { about }
            }
            .navigationTitle(words.settings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(words.settings.done) { dismiss() } }
            }
            .sheet(isPresented: $usage) { UsagePage().ignoresSafeArea() }
        }
        .accessibilityIdentifier("settings")
    }

    @ViewBuilder private var chatGPT: some View {
        if account.status == .signedIn {
            VStack(alignment: .leading, spacing: 2) {
                Text(words.signedIn)
                Text(words.settings.plan).font(.footnote).foregroundStyle(.secondary)
            }
            Button(words.settings.planLeft) { usage = true }
            Button(words.signOut, role: .destructive) { account.signOut() }
        } else {
            Button(words.signIn) { account.signIn() }.disabled(account.status == .signingIn)
        }
    }

    @ViewBuilder private var about: some View {
        // Seven taps on Version turn developer mode on (spec D1).
        LabeledContent(words.settings.version, value: BuildInfo.current.short)
            .contentShape(Rectangle())
            .onTapGesture {
                taps += 1
                if taps >= 7 { developerMode = true }
            }
        NavigationLink(words.settings.credits) { CreditsScreen() }
        if developerMode { Button("Developer", action: developer) }
    }
}

/// How fast the story is written out (decision 46), from slow to as it comes, and a line written at that
/// speed. With Reduce Motion or VoiceOver paragraphs land whole, and there is nothing to choose.
private struct SpeedSection: View {
    let words: SettingsWords
    @AppStorage(Preferences.textSpeed) private var speed = TextSpeed.usual
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        if !reduceMotion, !voiceOver {
            Section {
                LabeledContent(words.speed, value: words.speed(speed))
                Slider(value: stop, in: 0...Double(TextSpeed.allCases.count - 1), step: 1) { Text(words.speed) }
                    .accessibilityValue(words.speed(speed))
                    .accessibilityIdentifier("settings.speed")
                SpeedSample(text: words.speedSample, speed: speed)
            }
        }
    }

    private var stop: Binding<Double> {
        Binding(
            get: { Double(TextSpeed.allCases.firstIndex(of: speed) ?? 0) },
            set: { speed = TextSpeed.allCases[Int($0.rounded())] })
    }
}

/// What the player may turn off at the table, and how fast it moves (design decisions 60 and 62). With Reduce
/// Motion nothing moves, and there is no speed to choose.
private struct GameSection: View {
    let words: SettingsWords
    @AppStorage(Preferences.animationSpeed) private var speed = AnimationSpeed.usual
    @AppStorage(Preferences.vibrate) private var vibrate = true
    @AppStorage(Preferences.lightEndTurn) private var lightEndTurn = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Section(words.inGame) {
            if !reduceMotion {
                LabeledContent(words.animation, value: words.animations[speed] ?? "")
                Slider(value: stop, in: 0...Double(AnimationSpeed.allCases.count - 1), step: 1) { Text(words.animation) }
                    .accessibilityValue(words.animations[speed] ?? "")
                    .accessibilityIdentifier("settings.animation")
            }
            Toggle(words.vibrate, isOn: $vibrate).accessibilityIdentifier("settings.vibrate")
            Toggle(words.lightEndTurn, isOn: $lightEndTurn).accessibilityIdentifier("settings.lightEndTurn")
        }
    }

    private var stop: Binding<Double> {
        Binding(
            get: { Double(AnimationSpeed.allCases.firstIndex(of: speed) ?? 0) },
            set: { speed = AnimationSpeed.allCases[Int($0.rounded())] })
    }
}

/// chatgpt.com/settings/usage in a browser sheet over the app.
struct UsagePage: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: URL(string: "https://chatgpt.com/settings/usage") ?? URL(fileURLWithPath: "/"))
    }

    func updateUIViewController(_ page: SFSafariViewController, context: Context) {}
}

/// The developer's screen, English only (spec D3). PR 9 fills it; this PR brings its switch and the
/// link the simulator cannot scan (L6), and how fast the last table answered.
struct DeveloperScreen: View {
    let sit: (String) -> Bool
    @AppStorage(Preferences.developer) private var developerMode = Preferences.developerByDefault
    @AppStorage(Preferences.dieInPlace) private var dieInPlace = false
    @State private var text = ""
    @State private var refused = false
    @Environment(\.dismiss) private var dismiss
    private let build = BuildInfo.current

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Developer mode", isOn: $developerMode)
                Toggle("The die comes up in place", isOn: $dieInPlace)
                Section("Table") {
                    TextField("fineprint://table?…", text: $text, axis: .vertical)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().lineLimit(1...3)
                    Button("Paste a link") { text = UIPasteboard.general.string ?? "" }
                    Button("Sit at the table") {
                        refused = !sit(text)
                        if !refused { dismiss() }
                    }
                    .disabled(text.isEmpty)
                    if refused { Text("Not a table link.").foregroundStyle(.red) }
                }
                Section("Last connection") {
                    LabeledContent("Sat down", value: LineTimes.last(.satDown))
                    LabeledContent("Came back", value: LineTimes.last(.cameBack))
                        .accessibilityElement(children: .combine).accessibilityIdentifier("line.cameBack")
                    LabeledContent("Reconnected", value: LineTimes.last(.reconnected))
                    LabeledContent("Picture", value: LineTimes.last(.picture))
                    LabeledContent("Not reached", value: LineTimes.lastTrouble).textSelection(.enabled)
                }
                Section("Build") {
                    LabeledContent("Version", value: build.short)
                    LabeledContent("Commit", value: build.commit).textSelection(.enabled)
                    LabeledContent("Built", value: build.builtText)
                }
            }
            .navigationTitle("Developer")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
