import Foundation

/// What the library calls when a wire says something or ends: from any thread, in order.
public final class Ear: Sendable {
    private let onText: @Sendable (Data) -> Void
    private let onEnd: @Sendable (Int?) -> Void

    init(onText: @escaping @Sendable (Data) -> Void = { _ in }, onEnd: @escaping @Sendable (Int?) -> Void) {
        self.onText = onText
        self.onEnd = onEnd
    }

    public func heard(text: RustString) {
        onText(Data(text.toString().utf8))
    }

    /// The close code; the library says -1 for a wire that dropped or never opened.
    public func ended(code: Int32) {
        onEnd(code < 0 ? nil : Int(code))
    }
}

/// Takes one picture from the library.
public final class Basket: Sendable {
    private let onCome: @Sendable (PhoneLine.Picture) -> Void

    init(onCome: @escaping @Sendable (PhoneLine.Picture) -> Void) {
        self.onCome = onCome
    }

    public func came(status: UInt16, etag: RustString, body: RustVec<UInt8>) {
        let tag = etag.toString()
        let data = body.len() == 0 ? Data() : Data(bytes: body.as_ptr(), count: Int(body.len()))
        onCome(PhoneLine.Picture(status: Int(status), etag: tag.isEmpty ? nil : tag, data: data))
    }
}
