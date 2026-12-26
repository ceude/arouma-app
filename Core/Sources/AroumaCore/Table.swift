import Foundation

/// The cells of a list, whatever kind of file they came from.
public struct Table: Sendable {
    public static let maxBytes = 40 << 20, maxRows = 60_000, maxColumns = 80, maxCells = 1_500_000, maxCell = 2_000
    public typealias Row = (line: Int, cells: [String])
    /// One sheet of a workbook; any other file is one sheet without a name.
    public struct Sheet: Sendable { public let name: String; public let hidden: Bool; public var rows: [Row] }
    /// All sheets that hold something, the visible ones first.
    public private(set) var sheets: [Sheet] = []
    /// Rows and cells of all sheets as text. Every row has its number in the file; `place` tells the sheet, too.
    public var rows: [Row] { sheets.flatMap(\.rows) }

    init(rows: [[String]]) { self.init(sheets: [("", rows)]) }
    init(sheets: [(String, [[String]])]) { for (k, s) in sheets.enumerated() { self.sheets.append(Sheet(name: s.0, hidden: false, rows: s.1.enumerated().map { (k * Table.step + $0 + 1, $1) })) } }

    /// Rows cut out of a text, with the numbers of their lines.
    init(_ rows: [(line: Int, cells: [String])]) { sheets = [Sheet(name: "", hidden: false, rows: rows)] }

    /// The rows of the second sheet are numbered from one step on, those of the third from two steps on.
    static let step = 10_000_000
    /// «السطر 41», «الورقة 2، السطر 41»
    static func place(line n: Int, table: Bool) -> Text3 {
        let s = n / step, r = n % step
        let t = Text3(ar: "السطر \(r)", tr: "\(r). satır", en: (table ? "Row" : "Line") + " \(r)")
        return s == 0 ? t : Text3(ar: "الورقة \(s + 1)، " + t.ar, tr: "\(s + 1). sayfa, " + t.tr, en: "Sheet \(s + 1), " + t.en.lowercased())
    }

