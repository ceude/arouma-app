import Foundation

/// A table that was copied out of a sheet, a web page or a note and pasted as text. It is read like the file it came from.
enum PastedTable {
    static func find(_ text: String) -> Table? {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated().map { (line: $0 + 1, text: String($1)) }.filter { !$0.text.allSatisfy(\.isWhitespace) }
        guard lines.count > 1, lines.count < 20_000 else { return nil }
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
                // «Adı Soyadı»: the fathers stand without the name of the family
                if let k = rows[t].cells.firstIndex(where: { TableReader.role($0) == .name && Letters.words($0).contains { $0.hasPrefix("soy") } }), !rows[t].cells.enumerated().contains(where: { $0 != k && TableReader.role($1) == .father && $1.lowercased().contains("soy") }) {
                    let last = Dictionary(grouping: below.compactMap { r in r.cells.indices.contains(k) ? r.cells[k].split(separator: " ").dropFirst().last.map { Letters.key(String($0)) } : nil }) { $0 }.max { $0.value.count < $1.value.count }
                    if let l = last, l.value.count > 1, l.value.count * 2 > below.count { for i in rows.indices where i > t && rows[i].cells.indices.contains(k) { var w = rows[i].cells[k].split(separator: " "); if w.count > 1, Letters.key(String(w.last!)) == l.key { w.removeLast(); rows[i].cells[k] = w.joined(separator: " ") } } }
                }
                return Table(rows)
            }
            // without titles only what is surely a table: equal rows of names, in which the fathers come back
            guard sign == "\t", let n = rows.first?.cells.count, n > 1 else { continue }
            rows = rows.map { r in (r.line, r.cells) }
            guard rows.count > 1, rows.allSatisfy({ $0.cells.count == n && !$0.cells[0].isEmpty && !$0.cells.contains { $0.contains(where: { ":,،→>".contains($0) }) } }) else { continue }
            let names = (0..<n).filter { k in rows.allSatisfy { $0.cells[k].isEmpty || Letters.hasLetter($0.cells[k]) && !$0.cells[k].contains(where: \.isNumber) } }
            guard names.count > 1 else { continue }
            let keys = names.map { k in rows.map { Letters.key($0.cells[k]) }.filter { !$0.isEmpty } }
            if keys.contains(where: { Set($0).count < $0.count }) || !Set(keys[0]).isDisjoint(with: keys[1]) { return Table(rows) }
        }
        return nil
    }
    /// «Adı | Baba Adı», «1. kuşak | 2. kuşak»
    private static func isTitle(_ r: (line: Int, cells: [String])) -> Bool {
        let c = r.cells.filter { !$0.isEmpty }
        guard c.count > 1, !c.contains(where: { $0.contains(":") || $0.count > 40 }) else { return false }
        let g = c.compactMap(TableReader.role).filter { $0 != .unknown }
        // names may look like titles: every word has to be known, or nearly
        return g.count * 3 >= c.count * 2 && g.contains { switch $0 { case .name, .nameAt, .generation, .child, .daughter: return true; default: return false } } && g.contains { switch $0 { case .father, .fatherID, .generation, .birth, .death, .mother, .grandfather, .id, .sex, .late: return true; case .child, .daughter: return g.contains(.name); default: return false } }          // «الاسم | الأبناء»
            && !c.allSatisfy { Letters.words($0).allSatisfy { KnownNames.isKnown(Letters.key($0)) } }
    }
}
