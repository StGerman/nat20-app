import Foundation
import Seat
import Testing

@testable import Screen
@testable import TableUI

/// A speaker that writes down what it is given.
@MainActor final class Listener {
    var played: [Playing] = []
    var hushes = 0
    var tunes: [Playing] = []
    var othersPlay = false
    var fades = 0
    var pens: [Playing] = []
    func play(_ playing: Playing) {
        switch playing.part {
        case .things: played.append(playing)
        case .bass: tunes.append(playing)
        case .pen: pens.append(playing)
        }
    }
    func hush() { hushes += 1 }
    var out: SoundOut { SoundOut(play: play, hush: hush, fade: { self.fades += 1 }, othersPlay: { self.othersPlay }) }
    /// The files played, without their folder and ending.
    var names: [String] { played.map { $0.take.file.deletingPathExtension().lastPathComponent } }
}

/// The table's things (design §8.2, decision 63): which take plays and when, and that two at once are one.
@MainActor @Suite final class SoundTests {
    private let saved: UserDefaults
    private let suite = "sound-tests-\(UUID().uuidString)"
    private let tape = Listener()
    private var now = Date(timeIntervalSinceReferenceDate: 0)

    init() throws {
        saved = try #require(UserDefaults(suiteName: suite))
    }

    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    private func table(told: @escaping (String) -> Void = { _ in }) -> Sounds {
        var takes: [String: [SoundShelf.Take]] = [:]
        for name in Sound.allCases.flatMap(\.choices) + Tune.allCases.map(\.rawValue) + ["pen"] {
            takes[name] = (1...3).map { .init(file: URL(filePath: "/\(name)-\($0).wav"), lands: ["die", "sign"].contains(name) ? 0.5 : 0) }
        }
        return Sounds(saved: saved, shelf: SoundShelf(takes: takes), out: tape.out, clock: { self.now }, told: told)
    }

    @Test func noTakeComesTwiceInARow() {
        let table = table()
        for _ in 0..<4 {
            table.play(.turn)
            now += 5
        }
        #expect(tape.names == ["turn-knock-1", "turn-knock-2", "turn-knock-3", "turn-knock-1"])
        #expect(Set(tape.played.map(\.rate)).count == 4, "the same take is a little higher or lower the next time")
        #expect(tape.played.allSatisfy { (0.98...1.02).contains($0.rate) })
    }

    /// The knock and the blow of one moment: the blow. And a knock that follows it at once is not heard.
    @Test func twoAtOnceAreOneTheHeavier() {
        let table = table()
        table.play(.turn)
        table.play(.hurt)
        #expect(tape.names == ["turn-knock-1", "hurt-1"] && tape.hushes == 1)
        now += 0.3
        table.play(.turn)
        #expect(tape.names.count == 2)
        now += 0.3
        table.play(.turn)
        #expect(tape.names.last == "turn-knock-2")
    }

    /// The last knock of the die is on the frame it stops, at whatever rate this take runs: the file starts late, or waits.
    @Test func theDieLandsWhenItStops() {
        let table = table()
        for lead in [0.4, 1.6] {
            table.play(.die, landsIn: lead)
            let playing = tape.played[tape.played.count - 1]
            #expect(playing.rate != 1 && abs((playing.waits + 0.5 - playing.skips) / playing.rate - lead) < 1e-9)
            #expect((playing.skips > 0) == (lead < 0.5) && (playing.waits > 0) == (lead > 0.5))
            now += 5
        }
        table.play(.die)
        #expect(abs(tape.played[2].skips - 0.48) < 1e-9, "where nothing moves only the last knock is heard")
    }

    /// The die and what it came to are one sound.
    @Test func theOutcomeSoundsOnTheDie() {
        let table = table()
        table.play(.die, landsIn: 0.4)
        now += 0.4
        table.play(.worked)
        #expect(tape.names == ["die-1", "win-steel-1"] && tape.hushes == 0, "the last knock rings on")
        now += 5
        table.play(.die, landsIn: 0.4)
        now += 0.1
        table.play(.missed)
        #expect(tape.names.last == "miss-1" && tape.hushes == 1, "stopped by a tap, the die rolls no more")
    }

    /// What the screen shows, heard: the die on its tile, a tap that stops it, the bar of the health line.
    @Test func theScreenPlaysThem() {
        func token(_ id: String, _ outcome: String) -> RollToken {
            RollToken(id: id, roller: "Bren", by: "bren", label: "", kind: "", d20: [9], total: 14, outcome: outcome, text: "", own: true)
        }
        let state = TableViewState()
        state.sounds = table()
        state.dieRolls(for: 0.4)
        now += 0.4
        state.dieStopped(on: token("r1", "hit"))
        state.dieStopped(on: token("r1", "hit"))
        #expect(tape.names == ["die-1", "win-steel-1"], "one roll sounds once")
        now += 5
        state.dieRolls(for: 0.4)
        now += 0.1
        state.dieStopped(on: token("r2", "value"), early: true)
        #expect(tape.names.suffix(2) == ["die-2", "die-3"] && tape.hushes == 1, "with nothing it came to, the last knock tells it stopped")
        #expect(tape.played.last?.waits == 0)
        now += 5
        state.healthMoved(blow: true)
        #expect(tape.names.last == "hurt-1" && state.felt.what == .wound)
        now += 5
        let felt = state.felt
        state.healthMoved(blow: false)
        #expect(tape.names.last == "heal-breath-1" && state.felt == felt, "a healing is heard and not felt")
    }

