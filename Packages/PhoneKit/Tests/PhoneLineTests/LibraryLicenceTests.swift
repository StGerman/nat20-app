import Testing

@testable import PhoneLine

@Suite struct LibraryLicenceTests {
    /// CDLA-Permissive-2.0 came in on the condition that the app shows its text (nat20-table CON-101).
    @Test func theRootCertificatesCarryTheirLicence() throws {
        let licence = try #require(LibraryLicence.all.first { $0.text.contains("- webpki-roots ") })
        #expect(licence.name == "Community Data License Agreement Permissive 2.0")
        #expect(licence.text.contains("Data Recipient(s) agree"))
    }

    @Test func everyEntryNamesItsCratesAndHasItsText() {
        #expect(LibraryLicence.all.count > 100)
        for licence in LibraryLicence.all {
            #expect(licence.text.hasPrefix("- "), "\(licence.name)")
            #expect(licence.text.contains("\n\n"), "\(licence.name)")
        }
    }
}
