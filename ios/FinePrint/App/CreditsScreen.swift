import PhoneLine
import SwiftUI
import TableUI

/// Credits and licences (spec §5.4): the SRD 5.2.1 attribution and the adventure's licence from nat20-table's
/// `NOTICE.md` (Rule 7), Literata's and Caveat's OFL, the marks' ISC licence, and the licence of every
/// crate in the phone's library. English only, as the licences are.
struct CreditsScreen: View {
    private let libraries = LibraryLicence.all

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                section("SRD 5.2.1", Self.srd)
                section("The adventure", Self.adventure)
                section("Trademarks", Self.trademarks)
                section("Literata", Licences.literata)
                section("Caveat", Licences.caveat)
                section("Lucide", Licences.marks)
                ForEach(Array(libraries.enumerated()), id: \.offset) { _, licence in
                    section(licence.name, licence.text)
                }
            }
            .padding(20)
        }
        .background(Theme.ground)
        .navigationTitle(Words.current.settings.credits)
        .accessibilityIdentifier("credits")
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).foregroundStyle(Theme.ink)
            Text(text).font(.footnote).foregroundStyle(Theme.ink2).textSelection(.enabled)
        }
    }

    static let srd = """
        This work includes material from the System Reference Document 5.2.1 ("SRD 5.2.1") by Wizards of the Coast LLC, \
        available at https://www.dndbeyond.com/srd. The SRD 5.2.1 is licensed under the Creative Commons Attribution 4.0 \
        International License, available at https://creativecommons.org/licenses/by/4.0/legalcode.
        """

    static let adventure = """
        Our adventure content (characters, worlds, scenarios, lore, portraits, the bible) lives in nat20-studio \
        (https://github.com/StGerman/nat20-studio) under CC BY-NC 4.0 \
        (https://creativecommons.org/licenses/by-nc/4.0/), credit "nat20-table contributors". Copies published \
        in nat20-table before the move keep the CC-BY-4.0 they were published under.
        """

    static let trademarks = """
        Dungeons & Dragons, D&D, Wizards of the Coast and their logos are trademarks of Wizards of the Coast LLC. This project \
        is not affiliated with, endorsed by, or sponsored by Wizards of the Coast.
        """
}
