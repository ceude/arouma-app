import Foundation

/// Walks once through an XML text and reports tags and characters. No external parts, no own entities, so nothing can be blown up.
struct XMLScanner {
    enum Event { case open(String, [String: String]), close(String), text(String) }
    private let b: [UInt8]
    private var i = 0, pending: String?
    init(_ bytes: [UInt8]) { b = bytes; if b.starts(with: [0xEF, 0xBB, 0xBF]) { i = 3 } }

    private static func local(_ s: ArraySlice<UInt8>) -> String { String(decoding: s.lastIndex(of: 0x3A).map { s[($0 + 1)...] } ?? s, as: UTF8.self) }
    private func find(_ s: StaticString, _ from: Int) -> Int? {
        let n = s.utf8CodeUnitCount, p = s.utf8Start
        var k = from
        while k + n <= b.count { var j = 0; while j < n, b[k + j] == p[j] { j += 1 }; if j == n { return k }; k += 1 }
        return nil
    }
    private static func isBlank(_ c: UInt8) -> Bool { c == 32 || c == 9 || c == 10 || c == 13 }

    static func decode(_ s: ArraySlice<UInt8>) -> String {
        guard s.contains(0x26) else { return String(decoding: s, as: UTF8.self) }
        var o: [UInt8] = [], i = s.startIndex
        while i < s.endIndex {
            if s[i] == 0x26, let e = s[i..<min(i + 12, s.endIndex)].firstIndex(of: 0x3B) {
                let n = String(decoding: s[(i + 1)..<e], as: UTF8.self); var c: Unicode.Scalar?
                switch n {
                case "amp": c = "&"; case "lt": c = "<"; case "gt": c = ">"; case "quot": c = "\""; case "apos": c = "'"
                default: if n.hasPrefix("#x") || n.hasPrefix("#X") { c = UInt32(n.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init) } else if n.hasPrefix("#") { c = UInt32(n.dropFirst()).flatMap(Unicode.Scalar.init) }
                }
                if let c = c { o += Array(String(Character(c)).utf8); i = e + 1; continue }
            }
            o.append(s[i]); i += 1
        }
        return String(decoding: o, as: UTF8.self)
    }

    mutating func next() -> Event? {
        if let p = pending { pending = nil; return .close(p) }
        while i < b.count {
            if b[i] != 0x3C { let s = i; while i < b.count, b[i] != 0x3C { i += 1 }; return .text(XMLScanner.decode(b[s..<i])) }
            guard i + 1 < b.count else { return nil }
            if b[i + 1] == 0x21 {
                if b.count - i > 9, b[(i + 2)..<(i + 9)].elementsEqual("[CDATA[".utf8) { let s = i + 9, e = find("]]>", s) ?? b.count; i = min(e + 3, b.count); return .text(String(decoding: b[s..<e], as: UTF8.self)) }
                if b.count - i > 4, b[i + 2] == 0x2D, b[i + 3] == 0x2D { i = min((find("-->", i + 4) ?? b.count) + 3, b.count); continue }
                // a document type may hold declarations in brackets: skipped as a whole
                var depth = 0; while i < b.count { if b[i] == 0x5B { depth += 1 } else if b[i] == 0x5D { depth -= 1 } else if b[i] == 0x3E, depth <= 0 { break }; i += 1 }; i += 1; continue
            }
            if b[i + 1] == 0x3F { i = min((find("?>", i + 2) ?? b.count) + 2, b.count); continue }
            // the end of the tag, not inside quotes
            var e = i + 1, quote: UInt8 = 0
            while e < b.count { if quote != 0 { if b[e] == quote { quote = 0 } } else if b[e] == 0x22 || b[e] == 0x27 { quote = b[e] } else if b[e] == 0x3E { break }; e += 1 }
            guard e < b.count else { i = b.count; return nil }
            var tag = b[(i + 1)..<e]; i = e + 1
            if tag.first == 0x2F { return .close(XMLScanner.local(tag.dropFirst().prefix { !XMLScanner.isBlank($0) })) }
            let alone = tag.last == 0x2F; if alone { tag.removeLast() }
            let raw = tag.prefix { !XMLScanner.isBlank($0) }, name = XMLScanner.local(raw)
            var a: [String: String] = [:], k = raw.endIndex
            while k < tag.endIndex, a.count < 64 {
                while k < tag.endIndex, XMLScanner.isBlank(tag[k]) { k += 1 }
                let s = k; while k < tag.endIndex, tag[k] != 0x3D, !XMLScanner.isBlank(tag[k]) { k += 1 }
                let key = tag[s..<k]; while k < tag.endIndex, XMLScanner.isBlank(tag[k]) || tag[k] == 0x3D { k += 1 }
                guard k < tag.endIndex, tag[k] == 0x22 || tag[k] == 0x27, !key.isEmpty else { break }
                let q = tag[k], v = k + 1; k = v; while k < tag.endIndex, tag[k] != q { k += 1 }
                a[XMLScanner.local(key)] = XMLScanner.decode(tag[v..<k]); k = min(k + 1, tag.endIndex)
            }
            if alone { pending = name }
            return .open(name, a)
        }
        return nil
    }
}
