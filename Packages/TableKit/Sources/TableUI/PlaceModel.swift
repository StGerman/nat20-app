import ArtCache
import OSLog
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

    /// Called with every new situation: one that fails is tried again with the next, as a picture is.
    func open(_ model: Wire.SeatModel?, art: ArtCache?) {
        let told = "asked to open: model \(model != nil), art \(art != nil)"
        Logger(subsystem: "dev.nat20.fineprint", category: "place").notice("\(told, privacy: .public)")
        guard let model, let art else { return close() }
        guard ready?.model != model, opening?.model != model else { return }
        opening?.task.cancel()
        let task = Task {
            let painter = await Self.painter(model, art)
            guard !Task.isCancelled else { return }
            opening = nil
            if let painter { ready = (model, painter) }
        }
        opening = (model, task)
    }

    /// Nil when the model does not open; why, or how long it took, is in the phone's own log.
    private static func painter(_ model: Wire.SeatModel, _ art: ArtCache) async -> Painter? {
        let (log, began) = (Logger(subsystem: "dev.nat20.fineprint", category: "place"), ContinuousClock.now)
        do {
            let painter = try await Painter.open(model) { try await art.data($0) }
            log.notice("The place stands after \(began.duration(to: .now), privacy: .public)")
            return painter
        } catch {
            log.error("No model of the place: \(error, privacy: .public)")
            return nil
        }
    }

    private func close() {
        opening?.task.cancel()
        opening = nil
        if ready != nil { ready = nil }
    }
}
