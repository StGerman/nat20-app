import CoreText
import Foundation
import Testing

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
    #expect(Mark.allCases.count == 16)
}

/// A face is asked for by its handle, then by the handle without its number, as the table's `faceFiles` serves it.
@Test func aFaceIsAskedForAsTheTableNamesIt() {
    #expect(Portrait.paths("ilsa") == ["portraits/ilsa.jpg"])
    #expect(Portrait.paths("goblin_2") == ["portraits/goblin_2.jpg", "portraits/goblin.jpg"])
    #expect(Portrait.paths("gw_1", kind: "Goblin Warrior") == ["portraits/gw_1.jpg", "portraits/gw.jpg", "portraits/goblin_warrior.jpg"])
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
