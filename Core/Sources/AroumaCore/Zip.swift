import Foundation

/// Reads the few things of a zip archive that Excel files need. Made for files from strangers: every length is checked, nothing grows beyond a limit.
struct Zip {
    static let maxEntries = 4096, maxEntry = 96 << 20, maxTotal = 192 << 20
    struct Entry { let name: String, method: Int, packed: Int, size: Int, offset: Int, locked: Bool }
    private let d: [UInt8]
    let entries: [String: Entry]

    init(_ data: Data) throws {
        d = [UInt8](data); var e: [String: Entry] = [:]
        // the directory stands at the end, before a comment of at most 64 KB
        guard d.count >= 22 else { throw FileProblem.damaged }
        var p = d.count - 22; let stop = max(0, d.count - 22 - 65535)
        while p >= stop, !(d[p] == 0x50 && d[p + 1] == 0x4B && d[p + 2] == 5 && d[p + 3] == 6) { p -= 1 }
        guard p >= stop else { throw FileProblem.damaged }
        let n = Zip.u16(d, p + 10); var at = Zip.u32(d, p + 16), total = 0
        guard n <= Zip.maxEntries else { throw FileProblem.tooBig }
        for _ in 0..<n {
            guard at >= 0, at + 46 <= d.count, Zip.u32(d, at) == 0x02014b50 else { throw FileProblem.damaged }
            let flags = Zip.u16(d, at + 8), nl = Zip.u16(d, at + 28), xl = Zip.u16(d, at + 30), cl = Zip.u16(d, at + 32)
            guard at + 46 + nl <= d.count else { throw FileProblem.damaged }
            let name = String(decoding: d[(at + 46)..<(at + 46 + nl)], as: UTF8.self).replacingOccurrences(of: "\\", with: "/")
            let x = Entry(name: name, method: Zip.u16(d, at + 10), packed: Zip.u32(d, at + 20), size: Zip.u32(d, at + 24), offset: Zip.u32(d, at + 42), locked: flags & 1 != 0)
            total += min(x.size, Zip.maxEntry)
            e[name.lowercased()] = x; at += 46 + nl + xl + cl
        }
        guard total <= Zip.maxTotal else { throw FileProblem.tooBig }
        entries = e
    }
    fileprivate static func u16(_ d: [UInt8], _ p: Int) -> Int { Int(d[p]) | Int(d[p + 1]) << 8 }
    fileprivate static func u32(_ d: [UInt8], _ p: Int) -> Int { u16(d, p) | u16(d, p + 2) << 16 }

    /// Contents of one file, nil when it is not in the archive.
    func file(_ name: String) throws -> [UInt8]? {
        guard let e = entries[name.lowercased()] else { return nil }
        if e.locked { throw FileProblem.locked }
        guard e.size <= Zip.maxEntry else { throw FileProblem.tooBig }
        guard e.offset + 30 <= d.count, Zip.u32(d, e.offset) == 0x04034b50 else { throw FileProblem.damaged }
        let s = e.offset + 30 + Zip.u16(d, e.offset + 26) + Zip.u16(d, e.offset + 28)
        guard s <= d.count, e.packed <= d.count - s else { throw FileProblem.damaged }
        let part = d[s..<(s + e.packed)]
        switch e.method {
        case 0: return Array(part)
        case 8: return try Inflate.run(part, limit: Zip.maxEntry, hint: e.size)
        default: throw FileProblem.damaged
        }
    }
}

/// Unpacks deflated data (RFC 1951).
struct Inflate {
    private struct Huffman {
        private(set) var count = [Int](repeating: 0, count: 16), symbol: [Int] = []
        /// Nil when the lengths do not describe a usable code.
        init?(_ lengths: ArraySlice<Int>) {
            for l in lengths { count[l] += 1 }
            var left = 1
            for l in 1..<16 { left = left * 2 - count[l]; if left < 0 { return nil } }
            var next = [Int](repeating: 0, count: 17); for l in 1..<16 { next[l + 1] = next[l] + count[l] }
            symbol = [Int](repeating: 0, count: lengths.count)
            for (i, l) in lengths.enumerated() where l != 0 { symbol[next[l]] = i; next[l] += 1 }
            count[0] = 0
        }
    }
    private static let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    private static let lengthMore = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    private static let farBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    private static let farMore = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    private static let fixed: (Huffman, Huffman) = {
        let l = [Int](repeating: 8, count: 144) + [Int](repeating: 9, count: 112) + [Int](repeating: 7, count: 24) + [Int](repeating: 8, count: 8)
        return (Huffman(l[...])!, Huffman([Int](repeating: 5, count: 30)[...])!)
    }()

