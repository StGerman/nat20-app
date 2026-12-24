import Seat

/// The "Go" pick (design §7.1, decision 37): the table says what each walk is for and how it gets there
/// (CON-111), and the screen only shows it. An older table sends no `go`, and its lines stay plain.
extension PageView {
    func going(_ choice: Choice) -> Chrome.Going? {
        guard let go = choice.body["go"], let purpose = go["purpose"]?.string else { return nil }
        var going = Chrome.Going(purpose: purpose)
        going.under = spoken(go["under"]?.string)
        going.reach = go["reach"]?.string
        going.reachLine = spoken(go["reach_line"]?.string)
        // Whom it leads to: everyone in the pick it opens, or the one creature it walks to at once.
        going.faces = (choice.body["next"]?.array ?? [choice.body]).compactMap { line in
            guard let target = line["target"], let handle = target["handle"]?.string else { return nil }
            return Chrome.Going.Face(handle: handle, name: target["name"]?.string ?? shownName(handle))
        }
        return going
    }

    /// A name as it opens a line: "Goblin 1", «Поленница».
    func capitalized(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }
}
