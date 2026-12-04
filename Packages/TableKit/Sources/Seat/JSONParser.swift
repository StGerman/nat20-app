import Foundation

/// A JSON reader that keeps every value as `JSONValue` in one pass: `JSONDecoder` reaching a value of
/// unknown type has to try each type and throw on each miss, which costs a replay of a long run
/// seconds (system design N4).
struct JSONParser {
    struct Broken: Error, CustomStringConvertible {
        let at: Int
        let why: String
        var description: String { "JSON at byte \(at): \(why)" }
    }

    private let bytes: [UInt8]
    private var at = 0

    static func parse(_ data: Data) throws -> JSONValue {
        var parser = JSONParser(bytes: Array(data))
        let value = try parser.value()
        parser.space()
        guard parser.at == parser.bytes.count else { throw Broken(at: parser.at, why: "more after the value") }
        return value
    }

    private init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    private mutating func space() {
        while at < bytes.count, [0x20, 0x0A, 0x0D, 0x09].contains(bytes[at]) { at += 1 }
    }

    private mutating func value() throws -> JSONValue {
        space()
        guard at < bytes.count else { throw Broken(at: at, why: "no value") }
        switch bytes[at] {
        case UInt8(ascii: "{"): return try object()
        case UInt8(ascii: "["): return try array()
        case UInt8(ascii: "\""): return .string(try string())
        case UInt8(ascii: "t"): return try word("true", .bool(true))
        case UInt8(ascii: "f"): return try word("false", .bool(false))
        case UInt8(ascii: "n"): return try word("null", .null)
        default: return try number()
        }
    }

    private mutating func word(_ text: String, _ value: JSONValue) throws -> JSONValue {
        let want = Array(text.utf8)
        guard bytes[at...].starts(with: want) else { throw Broken(at: at, why: "not \(text)") }
        at += want.count
        return value
    }

    private mutating func object() throws -> JSONValue {
        at += 1
        var fields: [String: JSONValue] = [:]
        space()
        if at < bytes.count, bytes[at] == UInt8(ascii: "}") {
            at += 1
            return .object(fields)
        }
        while true {
            space()
            guard at < bytes.count, bytes[at] == UInt8(ascii: "\"") else { throw Broken(at: at, why: "a key") }
            let key = try string()
            try expect(":")
            fields[key] = try value()
            space()
            if try ended("}") { return .object(fields) }
        }
    }

    private mutating func array() throws -> JSONValue {
        at += 1
        var items: [JSONValue] = []
        space()
        if at < bytes.count, bytes[at] == UInt8(ascii: "]") {
            at += 1
            return .array(items)
        }
        while true {
            items.append(try value())
            space()
            if try ended("]") { return .array(items) }
        }
    }

    /// A `,` goes on to the next item; `close` ends the list.
    private mutating func ended(_ close: Unicode.Scalar) throws -> Bool {
        guard at < bytes.count else { throw Broken(at: at, why: "unclosed") }
        let byte = bytes[at]
        at += 1
        if byte == UInt8(ascii: close) { return true }
        guard byte == UInt8(ascii: ",") else { throw Broken(at: at - 1, why: "a comma or \(close)") }
        return false
    }

    private mutating func expect(_ char: Unicode.Scalar) throws {
        space()
        guard at < bytes.count, bytes[at] == UInt8(ascii: char) else { throw Broken(at: at, why: "\(char)") }
        at += 1
    }

    private mutating func number() throws -> JSONValue {
        let start = at
        let allowed = Set("+-0123456789.eE".utf8)
        while at < bytes.count, allowed.contains(bytes[at]) { at += 1 }
        guard let text = String(bytes: bytes[start..<at], encoding: .utf8), let value = Double(text) else {
            throw Broken(at: start, why: "a number")
        }
        return .number(value)
    }

    private mutating func string() throws -> String {
        at += 1
        var out: [UInt8] = []
        while at < bytes.count {
            let byte = bytes[at]
            at += 1
            switch byte {
            case UInt8(ascii: "\""):
                guard let text = String(bytes: out, encoding: .utf8) else { throw Broken(at: at, why: "UTF-8") }
                return text
            case UInt8(ascii: "\\"): out += try escaped()
            default: out.append(byte)
            }
        }
        throw Broken(at: at, why: "unclosed string")
    }

    private mutating func escaped() throws -> [UInt8] {
        guard at < bytes.count else { throw Broken(at: at, why: "an escape") }
        let byte = bytes[at]
        at += 1
        let simple: [UInt8: UInt8] = [0x22: 0x22, 0x5C: 0x5C, 0x2F: 0x2F, 0x62: 0x08, 0x66: 0x0C, 0x6E: 0x0A, 0x72: 0x0D, 0x74: 0x09]
        if let plain = simple[byte] { return [plain] }
        guard byte == UInt8(ascii: "u") else { throw Broken(at: at - 1, why: "an escape") }
        var unit = try hex()
        if (0xD800..<0xDC00).contains(unit), bytes[at...].starts(with: Array("\\u".utf8)) {
            at += 2
            let low = try hex()
            unit = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
        }
        return Array(String(Unicode.Scalar(unit) ?? "\u{FFFD}").utf8)
    }

    private mutating func hex() throws -> UInt32 {
        guard at + 4 <= bytes.count, let digits = String(bytes: bytes[at..<at + 4], encoding: .utf8),
            let unit = UInt32(digits, radix: 16)
        else {
            throw Broken(at: at, why: "four hex digits")
        }
        at += 4
        return unit
    }
}

extension JSONValue {
    /// Reads one JSON value from `data` in one pass.
    public init(parsing data: Data) throws {
        self = try JSONParser.parse(data)
    }
}
