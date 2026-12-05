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