    /// Reads .xlsx, .csv, .tsv or plain text. The contents decide, not the name.
    /// - Parameter sheet: name of a sheet; without it all of them are read.
    public init(data: Data, name: String, sheet: String? = nil) throws {
        guard data.count <= Table.maxBytes else { throw FileProblem.tooBig }
        guard !data.isEmpty else { throw FileProblem.empty }
        let h = [UInt8](data.prefix(8))
        if h.starts(with: [0x50, 0x4B]) { try readWorkbook(data, wanted: sheet) }
        else if h.starts(with: [0xD0, 0xCF, 0x11, 0xE0]) { throw Table.isLockedWorkbook(data) ? FileProblem.locked : FileProblem.oldExcel }
        else if h.starts(with: [0x25, 0x50, 0x44, 0x46]) || h.starts(with: [0xFF, 0xD8, 0xFF]) || h.starts(with: [0x89, 0x50, 0x4E, 0x47]) || h.starts(with: [0x7B, 0x5C]) { throw FileProblem.unknownKind }
        else { sheets = [Sheet(name: "", hidden: false, rows: Table.separated(try Table.text(data)))] }
        for (k, s) in sheets.enumerated() { sheets[k].rows = s.rows.map { r in var c = r.cells; while c.last?.isEmpty == true { c.removeLast() }; return (k * Table.step + r.line, c) } }
        guard rows.contains(where: { $0.cells.contains(where: Letters.hasLetter) }) else { throw FileProblem.empty }
    }
    /// A workbook with a password is packed in the old container and has a stream with this name.
    private static func isLockedWorkbook(_ d: Data) -> Bool { d.range(of: Data("EncryptedPackage".utf16.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] })) != nil }

    /// The lines of a cell stay apart: names below each other are several people.
    static func clean(_ s: String) -> String { let t = String(s.prefix(maxCell)); return t.contains(where: \.isNewline) ? t.split(whereSeparator: \.isNewline).map { Letters.clean(String($0)) }.filter { !$0.isEmpty }.joined(separator: "\n") : Letters.clean(t) }

    // MARK: separated values
    /// Text of a file in UTF-8, UTF-16, Windows-1254 (Turkish) or Windows-1256 (Arabic).
    static func text(_ d: Data) throws -> String {
        let b = [UInt8](d)
        if b.starts(with: [0xEF, 0xBB, 0xBF]) { return String(decoding: b[3...], as: UTF8.self) }
        if b.starts(with: [0xFF, 0xFE]) { return utf16(b[2...], big: false) }
        if b.starts(with: [0xFE, 0xFF]) { return utf16(b[2...], big: true) }
        let head = b.prefix(4000)
        var even = 0, odd = 0; for (i, x) in head.enumerated() where x == 0 || x == 6 { if i % 2 == 0 { even += 1 } else { odd += 1 } }      // 0: Latin, 6: Arabic block
        if head.count > 3, head.contains(0) { if odd * 10 > head.count * 3, odd > even { return utf16(b[...], big: false) }; if even * 10 > head.count * 3 { return utf16(b[...], big: true) }; throw FileProblem.unknownKind }
        if let s = String(bytes: b, encoding: .utf8) { return s }
        // letters above 127: nearly all letters in an Arabic text, only a few in a Turkish one
        let high = b.filter { $0 >= 0xC0 }.count, low = b.filter { ($0 | 32) >= 97 && ($0 | 32) <= 122 }.count
        let page = high > low ? CodePages.arabic1256 : CodePages.turkish1254
        var u = String.UnicodeScalarView(); for x in b { u.append(x < 128 ? Unicode.Scalar(x) : Unicode.Scalar(page[Int(x) - 128]) ?? " ") }
        return String(u)
    }
    private static func utf16(_ b: ArraySlice<UInt8>, big: Bool) -> String {
        var u: [UInt16] = []; u.reserveCapacity(b.count / 2); var i = b.startIndex
        while i + 1 < b.endIndex { u.append(big ? UInt16(b[i]) << 8 | UInt16(b[i + 1]) : UInt16(b[i + 1]) << 8 | UInt16(b[i])); i += 2 }
        return String(decoding: u, as: UTF16.self)
    }

    static func separated(_ s: String) -> [(line: Int, cells: [String])] {
        var text = Array(s.unicodeScalars), sign: Unicode.Scalar?
        // Excel sometimes writes the separator into the first line
        if s.lowercased().hasPrefix("sep="), text.count > 5 { sign = text[4]; let e = text.firstIndex { $0 == "\n" || $0 == "\r" } ?? text.count; text.removeSubrange(0..<e) }
        let sep = sign ?? separator(text)
        var rows: [(Int, [String])] = [], row: [String] = [], cell = String.UnicodeScalarView(), quoted = false, i = 0, line = sign == nil ? 1 : 1, start = line, size = 0, cells = 0
        func endCell() { row.append(clean(String(cell))); cell = String.UnicodeScalarView(); size = 0; cells += 1 }
        func endRow() { endCell(); if row.contains(where: { !$0.isEmpty }) { rows.append((start, Array(row.prefix(maxColumns)))) }; row = []; start = line }
        while i < text.count, rows.count < maxRows, cells < maxCells {
            let c = text[i]
            if quoted {
                if c == "\"" { if i + 1 < text.count, text[i + 1] == "\"" { cell.append(c); i += 1 } else { quoted = false } }
                else { if c == "\n" { line += 1 }; if size < maxCell { cell.append(c); size += 1 } }
            // a single sign in its cell is a ditto mark («كما فوق») and opens nothing
            } else if c == "\"", cell.allSatisfy({ $0 == " " }), sep != nil, i + 1 < text.count, text[i + 1] != sep, text[i + 1] != "\n", text[i + 1] != "\r" { quoted = true; cell = String.UnicodeScalarView() }
            else if c == sep { endCell() }
            else if c == "\n" || c == "\r" { if c == "\r", i + 1 < text.count, text[i + 1] == "\n" { i += 1 }; line += 1; endRow() }
            else if size < maxCell { cell.append(c); size += 1 }
            i += 1
        }
        if !cell.isEmpty || !row.isEmpty { endRow() }
        return rows
    }
    /// The text of a file that is a message or an outline and not a table; nil for everything else.
    static func message(_ d: Data, name: String) throws -> String? {
        guard d.count <= maxBytes else { throw FileProblem.tooBig }
        let kind = (name as NSString).pathExtension.lowercased()
        guard !["xlsx", "xlsm", "xltx", "xls", "csv", "tsv", "tab"].contains(kind), !d.starts(with: [0x50, 0x4B]), !d.starts(with: [0xD0, 0xCF]), !d.starts(with: Array("%PDF".utf8)) else { return nil }
        let t = try text(d); let lines = t.split(whereSeparator: \.isNewline).prefix(200).filter { Letters.hasLetter(String($0)) }
        // cells behind the first letters of most lines: a table that was saved as text
        let cells = lines.filter { l in guard let a = l.firstIndex(where: \.isLetter) else { return false }; return l[a...].contains { $0 == "\t" || $0 == ";" || $0 == "|" } }.count
        return cells * 2 > lines.count ? nil : t
    }
    /// The sign that cuts most of the first lines into the same number of cells.
    private static func separator(_ t: [Unicode.Scalar]) -> Unicode.Scalar? {
        let signs: [Unicode.Scalar] = ["\t", ";", ",", "|", "\u{061B}", "\u{060C}"]
        var counts = [[Int]](repeating: [], count: signs.count), now = [Int](repeating: 0, count: signs.count), quoted = false, lines = 0, any = false
        for c in t.prefix(200_000) {
            if c == "\"" { quoted.toggle() }
            if !quoted, c == "\n" || c == "\r" { if any { for k in signs.indices { counts[k].append(now[k]) }; lines += 1; if lines >= 60 { break } }; now = now.map { _ in 0 }; any = false; continue }
            any = true; if !quoted, let k = signs.firstIndex(of: c) { now[k] += 1 }
        }
        if any { for k in signs.indices { counts[k].append(now[k]) } }
        var best: (Double, Int)?
        for k in signs.indices {
            let n = counts[k].filter { $0 > 0 }; if n.isEmpty { continue }
            let common = Dictionary(grouping: n) { $0 }.values.map(\.count).max()!
            let score = Double(n.count) / Double(counts[k].count) + Double(common) / Double(counts[k].count) + (k < 2 ? 0.1 : 0)
            if best == nil || score > best!.0 { best = (score, k) }
        }
        return best.map { signs[$0.1] }
    }

    // MARK: Excel
    private mutating func readWorkbook(_ data: Data, wanted: String?) throws {
        let z = try Zip(data)
        guard z.entries.keys.contains(where: { $0.hasSuffix("workbook.xml") }) else { throw z.entries.keys.contains("content.xml") || z.entries.keys.contains("word/document.xml") ? FileProblem.unknownKind : FileProblem.damaged }
        let base = z.entries.keys.first { $0.hasSuffix("workbook.xml") }!, dir = String(base.dropLast("workbook.xml".count))
        var links: [String: String] = [:], list: [(name: String, file: String, hidden: Bool)] = [], old1904 = false
        if let r = try z.file(dir + "_rels/workbook.xml.rels") { var x = XMLScanner(r); while let e = x.next() { if case .open("Relationship", let a) = e, let id = a["Id"], let t = a["Target"] { links[id] = t.hasPrefix("/") ? String(t.dropFirst()) : dir + t } } }
        var x = XMLScanner(try z.file(base) ?? [])
        while let e = x.next() {
            if case .open("workbookPr", let a) = e { old1904 = ["1", "true"].contains(a["date1904"] ?? "") }
            if case .open("sheet", let a) = e, let n = a["name"], let f = a["id"].flatMap({ links[$0] }) { list.append((n, f, (a["state"] ?? "visible") != "visible")) }
        }
        if list.isEmpty { list = z.entries.keys.filter { $0.contains("worksheets/") && $0.hasSuffix(".xml") }.sorted().map { ($0, $0, false) } }
        let strings = try z.file(dir + "sharedStrings.xml").map(Table.strings) ?? [], dates = try z.file(dir + "styles.xml").map(Table.dateStyles) ?? []
        var total = 0
        for s in list.sorted(by: { !$0.hidden && $1.hidden }).prefix(40) {
            if let w = wanted, s.name != w { continue }
            guard let f = try z.file(s.file) else { continue }
            total += f.count; guard total <= Zip.maxTotal else { throw FileProblem.tooBig }
            let r = Table.sheet(f, strings, dates, old1904)
            if r.contains(where: { $0.cells.contains(where: Letters.hasLetter) }) { sheets.append(Sheet(name: s.name, hidden: s.hidden, rows: r)) }
        }
    }
    /// Texts that several cells share; formatted pieces are joined, reading aids for Japanese are left out.
    private static func strings(_ b: [UInt8]) -> [String] {
        var x = XMLScanner(b), o: [String] = [], now = "", inText = false, aid = 0
        while let e = x.next() {
            switch e {
            case .open("si", _): now = ""
            case .open("t", _): inText = true
            case .open("rPh", _): aid += 1
            case .close("t"): inText = false
            case .close("rPh"): aid -= 1
            case .close("si"): o.append(clean(now)); if o.count >= maxCells { return o }
            case .text(let s): if inText, aid == 0, now.utf8.count < maxCell * 4 { now += s }
            default: break
            }
        }
        return o
    }
    /// Which cell styles show a date.
    private static func dateStyles(_ b: [UInt8]) -> [Bool] {
        var x = XMLScanner(b), own: Set<Int> = [], o: [Bool] = [], inside = false
        while let e = x.next() {
            switch e {
            case .open("numFmt", let a): if let i = a["numFmtId"].flatMap(Int.init), let c = a["formatCode"] {
                var plain = "", skip: Character?
                for ch in c.lowercased() { if let q = skip { if ch == q { skip = nil }; continue }; if ch == "\"" { skip = "\"" } else if ch == "[" { skip = "]" } else { plain.append(ch) } }
                if plain.contains("y") || (plain.contains("d") && plain.contains("m")) { own.insert(i) }
            }
            case .open("cellXfs", _): inside = true
            case .close("cellXfs"): inside = false
            case .open("xf", let a): if inside { let i = a["numFmtId"].flatMap(Int.init) ?? 0; o.append((14...17).contains(i) || i == 22 || (27...36).contains(i) || (50...58).contains(i) || own.contains(i)) }
            default: break
            }
        }
        return o
    }
    /// "BC12" → column 54, row 12.
    static func place(_ s: String) -> (column: Int, row: Int)? {
        var c = 0, r = 0
        for x in s.utf8 { switch x { case 65...90: c = c * 26 + Int(x) - 64; case 97...122: c = c * 26 + Int(x) - 96; case 48...57: r = r * 10 + Int(x) - 48; case 36: break; default: return nil }; if c > 20_000 || r > 2_000_000 { return nil } }
        return c > 0 ? (c - 1, r) : nil
    }
    private static func sheet(_ b: [UInt8], _ strings: [String], _ dates: [Bool], _ old1904: Bool) -> [(line: Int, cells: [String])] {
        var x = XMLScanner(b), rows: [(line: Int, cells: [String])] = [], at: [Int: Int] = [:], row = 0, col = -1, cells: [String] = [], kind = "", style = 0, value = "", inValue = false, total = 0, aid = 0
        var merged: [(Int, Int, Int, Int)] = []
        while let e = x.next() {
            switch e {
            case .open("row", let a): row = a["r"].flatMap(Int.init) ?? row + 1; cells = []; col = -1
            case .open("c", let a): kind = a["t"] ?? ""; style = a["s"].flatMap(Int.init) ?? 0; value = ""; col = a["r"].flatMap(place)?.column ?? col + 1
            case .open("v", _), .open("t", _): inValue = true
            case .open("rPh", _): aid += 1
            case .close("rPh"): aid -= 1
            case .close("v"), .close("t"): inValue = false
            case .text(let s): if inValue, aid == 0, value.utf8.count < maxCell * 4 { value += s }
            case .close("c"):
                guard col >= 0, col < maxColumns, !value.isEmpty else { break }
                var v = value
                if kind == "s" { v = Int(value).flatMap { strings.indices.contains($0) ? strings[$0] : nil } ?? "" }
                else if kind == "e" { v = "" }
                else if kind.isEmpty || kind == "n", let n = Double(value), n.isFinite {
                    if dates.indices.contains(style), dates[style], n >= 1, n < 3_000_000 { v = day(Int(n), old1904) } else if n == n.rounded(), abs(n) < 1e15 { v = String(Int(n)) } else if value.count > 12 { v = String(n) }          // 1.1 is kept as 1.1000000000000001
                }
                v = clean(v); if v.isEmpty { break }
                while cells.count <= col { cells.append("") }
                cells[col] = v; total += 1
            case .close("row"): if cells.contains(where: { !$0.isEmpty }) { at[row] = rows.count; rows.append((row, cells)) }; if rows.count >= maxRows || total >= maxCells { return rows }
            case .open("mergeCell", let a):
                let p = (a["ref"] ?? "").split(separator: ":").compactMap { place(String($0)) }
                if p.count == 2, merged.count < 20_000 { merged.append((p[0].column, p[0].row, p[1].column, p[1].row)) }
            default: break
            }
        }
        // a father written once beside several sons
        var filled = 0
        for (c, r0, c1, r1) in merged where c == c1 && r1 > r0 && c < maxColumns {
            guard let f = at[r0], rows[f].cells.indices.contains(c), !rows[f].cells[c].isEmpty else { continue }
            let v = rows[f].cells[c]
            for r in (r0 + 1)...min(r1, r0 + 5000) { if let k = at[r], filled < 200_000 { while rows[k].cells.count <= c { rows[k].cells.append("") }; if rows[k].cells[c].isEmpty { rows[k].cells[c] = v; filled += 1 } } }
        }
        return rows
    }
    /// Excel's day number as a date.
    static func day(_ n: Int, _ old1904: Bool) -> String { let g = Hijri.gregorian(dayNumber: old1904 ? n - 24107 : n - (n < 60 ? 25568 : 25569)); return String(format: "%04d-%02d-%02d", g.year, g.month, g.day) }
}
