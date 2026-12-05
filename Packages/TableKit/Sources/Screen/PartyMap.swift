import Seat

/// The party's map as the seat was sent it (MAP-40, nat20-table `SeatMap`), Swift's own part of the
/// screen (system design §6.3): the table sends it only when it changed, so the screen keeps the last.
public struct PartyMap: Equatable, Sendable, Encodable {
    /// One sheet: its bare base, its size in sheet px, the party's mark, and the baked pieces over it.
    public struct Sheet: Equatable, Sendable, Encodable {
        public var id: String
        public var name: String
        public var light: String
        public var dark: String
        public var width: Double
        public var height: Double
        public var mark: [Double]?
        public var pieces: [Piece]
    }

    /// One baked piece, placed by its top left and size in sheet px.
    public struct Piece: Equatable, Sendable, Encodable {
        public var id: String
        public var kind: String
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var hand: String?
        public var label: String?
        public var note: String?
    }

    /// The sheet with the party's mark.
    public var open: String
    /// Where the pieces lie, before `/<theme>/<id>.webp`.
    public var piecesArt: String
    public var sheets: [Sheet]

    init?(_ json: JSONValue?) {
        guard let json, let sheets = json["sheets"]?.array else { return nil }
        open = json["open"]?.string ?? "area"
        piecesArt = json["pieces_art"]?.string ?? ""
        self.sheets = sheets.map(Sheet.init)
    }

    /// The file of a piece, in a theme.
    public func art(_ piece: Piece, dark: Bool) -> String {
        "\(piecesArt)/\(dark ? "dark" : "light")/\(piece.id).webp"
    }
}

extension PartyMap.Sheet {
    init(_ json: JSONValue) {
        id = json["id"]?.string ?? ""
        name = json["name"]?.string ?? ""
        light = json["base"]?["light"]?.string ?? ""
        dark = json["base"]?["dark"]?.string ?? light
        let size = json["size"]?.array?.compactMap(\.number) ?? []
        (width, height) = (size.first ?? 1, size.dropFirst().first ?? 1)
        mark = json["mark"]?.array?.compactMap(\.number)
        pieces = (json["pieces"]?.array ?? []).map(PartyMap.Piece.init)
    }
}

extension PartyMap.Piece {
    init(_ json: JSONValue) {
        id = json["id"]?.string ?? ""
        kind = json["kind"]?.string ?? ""
        let at = json["at"]?.array?.compactMap(\.number) ?? []
        let box = json["box"]?.array?.compactMap(\.number) ?? []
        (x, y) = (at.first ?? 0, at.dropFirst().first ?? 0)
        (width, height) = (box.first ?? 0, box.dropFirst().first ?? 0)
        hand = json["hand"]?.string
        label = json["label"]?.string
        note = json["note"]?.string
    }
}

/// New ink on the map (design §6.1): one story line after the narration that told the deed, with
/// «Показать»; `after` is the id of the story row it follows, `fresh` the pieces that are new.
public struct MapNote: Equatable, Sendable, Encodable {
    public var after: Int?
    public var fresh: [String]
}

extension PageView {
    /// A frame that carries a map: the screen keeps it, and new company pieces get their story line.
    func mapped(_ event: TableEvent) -> PageView {
        guard let map = PartyMap(event.body["map"]) else { return self }
        var next = self
        next.partyMap = map
        let fresh = event.body["map"]?["fresh"]?.array?.compactMap(\.string) ?? []
        if !fresh.isEmpty { next.mapNotes.append(MapNote(after: story.last?.id, fresh: fresh)) }
        return next
    }
}

/// A held frame that a newer one replaces before its narration: the table sends the map only when it
/// changed, so the newer frame takes the older one's map, its fresh ink with it.
func carryingMap(from held: TableEvent, to event: TableEvent) -> TableEvent? {
    guard let map = held.body["map"], event.body["map"] == nil else { return nil }
    return try? TableEvent(json: event.body.setting("map", map))
}