    static func run(_ src: ArraySlice<UInt8>, limit: Int, hint: Int = 0) throws -> [UInt8] {
        try src.withUnsafeBufferPointer { p in
            var out: [UInt8] = []; out.reserveCapacity(min(max(hint, 0), 16 << 20))
            var pos = 0, bits = 0, have = 0
            func need(_ n: Int) throws -> Int {
                while have < n { guard pos < p.count else { throw FileProblem.damaged }; bits |= Int(p[pos]) << have; pos += 1; have += 8 }
                let v = bits & ((1 << n) - 1); bits >>= n; have -= n; return v
            }
            func symbol(_ h: Huffman) throws -> Int {
                var code = 0, first = 0, index = 0
                for l in 1..<16 {
                    if have == 0 { guard pos < p.count else { throw FileProblem.damaged }; bits = Int(p[pos]); pos += 1; have = 8 }
                    code |= bits & 1; bits >>= 1; have -= 1
                    let c = h.count[l]
                    if code - c < first { return h.symbol[index + code - first] }
                    index += c; first = (first + c) << 1; code <<= 1
                }
                throw FileProblem.damaged
            }
            var last = false
            while !last {
                last = try need(1) == 1
                let (lit, far): (Huffman, Huffman)
                switch try need(2) {
                case 0:
                    bits = 0; have = 0
                    guard pos + 4 <= p.count else { throw FileProblem.damaged }
                    let n = Int(p[pos]) | Int(p[pos + 1]) << 8, m = Int(p[pos + 2]) | Int(p[pos + 3]) << 8; pos += 4
                    guard n == ~m & 0xFFFF, pos + n <= p.count else { throw FileProblem.damaged }
                    guard out.count + n <= limit else { throw FileProblem.tooBig }
                    out.append(contentsOf: p[pos..<(pos + n)]); pos += n; continue
                case 1: (lit, far) = fixed
                case 2:
                    let nl = try need(5) + 257, nd = try need(5) + 1, nc = try need(4) + 4
                    guard nl <= 286, nd <= 30 else { throw FileProblem.damaged }
                    var l = [Int](repeating: 0, count: 320)
                    for i in 0..<nc { l[[16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15][i]] = try need(3) }
                    guard let hc = Huffman(l[0..<19]) else { throw FileProblem.damaged }
                    l = [Int](repeating: 0, count: 320); var i = 0
                    while i < nl + nd {
                        let s = try symbol(hc)
                        if s < 16 { l[i] = s; i += 1; continue }
                        guard s != 16 || i > 0 else { throw FileProblem.damaged }
                        let v = s == 16 ? l[i - 1] : 0, n = s == 16 ? 3 + (try need(2)) : s == 17 ? 3 + (try need(3)) : 11 + (try need(7))
                        guard i + n <= nl + nd else { throw FileProblem.damaged }
                        for _ in 0..<n { l[i] = v; i += 1 }
                    }
                    guard l[256] != 0, let a = Huffman(l[0..<nl]), let b = Huffman(l[nl..<(nl + nd)]) else { throw FileProblem.damaged }
                    (lit, far) = (a, b)
                default: throw FileProblem.damaged
                }
                while true {
                    let s = try symbol(lit)
                    if s < 256 { guard out.count < limit else { throw FileProblem.tooBig }; out.append(UInt8(s)); continue }
                    if s == 256 { break }
                    guard s < 286 else { throw FileProblem.damaged }
                    let n = lengthBase[s - 257] + (try need(lengthMore[s - 257])), f = try symbol(far)
                    guard f < 30 else { throw FileProblem.damaged }
                    let back = farBase[f] + (try need(farMore[f]))
                    guard back <= out.count else { throw FileProblem.damaged }
                    guard out.count + n <= limit else { throw FileProblem.tooBig }
                    let from = out.count - back
                    for k in 0..<n { out.append(out[from + k]) }
                }
            }
            return out
        }
    }
}

/// Writes a zip archive without packing.
struct ZipWriter {
    private var body: [UInt8] = [], directory: [UInt8] = [], count = 0
    private static let table: [UInt32] = (0..<256).map { i in (0..<8).reduce(UInt32(i)) { c, _ in c & 1 != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1 } }
    static func crc(_ d: [UInt8]) -> UInt32 { ~d.reduce(~UInt32(0)) { table[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) } }
    private static func le(_ v: Int, _ n: Int) -> [UInt8] { (0..<n).map { UInt8(truncatingIfNeeded: v >> ($0 * 8)) } }

    mutating func add(_ name: String, _ text: String) {
        let d = Array(text.utf8), n = Array(name.utf8), at = body.count
        // version, flag "names are UTF-8", stored, 1 January 2024
        let common = ZipWriter.le(20, 2) + ZipWriter.le(0x0800, 2) + ZipWriter.le(0, 2) + ZipWriter.le(0, 2) + ZipWriter.le((2024 - 1980) << 9 | 1 << 5 | 1, 2) + ZipWriter.le(Int(ZipWriter.crc(d)), 4) + ZipWriter.le(d.count, 4) + ZipWriter.le(d.count, 4) + ZipWriter.le(n.count, 2) + ZipWriter.le(0, 2)
        body += ZipWriter.le(0x04034b50, 4) + common + n + d
        directory += ZipWriter.le(0x02014b50, 4) + ZipWriter.le(20, 2) + common + [UInt8](repeating: 0, count: 10) + ZipWriter.le(at, 4) + n
        count += 1
    }
    func data() -> Data { Data(body + directory + ZipWriter.le(0x06054b50, 4) + ZipWriter.le(0, 4) + ZipWriter.le(count, 2) + ZipWriter.le(count, 2) + ZipWriter.le(directory.count, 4) + ZipWriter.le(body.count, 4) + ZipWriter.le(0, 2)) }
}
