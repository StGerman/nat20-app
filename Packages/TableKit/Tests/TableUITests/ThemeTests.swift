import CoreText
import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// "Roll no. 11", «Бросок № 11»: the player never reads the bare id (decision 0098).
@Test(arguments: [("en", "Roll no. 11"), ("ru", "Бросок № 11"), ("de", "Roll no. 11")])
func aRollIsNamedByItsNumber(_ language: String, _ name: String) {
    #expect(TableWords(language).roll("r11") == name)
}

/// The bundle carries what the app shows: Literata with its licence, the marks with theirs.
@Test func theFontsAndTheirLicencesShip() {
    Fonts.register()
    let font = CTFontCreateWithName("Literata" as CFString, 18, nil)
    #expect(CTFontCopyFamilyName(font) as String == "Literata")
    #expect(Licences.literata.contains("SIL Open Font License, Version 1.1"))
    #expect(Licences.marks.contains("ISC License"))
}

@Test func everyMarkHasAFile() {
    #expect(TableUI.Mark.allCases.count == 31)
}

/// A face is asked for by its handle, then by the handle without its number, as the table's `faceFiles` serves it.
@Test func aFaceIsAskedForAsTheTableNamesIt() {
    #expect(Portrait.paths("ilsa") == ["portraits/ilsa.jpg"])
    #expect(Portrait.paths("goblin_2") == ["portraits/goblin_2.jpg", "portraits/goblin.jpg"])
    #expect(
        Portrait.paths("gw_1", kind: "Goblin Warrior") == [
            "portraits/gw_1.jpg", "portraits/gw.jpg", "portraits/goblin_warrior.jpg", "portraits/goblin.jpg",
        ])
    #expect(Portrait.paths("grey_wolf_2") == ["portraits/grey_wolf_2.jpg", "portraits/grey_wolf.jpg", "portraits/wolf.jpg"])
}

/// VoiceOver on Who's where hears how far and which way each one stands, and whether they are in reach.
@Test func aTokenSaysWhereItStands() {
    let label = Label(x: 0, y: 0, anchor: "middle", text: nil)
    let hero = YardToken(handle: "bren", name: "Bren", kind: nil, x: 10, y: 10, cls: "me", title: "Bren", label: label)
    let wolf = YardToken(handle: "wolf_1", name: "Wolf", kind: nil, x: 10, y: 0, cls: "hostile", title: "Wolf", label: label)
    #expect(TableWords("en").whereFrom(hero, to: wolf, reach: 30) == "10 ft north, within reach")
    #expect(TableWords("ru").whereFrom(hero, to: wolf, reach: 5) == "10 фт, север, дальше хода")
}

/// Past three, the rolls after the first go by number only.
@Test func aRollAfterTheFirstGoesByNumber() {
    #expect(TableWords("ru").rollNumber("r12") == "№ 12")
    #expect(TableWords("en").rollNumber("r12") == "no. 12")
}

/// Fifteen roll marks wrap as whole marks: none is cut, none passes the row, and they take few rows.
@Test func rollMarksWrapWhole() {
    let sizes = [CGSize(width: 90, height: 17)] + Array(repeating: CGSize(width: 40, height: 17), count: 14)
    let frames = FlowLayout.frames(sizes, width: 340, spacing: 10, rowSpacing: 4)
    #expect(frames.map(\.size) == sizes)
    #expect(frames.allSatisfy { $0.maxX <= 340 })
    #expect(Set(frames.map(\.minY)).count <= 3)
    // A mark wider than the row takes a row of its own rather than being squeezed.
    let wide = FlowLayout.frames([CGSize(width: 500, height: 17), CGSize(width: 40, height: 17)], width: 340, spacing: 10, rowSpacing: 4)
    #expect(wide[0].width == 500 && wide[1].minY > 0)
}

