import Seat

/// The dead as the story has told them (`ui/people.ts` `asTold`): until a line of the story names
/// the dead person after the death, they show as they were, lying in the scene or not here.
func asTold(_ people: [JSONValue], told: [String], alive: [String: JSONValue]) -> [JSONValue] {
    people.map { person in
        let id = person["id"]?.string ?? ""
        guard person["state"]?.string == "dead", !told.contains(id) else { return person }
        // Until the death is told the card keeps what it showed alive, so it gives nothing away.
        let was = alive[id]
        var kept = person.setting("remembers", was?["remembers"] ?? person["remembers"])
        if let seen = was?["lastSeen"], seen.truthy, person["lastSeen"]?.truthy != true { kept = kept.setting("lastSeen", seen) }
        if person["inScene"]?.truthy == true {
            return kept.setting("lastSeen", nil).setting("state", .string("unconscious")).setting("health", .string("down"))
        }
        return kept.setting("state", .string("elsewhere"))
    }
}

/// Whether `text` names one of `forms` as a whole word (`ui/people.ts` `nameSpans`, rule N1).
func names(_ text: String, _ forms: [String]) -> Bool {
    let letters = Array(text.unicodeScalars)
    let wanted = forms.filter { !$0.isEmpty }.map { Array($0.unicodeScalars) }
    guard !wanted.isEmpty else { return false }
    for at in letters.indices where at == 0 || !isLetter(letters[at - 1]) {
        for form in wanted where letters[at...].starts(with: form) {
            let after = at + form.count
            if after >= letters.count || !isLetter(letters[after]) { return true }
        }
    }
    return false
}

/// A letter or a mark, as the table's `/[\p{L}\p{M}]/u` tests one.
func isLetter(_ scalar: Unicode.Scalar, marks: Bool = true) -> Bool {
    switch scalar.properties.generalCategory {
    case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: true
    case .nonspacingMark, .spacingMark, .enclosingMark: marks
    default: false
    }
}
