import Foundation

extension Wire.PageMessage {
    /// The frame as it goes on the socket.
    public var frame: String {
        let data = (try? Tape.encoder.encode(self)) ?? Data()
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}

extension Wire.TableEvent {
    /// The event from its JSON, as the table would have sent it.
    public init(json: JSONValue) throws {
        self = try JSONDecoder().decode(Wire.TableEvent.self, from: Tape.encoder.encode(json))
    }
}

extension Wire.HostMessage {
    /// The table's last word on the game, when this is one.
    public var end: Wire.TableEvent.EndBody? {
        if case .event(let body) = self, case .end(let end) = body.event { return end }
        return nil
    }
}

extension Wire.HumanPrompt {
    /// A road card waits for the human's word.
    public var isCard: Bool {
        if case .card = self { return true }
        return false
    }
}

/// Kept by their wire spelling in the app's settings.
extension Wire.NarratorVoice: RawRepresentable {}
extension Wire.PlayersEffort: RawRepresentable {}
