import Foundation

extension Wire.PageMessage {
    /// The frame as it goes on the socket.
    public var frame: String {
        let data = (try? Tape.encoder.encode(self)) ?? Data()
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}

extension Wire.HumanPrompt {
    /// A road card waits for the human's word.
    public var isCard: Bool {
        if case .card = self { return true }
        return false
    }
}
