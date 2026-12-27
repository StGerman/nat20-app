import Foundation

/// The link in the letters a QR code packs tightest: capitals, digits and a few signs. A link that works
/// away from home made the Mac's code 85 squares across, too fine for an iPhone to read from the screen;
/// this one is as coarse as a home link's.
///
/// `FINEPRINT://T/<host>:<port>/<TABLE>/<seat>/<relay or ->[/<peer>/<pass>]`, the tokens and the key in
/// Base32 of their bytes. It names no relay: a table met through another relay than ours keeps the long
/// link, as does one with anything else these letters can't say.
extension TableLink {
    /// Our relay, as nat20-table's `remote.rs` writes it in every link.
    static let ourRelay = "https://nat20-relay.fly.dev/"
    private static let head = "FINEPRINT://T/"

    /// What the Mac draws as a code; `text` is what it copies.
    public var code: String {
        guard let short = shortCode, TableLink(short) == self else { return text }
        return short
    }

    private var shortCode: String? {
        guard let table, let seat = Base32.text(ofHex: seatToken) else { return nil }
        var parts = ["\(host):\(port)", table, seat]
        if let relayToken {
            guard let relay = Base32.text(ofHex: relayToken) else { return nil }
            parts.append(relay)
        } else {
            parts.append("-")
        }
        if let away {
            guard away.via == Self.ourRelay, let peer = Base32.text(ofHex: away.peer), let pass = Base32.text(ofHex: away.pass)
            else { return nil }
            parts += [peer, pass]
        }
        return Self.head + parts.joined(separator: "/").uppercased()
    }

    /// The long link that `code` stands for; nil when it is no such code.
    static func text(ofCode code: String) -> String? {
        guard code.uppercased().hasPrefix(head) else { return nil }
        let parts = code.dropFirst(head.count).split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4 || parts.count == 6 else { return nil }
        let place = parts[0].lowercased().split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard place.count == 2, let seat = Base32.hex(of: parts[2]) else { return nil }
        var items = [("host", place[0]), ("port", place[1]), ("token", seat), ("table", parts[1].lowercased())]
        if parts[3] != "-" {
            guard let relay = Base32.hex(of: parts[3]) else { return nil }
            items.append(("relay", relay))
        }
        if parts.count == 6 {
            guard let peer = Base32.hex(of: parts[4]), let pass = Base32.hex(of: parts[5]) else { return nil }
            items += [("peer", peer), ("via", ourRelay), ("pass", pass)]
        }
        var long = URLComponents()
        long.scheme = "fineprint"
        long.host = "table"
        long.queryItems = items.map { URLQueryItem(name: $0, value: $1) }
        return long.string
    }
}

/// RFC 4648's Base32 without its padding, to and from the lowercase hex a table's tokens are written in.
private enum Base32 {
    private static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")

    static func text(ofHex hex: String) -> String? {
        let digits = hex.compactMap(\.hexDigitValue)
        guard digits.count == hex.count, !digits.isEmpty, digits.count.isMultiple(of: 2) else { return nil }
        return String(regroup(digits, from: 4, to: 5, rest: true).map { letters[$0] })
    }

    static func hex(of text: String) -> String? {
        let values = text.uppercased().compactMap { letters.firstIndex(of: $0) }
        guard values.count == text.count, !values.isEmpty else { return nil }
        return regroup(values, from: 5, to: 8, rest: false).map { byte in
            (byte < 16 ? "0" : "") + String(byte, radix: 16)
        }.joined()
    }

    /// The same bits in groups of another size; `rest` keeps a last short group, filled with zeros.
    private static func regroup(_ groups: [Int], from: Int, to: Int, rest: Bool) -> [Int] {
        var (held, bits, made) = (0, 0, [Int]())
        for group in groups {
            held = held << from | group
            bits += from
            while bits >= to {
                bits -= to
                made.append(held >> bits)
                held &= 1 << bits - 1
            }
        }
        if rest, bits > 0 { made.append(held << (to - bits)) }
        return made
    }
}
