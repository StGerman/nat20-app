import Seat

extension Wire.SeatAround {
    /// A room with nothing past its walls but its own dark. One with water past its edges is a ship's hold.
    var closed: Bool { land == .indoors && runs.isEmpty }
}

/// A place ready to be drawn: its faces and the shade on its ground.
struct Place {
    let model: Wire.SeatModel
    let mesh: Mesh
    let shade: FootShade

    /// `tall` says how tall each skin's picture is for its width, by its art path.
    init(_ model: Wire.SeatModel, tall: [String: Double]) {
        self.model = model
        let solids = Solids(model: model, tall: tall)
        var (mesh, land) = (Mesh(), Land(model: model, solids: solids))
        solids.build(into: &mesh)
        land.build(into: &mesh)
        if !model.around.closed { Land.mist(behind: model.frameFt, into: &mesh) }
        self.mesh = mesh
        shade = FootShade(model)
    }

    /// The table's pictures a model needs, by their art paths.
    static func art(_ model: Wire.SeatModel) -> [String] { [model.ground] + model.skins.values.map(\.art).sorted() }

    /// The middle of the place, and half its width and depth.
    var middle: (east: Double, north: Double) {
        ((model.frameFt.westFt + model.frameFt.eastFt) / 2, (model.frameFt.southFt + model.frameFt.northFt) / 2)
    }
    var half: (wide: Double, deep: Double) {
        ((model.frameFt.eastFt - model.frameFt.westFt) / 2, (model.frameFt.northFt - model.frameFt.southFt) / 2)
    }
}