    /// The bass (decision 64) has its own volume, is played as recorded, and gives way to the player's own music.
    @Test func theBassStandsApart() throws {
        let table = table()
        saved.set(0.0, forKey: Sounds.effects)
        for _ in 0..<2 { table.tune(.night, after: 0.5) }
        #expect(tape.tunes.map { $0.take.file.lastPathComponent } == ["theme-night-1.wav", "theme-night-2.wav"])
        #expect(tape.tunes.allSatisfy { $0.rate == 1 && $0.waits == 0.5 })
        tape.othersPlay = true
        table.tune(.day)
        #expect(tape.tunes.count == 2)
        table.sampleTune()
        #expect(tape.tunes.last?.take.file.lastPathComponent == "theme-end-1.wav", "in Settings it is heard all the same")
        saved.set(0.0, forKey: Sounds.music)
        table.sampleTune()
        #expect(tape.tunes.count == 3 && tape.played.isEmpty)
        table.fadeTune()
        #expect(tape.fades == 1)
    }

    /// The Narrator's pen (decision 67): off until it is turned on, with the bass's volume, and never for others.
    @Test func thePenScratchesTheNarratorsWords() async {
        #expect(writing(.speech, with: table()).strokes(after: now).isEmpty)
        let state = writing(.narration, with: table())
        let strokes = state.strokes(after: now)
        #expect(strokes.count == 4 && strokes.first == now, "a dash is no word")
        #expect(state.strokes(after: strokes[1] + 0.11) == Array(strokes[2...]), "what was written in silence stays silent")
        for start in strokes { #expect(state.strokes(after: start).first == start) }
        state.sounds?.stroke()
        #expect(tape.pens.isEmpty)
        saved.set(true, forKey: Sounds.pen)
        state.sounds?.stroke()
        #expect(tape.pens.count == 1 && tape.played.isEmpty && tape.tunes.isEmpty)
        saved.set(0.0, forKey: Sounds.music)
        state.sounds?.stroke()
        #expect(tape.pens.count == 1)
    }

    /// The app sleeps under the first word for so many seconds: what was written meanwhile is not scratched at once
    /// when it wakes.
    @Test(arguments: [(0.0, 4), (10, 1)]) func thePenMakesUpForNothing(asleep: Double, heard: Int) async {
        saved.set(true, forKey: Sounds.pen)
        var clock = now
        let state = writing(.narration, with: table { _ in clock += asleep })
        await state.scratch { clock }
        #expect(tape.pens.count == heard)
    }

    /// Turned off again, or Settings closed: the words of the sample still to come are not heard.
    @Test func theSampleOfThePenStops() async {
        var sample: Task<Void, Never>?
        let table = table { _ in sample?.cancel() }
        sample = Task { await table.samplePen() }
        await sample?.value
        #expect(tape.pens.count == 1)
    }

    private func writing(_ beat: Beat, with sounds: Sounds) -> TableViewState {
        var line = StoryLine(beat, "Волк — у телеги. Тихо.")
        line.id = 1
        let state = TableViewState()
        state.sounds = sounds
        state.speed = .fast
        state.tell([.line(line, look: RowLook(), key: 1)], at: now)
        state.write(at: now)
        return state
    }

    @Test func theTablesWordsTellTheOutcome() {
        #expect(["hit", "critical_hit", "success"].map(Sound.init(outcome:)) == [.worked, .worked, .worked])
        #expect(["miss", "failure"].map(Sound.init(outcome:)) == [.missed, .missed])
        #expect(["value", "", "tie"].compactMap(Sound.init(outcome:)).isEmpty, "damage and initiative come to nothing")
    }

    @Test func thePlayersChoiceAndVolumeHold() {
        var asked: [String] = []
        let table = table { asked.append($0) }
        #expect(table.chosen(.worked) == "win-steel")
        saved.set("win-coin", forKey: Sound.worked.key)
        saved.set("a sound of an older app", forKey: Sound.turn.key)
        table.sample(.worked)
        table.sample(.turn)
        #expect(tape.names == ["win-coin-1", "turn-knock-1"])
        saved.set(100.0, forKey: Sounds.effects)
        table.sample(.healed)
        #expect(tape.played[2].gain > tape.played[0].gain && tape.played[2].gain <= 1)
        saved.set(0.0, forKey: Sounds.effects)
        table.sample(.turn)
        now += 5
        table.play(.hurt)
        #expect(tape.names.count == 3 && asked.count == 3, "at zero the things are silent")
    }

    @Test func aBuildWithoutTheFilesIsSilent() {
        #expect(SoundShelf(folder: nil).takes.isEmpty)
        #expect(SoundShelf(folder: URL(filePath: "/no/such/folder")).takes.isEmpty)
        Sounds(saved: saved, shelf: SoundShelf(), out: tape.out).play(.turn)
        #expect(tape.played.isEmpty)
    }

    @Test func theShelfReadsTheFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: suite)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["die-10.wav", "die-2.wav", "turn-knock-1.wav", "SOURCES.md"] {
            try Data().write(to: folder.appending(path: name))
        }
        try Data(#"{"die-2.wav": 0.65}"#.utf8).write(to: folder.appending(path: "lands.json"))
        let takes = SoundShelf(folder: folder).takes
        #expect(Set(takes.keys) == ["die", "turn-knock"])
        #expect(takes["die"]?.map(\.file.lastPathComponent) == ["die-2.wav", "die-10.wav"])
        #expect(takes["die"]?.map(\.lands) == [0.65, 0])
    }
}
