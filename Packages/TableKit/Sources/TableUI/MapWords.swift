/// The party map's lines (party-map design §6.3, read by Vera), English first.
struct MapWords: Sendable {
    let pencil: String
    let ink: String
    let here: String
    let newInk: String
    let show: String
    let legend: String

    init(_ language: String) {
        self = language == "ru" ? .russian : .english
    }

    private init(_ lines: [String]) {
        (pencil, ink, here, newInk, show, legend) = (lines[0], lines[1], lines[2], lines[3], lines[4], lines[5])
    }

    static let english = MapWords([
        "Pencil: the Dead Man's notes.", "Ink: ours, for what we did and found out.", "We are here.", "New ink on the map.", "Show",
        "Legend",
    ])
    static let russian = MapWords([
        "Карандаш — заметки Мертвеца.", "Чернила — наши: что сделали и что узнали.", "Мы здесь.", "На карте новая пометка.", "Показать",
        "Легенда",
    ])
}