/// The dock shows the hero's health only once a situation has named it, never at `hello` alone.
@Test func theHerosHealthWaitsForTheFirstSituation() throws {
    let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .ru, run: "r", title: "t", wire: Wire.version)
    var view = PageView().reduce(.message(.hello(hello)))
    #expect(Screen(view).chrome.me == nil)
    let json = try JSONValue(parsing: Data((#"{"kind":"situation","situation":"# + situation(creatures: "") + "}").utf8))
    view = view.reduce(.message(.event(.init(event: try Wire.TableEvent(json: json), seq: 1)))).reduce(.message(.unnarrated))
    let hero = try #require(Screen(view).chrome.me)
    #expect(hero.part == 1)
    #expect(hero.spoken == "Bren, здоровье: 20 из 20")
}

/// A fight move's label is cut into the move, its target and the walk note: no arrow on the tile.
@Test func aMoveLabelSplitsIntoTheMoveAndItsTarget() {
    #expect(
        MoveLabel("Удар длинным мечом → гоблин 1 (подойти)")
            == MoveLabel(title: "Удар длинным мечом", target: "гоблин 1", note: "подойти"))
    #expect(MoveLabel("Удар длинным мечом → гоблин 1 (подойти)").targetLine == "гоблин 1 · подойти")
    #expect(MoveLabel("Зелье лечения → Брен") == MoveLabel(title: "Зелье лечения", target: "Брен"))
    #expect(MoveLabel("Longsword attack → goblin 2 (walk)").targetLine == "goblin 2 · walk")
    #expect(MoveLabel("Longsword attack → goblin 2").targetLine == "goblin 2")
    // A thing on the ground: the line shows its name where a creature's face and name would stand.
    #expect(MoveLabel("Поднять → сабля") == MoveLabel(title: "Поднять", target: "сабля"))
    #expect(MoveLabel("Pick Up → Scimitar (walk)").targetLine == "Scimitar · walk")
    #expect(MoveLabel("Second Wind") == MoveLabel(title: "Second Wind"))
    #expect(MoveLabel("Удар длинным мечом, другая цель…") == MoveLabel(title: "Удар длинным мечом, другая цель…"))
}

/// Each kind of fight move has its mark, and one the app does not know gets `hand` (design §7.1).
@Test(arguments: [
    ("melee_attack/longsword", TableUI.Mark.sword), ("unarmed_attack", .sword), ("use/potion_of_healing", .flaskRound),
    ("fighter/second_wind", .heartPulse), ("dodge", .shield), ("dash", .footprints), ("move", .footprints),
    ("spell/fire_bolt", .sparkles), ("accept_surrender", .handshake), ("fight_on", .swords), ("end_turn", .hourglass),
    ("fighter/action_surge", .hand), ("help/assist_ability_check", .hand),
])
func aMoveHasTheMarkOfItsKind(_ kind: String, _ mark: TableUI.Mark) {
    #expect(TableUI.Mark.move(kind, heals: kind.contains("potion") || kind.contains("second_wind")) == mark)
}

/// While the player types the moves fold away, but a card's choices and a reaction's answers stay.
@Test func theMovesFoldWhileTypingButACardOrReactionStays() throws {
    let plain = DockChrome(form: "moves", placeholder: "", open: true, spent: [], chips: [])
    #expect(foldsWhileTyping(plain))
    var reaction = plain
    reaction.sheet = .init(forced: true, reaction: .init(yes: "yes", no: "no"))
    #expect(!foldsWhileTyping(reaction))
    var card = plain
    card.card = .init(asked: true, choices: [])
    #expect(!foldsWhileTyping(card))
}

/// A new place holds the page until its pictures are in, never under half a second, never over one and a half.
@Test func theOpeningHoldsWithinItsBounds() {
    #expect(OpeningHold.hold(ready: .milliseconds(100)) == .milliseconds(500))
    #expect(OpeningHold.hold(ready: .milliseconds(900)) == .milliseconds(900))
    #expect(OpeningHold.hold(ready: .seconds(4)) == .milliseconds(1_500))
    #expect(OpeningHold.hold(ready: nil) == .milliseconds(1_500))
}

/// What a situation names is asked for ahead: the place's picture, its plans and the faces present.
@Test func aSituationsArtIsFetchedAhead() throws {
    let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
    let wolf =
        #"{"conditions":[],"distance_ft":10,"handle":"wolf_2","health":"unhurt","in_reach":false,"kind":"Grey Wolf","#
        + #""name":"Wolf","side":"hostile"}"#
    let json = try JSONValue(
        parsing: Data(
            (#"{"kind":"situation","place":{"name":"Yard","plate":"p","plan":"wend/yard","#
                + #""picture":{"art":"places/wend/mill-yard.jpg","focus":{"x":0.5,"y":0.5},"shows":"A yard."},"#
                + #""plan_art":{"light":"plans/wend/yard.jpg"},"#
                + #""drawing":{"light":"chapter/wend/light/mill_dog.webp","dark":"chapter/wend/dark/mill_dog.webp"}},"#
                + #""situation":"# + situation(creatures: wolf) + "}")
                .utf8))
    let view = PageView().reduce(.message(.hello(hello))).reduce(.message(.event(.init(event: try Wire.TableEvent(json: json), seq: 1))))
        .reduce(.message(.unnarrated))
    let asks = ArtAhead.asks(Screen(view))
    #expect(asks.contains(.init(path: "places/wend/mill-yard.jpg", pixels: ArtAhead.openerPixels)))
    #expect(asks.contains(.init(path: "plans/wend/yard.jpg", pixels: ArtAhead.planPixels)))
    #expect(asks.contains { $0.paths.first == "portraits/bren.jpg" })
    #expect(view.story.last { $0.beat == .plate }?.chapterDrawing?.path(dark: true) == "chapter/wend/dark/mill_dog.webp")
    #expect(asks.contains(.init(path: "chapter/wend/light/mill_dog.webp", pixels: ArtAhead.drawingPixels)))
    #expect(asks.contains(.init(path: "chapter/wend/dark/mill_dog.webp", pixels: ArtAhead.drawingPixels)))
    #expect(asks.contains { $0.paths == ["portraits/wolf_2.jpg", "portraits/wolf.jpg", "portraits/grey_wolf.jpg"] })
}

/// A situation as the table sends it: the human's character whole, and these creatures.
private func situation(creatures: String) -> String {
    let me = #"{"conditions":[],"effects":[],"handle":"bren","hp":20,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
    return #"{"creatures":["# + creatures + #"],"down":[],"me":"# + me + #","mode":"explore","next":[]}"#
}

/// A small room fills the page at 28 points a foot: its faces stay 48 wide, not 107, and a name keeps
/// to its face (Stas's phone run, 2026-12-23).
@Test func aSmallRoomDoesNotBlowUpItsFaces() {
    #expect(abs(YardDrawing.markScale(28) * 3.8 - YardDrawing.largestFace) < 0.01)
    #expect(YardDrawing.markScale(YardDrawing.footForFace) == YardDrawing.footForFace)
    let name = Yard.Name(x: 10, y: 13.6, anchor: "middle", text: "Торва")
    let point = YardDrawing.name(name, of: (10, 10), at: CGPoint(x: 280, y: 280), scale: 28)
    #expect(point.x == 280)
    #expect(abs(point.y - 280 - 3.6 * 48 / 3.8) < 0.01)
}
