import Screen

/// What "Who's where" says of its own over a model (docs/who-is-where-design.md §3), in the table's language.
/// Each went to Vera before Stas.
struct PlaceWords {
    /// The view the button gives.
    let fromAbove: String
    let fromSide: String
    /// The ring around the player.
    let walk: String
    let table: TableWords
    private let lies: String
    private let feet: String
    private let you: String
    private let unconscious: String

    init(_ language: String) {
        let page = Words(language)
        table = TableWords(language)
<<<<<<< HEAD
        (you, unconscious) = (page.text("ui.page.you"), page.text("ui.page.unconscious"))
        let own =
            language == "ru"
            ? ["Сверху", "Сбоку", "Досюда дойдёшь за этот ход", "лежит", "фт"]
            : ["From above", "From the side", "You can walk this far", "down", "ft"]
        (fromAbove, fromSide, walk, lies, feet) = (own[0], own[1], own[2], own[3], own[4])
=======
        (you, unconscious, walk) = (page.text("ui.page.you"), page.text("ui.page.unconscious"), page.text("ui.page.walk"))
        let own =
            language == "ru"
            ? ["Сверху", "Сбоку", "лежит", "фт"]
            : ["From above", "From the side", "down", "ft"]
        (fromAbove, fromSide, lies, feet) = (own[0], own[1], own[2], own[3])
>>>>>>> app/rooms-in-their-own-dark
    }

    /// The name at a token, and "down" after it: of a foe the table says no more than that, of the player's own
    /// side it is the word the rest of the app has.
    func name(_ token: Diorama.Token) -> String {
        let name = token.side == .you ? you : token.name
        guard token.down else { return name }
        return "\(name), \(token.side == .you || token.side == .friend ? unconscious : lies)"
    }

    /// The player's own has no feet to say.
    func chip(_ chip: Diorama.Chip) -> String { chip.side == .you ? you : "\(chip.names), \(chip.feet) \(feet)" }
}
