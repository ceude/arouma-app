import Foundation

/// A table that was copied out of a sheet, a web page or a note and pasted as text. It is read like the file it came from.
enum PastedTable {
    static func find(_ text: String) -> Table? {
        let lines = lines(text).filter { !$0.text.allSatisfy(\.isWhitespace) }
        guard lines.count > 1, lines.count < 20_000 else { return nil }
        // one column: «الاسم الثلاثي», below it nothing but names
        let title = Letters.plain(lines[0].text), words = Letters.words(title)
        if words.count > 1, TableReader.role(title) == .name, !words.contains(where: KnownNames.isKnown), lines.dropFirst().allSatisfy({ l in Letters.words(l.text).count < 9 && isName(l.text) && l.text.allSatisfy { $0.isLetter || $0 == " " || $0 == "." } }) { return Table(lines.map { (line: $0.line, cells: [Table.clean($0.text)]) }) }
        for sign in ["\t", "|", ";", ",", "   "] {
            guard lines.prefix(12).contains(where: { $0.text.contains(sign) }) else { continue }
            func cells(_ l: (line: Int, text: String)) -> (line: Int, cells: [String])? {
                if sign == "|", l.text.allSatisfy({ "|-: +=\t".contains($0) }) { return nil }          // the rule below the titles
                var c = l.text.components(separatedBy: sign).map(Table.clean)
                if sign == "|" { if c.first == "" { c.removeFirst() }; if c.last == "" { c.removeLast() } }
                if sign == "   " { c.removeAll(where: \.isEmpty) }
                return (l.line, c)
            }
            let titled = lines.prefix(6).compactMap(cells).contains(where: isTitle)
            guard titled || sign == "\t" else { continue }
            var rows = lines.compactMap(cells)
            if let t = rows.prefix(6).firstIndex(where: isTitle) {
                let width = rows[t].cells.count, below = rows[(t + 1)...]
                guard !below.isEmpty, below.filter({ $0.cells.count > 1 && $0.cells.count <= width + 1 || sign == "\t" && $0.cells.count == 1 }).count * 10 >= below.count * 8 else { continue }
                return Table(rows)
            }
            // without titles only what is surely a table: rows of names, in which somebody comes back, a cell holds several, or an empty cell means the man above
            guard let n = rows.map(\.cells.count).max(), n > 1, rows.count > 1 else { continue }
            let whole = rows; while let f = rows.first, f.cells.filter({ !$0.isEmpty }).count == 1, rows.count > 2, !f.cells.contains(where: isName) { rows.removeFirst() }          // the name of the family above it
            func column(_ k: Int) -> [String] { rows.compactMap { $0.cells.indices.contains(k) && !$0.cells[k].isEmpty ? $0.cells[k] : nil } }
            let names = (0..<n).filter { k in let c = column(k); return !c.isEmpty && c.allSatisfy { Letters.hasLetter($0) && !$0.contains(where: \.isNumber) } }
            guard names.count > 1, !rows.contains(where: { $0.cells.contains { $0.contains(where: { ":→>".contains($0) }) } }) else { continue }
            let pairs = rows.filter { r in names.filter { $0 < r.cells.count && !r.cells[$0].isEmpty }.count > 1 }.count, a = names[0], known = names.filter { let c = column($0); return c.filter(isName).count * 2 > c.count }
            func isEmpty(_ r: Table.Row) -> Bool { !r.cells.indices.contains(a) || r.cells[a].isEmpty }
            if rows.contains(where: isEmpty) || rows.contains(where: { $0.cells.contains { $0.contains(where: { ",،".contains($0) }) } }) {
                // one column per generation, or a cell with all the sons. Names below each other with nothing beside them are an outline
                if pairs > 0, known.count > 1, known.contains(a), !isEmpty(rows[0]) { return Table(whole) }; continue
            }
            guard pairs * 2 >= rows.count, rows.allSatisfy({ $0.cells.count == n || $0.cells.count == 1 && isName($0.cells[0]) && known.count > 1 }) else { continue }
            let keys = names.map { k in column(k).map { Letters.key($0) } }
            if keys.contains(where: { Set($0).count < $0.count }) || !Set(keys[0]).isDisjoint(with: keys[1]) { return Table(whole) }
        }
        return nil
    }
    private static func isName(_ s: String) -> Bool { let k = Letters.key(s); return KnownNames.isKnown(k) || k.split(separator: " ").first.map { KnownNames.isKnown(String($0)) } ?? false }
    /// The lines of the text. Excel puts a cell that holds several lines into quotation marks: such a cell stays in one piece.
    private static func lines(_ text: String) -> [(line: Int, text: String)] {
        let all = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init); var o: [(line: Int, text: String)] = [], i = 0
        /// The cells without their quotation marks; nil: the last one is still open.
        func read(_ s: String) -> String? {
            let c = Array(s); var t = "", open = false, k = 0; func ends(_ k: Int) -> Bool { k >= c.count || "\t;|,\n".contains(c[k]) }
            while k < c.count {
                if open { if c[k] == "\"" { if k + 1 < c.count, c[k + 1] == "\"" { t.append("\""); k += 1 } else { open = false } } else { t.append(";|,".contains(c[k]) ? "،" : c[k]) } }
                else if c[k] == "\"", k == 0 || ends(k - 1) && c[k - 1] != "\n", !ends(k + 1) { open = true } else { t.append(c[k]) }
                k += 1
            }
            return open ? nil : t
        }
        while i < all.count {
            var s = all[i], n = 0
            if s.contains("\"") {
                while read(s) == nil, n < 40, i + n + 1 < all.count { n += 1; s += "\n" + all[i + n] }
                if n > 0 || s.contains("\t"), let t = read(s) { s = t } else { s = all[i]; n = 0 }
            }
            o.append((i + 1, s)); i += n + 1
        }
        return o
    }
    /// «Adı | Baba Adı», «1. kuşak | 2. kuşak»
    private static func isTitle(_ r: (line: Int, cells: [String])) -> Bool {
        let c = r.cells.filter { !$0.isEmpty }
        guard c.count > 1, !c.contains(where: { $0.contains(":") || $0.count > 40 }) else { return false }
        let g = c.compactMap(TableReader.role).filter { $0 != .unknown }
        // names may look like titles: every word has to be known, or nearly
        return g.count * 3 >= c.count * 2 && g.contains { switch $0 { case .name, .nameAt, .generation, .child, .daughter: return true; default: return false } } && g.contains { switch $0 { case .father, .fatherID, .generation, .birth, .death, .mother, .grandfather, .id, .sex, .late, .level: return true; case .child, .daughter: return g.contains(.name); default: return false } }          // «الاسم | الأبناء»
            && !c.allSatisfy { Letters.words($0).allSatisfy { KnownNames.isKnown(Letters.key($0)) } }
    }
}
