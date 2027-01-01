import ArtCache
import Observation
import Scenery
import Seat

/// The party's place as a model ("Who's where", docs/who-is-where-design.md): made ready as soon as the table
/// names it, so it stands when the page is opened, and kept while the party is there.
@MainActor @Observable
final class PlaceModel {
    /// The player looks straight down, not from the side.
    var fromAbove = false
    /// What draws the place once all its pictures are there. Nil before that, and for good when the model
    /// does not open: the painted plan stands meanwhile (rule E2, never an empty frame).
    private var ready: (model: Wire.SeatModel, painter: Painter)?
    @ObservationIgnored private var opening: (model: Wire.SeatModel, task: Task<Void, Never>)?

    func painter(for model: Wire.SeatModel?) -> Painter? {
        guard let model, ready?.model == model else { return nil }
        return ready?.painter
    }

    /// Called with every event: one that fails is tried again with the next, as a picture is.
    func open(_ model: Wire.SeatModel?, art: ArtCache?) {
        guard let model, let art else { return close() }
        guard ready?.model != model, opening?.model != model else { return }
        opening?.task.cancel()
        let task = Task {
            let painter = try? await Painter.open(model) { try await art.data($0) }
            guard !Task.isCancelled else { return }
            opening = nil
            if let painter { ready = (model, painter) }
        }
        opening = (model, task)
    }

    private func close() {
        opening?.task.cancel()
        opening = nil
        if ready != nil { ready = nil }
    }
}
