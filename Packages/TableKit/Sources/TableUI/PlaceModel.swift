<<<<<<< HEAD
import ArtCache
=======
import Foundation
>>>>>>> app/rooms-in-their-own-dark
import OSLog
import Observation
import Scenery
import Seat

/// The party's place as a model ("Who's where", docs/who-is-where-design.md): made ready as soon as the table
/// names it, so it stands when the page is opened, and kept while the party is there.
@MainActor @Observable
final class PlaceModel {
<<<<<<< HEAD
=======
    /// Fetches one of the table's pictures by its path.
    typealias Art = @Sendable (String) async throws -> Data

>>>>>>> app/rooms-in-their-own-dark
    /// The player looks straight down, not from the side.
    var fromAbove = false
    /// What draws the place once all its pictures are there. Nil before that, and for good when the model
    /// does not open: the painted plan stands meanwhile (rule E2, never an empty frame).
    private var ready: (model: Wire.SeatModel, painter: Painter)?
<<<<<<< HEAD
    @ObservationIgnored private var opening: (model: Wire.SeatModel, task: Task<Void, Never>)?
=======
    @ObservationIgnored private(set) var opening: (model: Wire.SeatModel, task: Task<Void, Never>)?
>>>>>>> app/rooms-in-their-own-dark

    func painter(for model: Wire.SeatModel?) -> Painter? {
        guard let model, ready?.model == model else { return nil }
        return ready?.painter
    }

    /// Called with every new situation: one that fails is tried again with the next, as a picture is.
<<<<<<< HEAD
    func open(_ model: Wire.SeatModel?, art: ArtCache?) {
        let told = "asked to open: model \(model != nil), art \(art != nil)"
        Logger(subsystem: "dev.nat20.fineprint", category: "place").notice("\(told, privacy: .public)")
        guard let model, let art else { return close() }
        guard ready?.model != model, opening?.model != model else { return }
        opening?.task.cancel()
=======
    /// One still on its way for another place is given up, also when the party is back where a model stands.
    func open(_ model: Wire.SeatModel?, art: Art?) {
        guard let model, let art else { return close() }
        guard opening?.model != model else { return }
        leave()
        guard ready?.model != model else { return }
>>>>>>> app/rooms-in-their-own-dark
        let task = Task {
            let painter = await Self.painter(model, art)
            guard !Task.isCancelled else { return }
            opening = nil
            if let painter { ready = (model, painter) }
        }
        opening = (model, task)
    }

    /// Nil when the model does not open; why, or how long it took, is in the phone's own log.
<<<<<<< HEAD
    private static func painter(_ model: Wire.SeatModel, _ art: ArtCache) async -> Painter? {
        let (log, began) = (Logger(subsystem: "dev.nat20.fineprint", category: "place"), ContinuousClock.now)
        do {
            let painter = try await Painter.open(model) { try await art.data($0) }
=======
    private static func painter(_ model: Wire.SeatModel, _ art: Art) async -> Painter? {
        let (log, began) = (Logger(subsystem: "dev.nat20.fineprint", category: "place"), ContinuousClock.now)
        do {
            let painter = try await Painter.open(model, art: art)
>>>>>>> app/rooms-in-their-own-dark
            log.notice("The place stands after \(began.duration(to: .now), privacy: .public)")
            return painter
        } catch {
            log.error("No model of the place: \(error, privacy: .public)")
            return nil
        }
    }

<<<<<<< HEAD
    private func close() {
        opening?.task.cancel()
        opening = nil
=======
    /// The table is left: nothing of it is fetched or made ready any more. What stands goes with the table's view.
    func leave() {
        opening?.task.cancel()
        opening = nil
    }

    private func close() {
        leave()
>>>>>>> app/rooms-in-their-own-dark
        if ready != nil { ready = nil }
    }
}
