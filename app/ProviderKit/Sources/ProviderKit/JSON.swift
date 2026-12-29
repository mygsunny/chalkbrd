import Foundation

/// Untyped JSON. The protocol grows with every Codex release, so messages are read field by field and unknown content is ignored.
enum JSON: Sendable, Equatable {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])
    /// Already encoded JSON, written out unchanged. Never produced by parsing.
    case raw(Data)

    init?(parsing data: Data) {
        guard let value = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) else { return nil }
        self.init(foundation: value)
    }

    private init(foundation value: Any) {
        switch value {
        case let s as String: self = .string(s)
        case let n as NSNumber: self = CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
        case let a as [Any]: self = .array(a.map(JSON.init(foundation:)))
        case let o as [String: Any]: self = .object(o.mapValues(JSON.init(foundation:)))
        default: self = .null
        }
    }

    subscript(key: String) -> JSON? {
        guard case .object(let o) = self, let v = o[key], v != .null else { return nil }
        return v
    }
    var string: String? { if case .string(let s) = self { s } else { nil } }
    var bool: Bool? { if case .bool(let b) = self { b } else { nil } }
    var double: Double? { if case .number(let n) = self { n } else { nil } }
    var int: Int? { double.flatMap { Int(exactly: $0.rounded()) } }
    var array: [JSON]? { if case .array(let a) = self { a } else { nil } }
    var object: [String: JSON]? { if case .object(let o) = self { o } else { nil } }

    /// One line without raw line breaks, as the line-delimited transport needs.
    var line: Data {
        var out = Data()
        write(to: &out)
        return out
    }

    private func write(to out: inout Data) {
        switch self {
        case .null: out += "null".utf8
        case .bool(let b): out += (b ? "true" : "false").utf8
        case .number(let n): out += (Int(exactly: n).map(String.init) ?? String(n)).utf8
        case .string(let s): Self.write(s, to: &out)
        case .array(let items):
            out += "[".utf8
            for (i, v) in items.enumerated() {
                if i > 0 { out += ",".utf8 }
                v.write(to: &out)
            }
            out += "]".utf8
        case .object(let fields):
            out += "{".utf8
            for (i, (k, v)) in fields.sorted(by: { $0.key < $1.key }).enumerated() {
                if i > 0 { out += ",".utf8 }
                Self.write(k, to: &out)
                out += ":".utf8
                v.write(to: &out)
            }
            out += "}".utf8
        // JSON strings cannot hold raw line breaks, so any here are formatting between tokens.
        case .raw(let data): out += data.map { $0 == 0x0A || $0 == 0x0D ? 0x20 : $0 }
        }
    }

    private static func write(_ s: String, to out: inout Data) {
        out += "\"".utf8
        for byte in s.utf8 {
            switch byte {
            case 0x22: out += "\\\"".utf8
            case 0x5C: out += "\\\\".utf8
            case 0x0A: out += "\\n".utf8
            case 0x00..<0x20: out += String(format: "\\u%04x", byte).utf8
            default: out.append(byte)
            }
        }
        out += "\"".utf8
    }
}

extension JSON: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral, ExpressibleByArrayLiteral,
    ExpressibleByDictionaryLiteral, ExpressibleByNilLiteral {
    init(stringLiteral value: String) { self = .string(value) }
    init(booleanLiteral value: Bool) { self = .bool(value) }
    init(integerLiteral value: Int) { self = .number(Double(value)) }
    init(arrayLiteral elements: JSON...) { self = .array(elements) }
    init(dictionaryLiteral elements: (String, JSON)...) { self = .object(Dictionary(elements) { $1 }) }
    init(nilLiteral: ()) { self = .null }
}
