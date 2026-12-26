import Foundation

/// Text copied from the page «Alt-Üst Soy Bilgisi» of the Turkish civil register, in every form a phone or browser copies it:
/// cells parted by tabs or blanks, or one cell per line; with or without the titles.
///
/// The column «Yakınlık Derecesi» («Babasının Babası», «Kızının Oğlu») gives everybody his place, so nothing has to be asked about the line of the fathers.
/// People of the mother's side cannot stand in a tree of one father; they are listed with the reason.
struct RegisterText {
    struct Row { var line = 0, path = "", relation = "", sex: Sex?, name = "", surname = "", father = "", mother = "", birth: LifeDate?, death: LifeDate?, dead = false }

    static func read(_ text: String, family: Family) -> ImportReading? {
        guard text.utf8.count < 400_000, ["Kendisi", "Babası", "Annesi", "Kardeşi", "Oğlu", "Kızı"].contains(where: text.contains), let rows = rows(text), !rows.isEmpty else { return nil }
        return reading(rows, family)
    }

    // MARK: rows
    private static let leads = TurkishWords.set("babasının annesinin oğlunun kızının kardeşinin eşinin dedesinin çocuğunun"), ends = TurkishWords.set("kendisi babası annesi oğlu kızı kardeşi eşi dedesi çocuğu")
    /// "Babasının Babası" at the start of these words; `end`: behind it.
    private static func relation(_ w: [String]) -> (path: String, end: Int, sex: Sex?)? {
        let k = w.map(Letters.fold); var i = 0; while i < k.count, leads.contains(k[i]) { i += 1 }
        guard i < k.count, ends.contains(k[i]), let r = TurkishWords.relation(Array(k[...i]), bare: false), r.speaker == .his, r.end == i + 1 else { return nil }
        return (r.path, i + 1, r.sex)
    }
    /// EMRE, OSMANGAZİ, but not «Evli», «E».
    private static func isCapital(_ s: String) -> Bool { s.count > 1 && s.contains(where: \.isLetter) && s.uppercased() == s && !Letters.hasArabic(s) }
    private static func isTitle(_ s: String) -> Bool { let w = Letters.words(s); return ["yakinlik derecesi", "cilt hane birey", "baba adi", "ana adi", "medeni hali", "dogum yeri", "olum tarihi"].contains { t in w.joined(separator: " ").contains(t) } }

    private static func rows(_ text: String) -> [Row]? {
        let lines = Letters.plain(text.precomposedStringWithCanonicalMapping).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated().map { (line: $0 + 1, text: String($1).trimmingCharacters(in: .whitespaces)) }.filter { !$0.text.isEmpty }
        guard lines.count <= 20_000 else { return nil }
        let titled = lines.prefix(30).contains { isTitle($0.text) }
        var o: [Row] = [], other = 0, cells: (line: Int, list: [String])?
        func close() { if let c = cells, let r = row(c.list, c.line) { o.append(r) }; cells = nil }
        for (n, l) in lines.enumerated() {
            let sign = l.text.contains("\t") ? "\t" : l.text.contains("   ") ? "   " : nil
            var c = sign.map { l.text.components(separatedBy: $0).map { $0.trimmingCharacters(in: .whitespaces) } } ?? [l.text]
            if sign == "   " { c.removeAll(where: \.isEmpty) }
            if c.count == 1 {
                // one cell per line: number, E or K, relation, name …
                let w = l.text.split(whereSeparator: \.isWhitespace).map(String.init), r = relation(w)
                let begins = Int(l.text) != nil && lines.indices.contains(n + 2) && ["E", "K"].contains(lines[n + 1].text) && relation(lines[n + 2].text.split(separator: " ").map(String.init)).map { $0.end == lines[n + 2].text.split(separator: " ").count } ?? false
                if begins { close(); cells = (l.line, [l.text]); continue }
                if let r, r.end == w.count, cells == nil || cells!.list.contains(where: { relation($0.split(separator: " ").map(String.init)) != nil }) { close(); cells = (l.line, [l.text]); continue }
                if cells != nil, !isTitle(l.text), r == nil || r!.end == w.count { cells!.list.append(l.text); continue }
                close()
                if let x = short(w, l.line) { o.append(x); continue }
            } else { close(); if let x = row(c, l.line) { o.append(x); continue } }
            if !isTitle(l.text), !titled || l.text.split(separator: " ").count > 3 { other += 1 }
        }
        close(); cut(&o)
        let own = Set(o.map(\.path)).count
        guard titled ? !o.isEmpty : other == 0 && (o.count > 1 && own > 1 && o.contains { !$0.surname.isEmpty } || o.count == 1 && !o[0].father.isEmpty && !o[0].surname.isEmpty) else { return nil }
        return o
    }
    /// Cells: [number] [E/K] relation, name, surname, father, mother, place and date, …
    private static func row(_ c: [String], _ line: Int) -> Row? {
        guard let i = c.firstIndex(where: { x in let w = x.split(separator: " ").map(String.init); return relation(w)?.end == w.count }), i < 4, i + 1 < c.count, isCapital(c[i + 1]) else {
            return c.count < 4 ? nil : short(c.joined(separator: " ").split(separator: " ").map(String.init), line)
        }
        let r = relation(c[i].split(separator: " ").map(String.init))!; var x = Row(line: line, path: r.path, relation: c[i], sex: r.sex)
        if let s = c[..<i].last { if s == "E" { x.sex = .male } else if s == "K" { x.sex = .female } }
        func cell(_ k: Int) -> String { i + k < c.count && isCapital(c[i + k]) && !c[i + k].contains(where: \.isNumber) ? c[i + k] : "" }
        x.name = cell(1); x.surname = cell(2); x.father = cell(3); x.mother = cell(4)
        dates(c[(i + 1)...].joined(separator: " "), &x)
        return x
    }
    /// The same with blanks only: "1 E Babası KEMAL KARADUMAN HÜSEYİN FATMA OSMANGAZİ 11/09/1963 Evli Sağ".
    private static func short(_ w0: [String], _ line: Int) -> Row? {
        var w = w0.filter { !["-", "–", ":", "|", ","].contains($0) }, sex: Sex?
        if let f = w.first, Int(f) != nil { w.removeFirst() }
        if let f = w.first, f == "E" || f == "K" { sex = f == "E" ? .male : .female; w.removeFirst() }
        guard let r = relation(w), r.end < w.count else { return nil }
        var x = Row(line: line, path: r.path, relation: w[..<r.end].joined(separator: " "), sex: sex ?? r.sex)
        let rest = Array(w[r.end...]), n = rest.prefix { isCapital($0) && !$0.contains(where: \.isNumber) && !$0.contains("-") }
        guard !n.isEmpty, n.count <= 9 else { return nil }
        x.name = n.joined(separator: " ")          // cut below, when the surnames of all rows are known
        x.surname = ""; x.father = rest.count > n.count && rest[n.count].first?.isNumber == true && n.count > 4 ? "?" : ""
        dates(rest[n.count...].joined(separator: " "), &x)
        return x
    }
    private static func dates(_ s: String, _ x: inout Row) {
        let w = s.split(whereSeparator: \.isWhitespace).map(String.init); var died = false
        for a in w {
            let k = Letters.fold(a); if k == "olum" || k == "olu" || k == "vefat" { died = true; x.dead = true; continue }
            guard a.contains(where: \.isNumber), a.contains("/") || a.contains(".") || a.count == 4, !a.contains("-"), let d = LifeDate.parse(a) else { continue }
            if died { x.death = d } else if x.birth == nil { x.birth = d } else if x.death == nil, d.year >= x.birth!.year { x.death = d; x.dead = true }
        }
    }
    /// Cuts "MEHMET ALİ KARADUMAN KEMAL NURTEN OSMANGAZİ" into its cells. The surname is the word most rows share.
    private static func cut(_ rows: inout [Row]) {
        var often: [String: Int] = [:]
        for r in rows { if r.surname.isEmpty { for k in Set(r.name.split(separator: " ").dropFirst().prefix(3).map(String.init)) { often[k, default: 0] += KnownNames.isKnown(Letters.key(k)) ? 1 : 2 } } else { often[r.surname, default: 0] += 2 } }
        func known(_ s: String) -> Bool { KnownNames.isKnown(Letters.key(s)) }
        for i in rows.indices where rows[i].surname.isEmpty {
            let w = rows[i].name.split(separator: " ").map(String.init), placed = rows[i].father == "?"; rows[i].father = ""
            guard w.count > 1 else { continue }
            let first = max(1, w.prefix { known($0) }.count)
            // the word behind the first names, unless it could be one itself (Yılmaz, Arslan)
            let s = first < min(w.count, 3) && !known(w[first]) ? first : w.indices.dropFirst().prefix(3).filter { often[w[$0], default: 0] > 2 }.max { (often[w[$0]]!, -$0) < (often[w[$1]]!, -$1) } ?? (w.count > 4 && KnownNames.isDouble(Letters.key(w[0]), Letters.key(w[1])) ? 2 : 1)
            rows[i].name = w[..<s].joined(separator: " "); rows[i].surname = w[s]
            var p = Array(w[(s + 1)...]); if placed, p.count > 2 { p.removeLast() }
            guard !p.isEmpty else { continue }
            let m = p.count < 3 ? 1 : p.indices.dropFirst().first { KnownNames.isFemale(Letters.key(p[$0])) } ?? 1
            rows[i].father = p[..<m].joined(separator: " "); rows[i].mother = p[m...].joined(separator: " ")
        }
    }

    // MARK: the tree
    private static func reading(_ rows: [Row], _ family: Family) -> ImportReading {
        var r = TextReader(family: family, spaced: .ask), at: [String: [(row: Row, id: Int)]] = [:], seen = Set<String>(), ours: [Row] = []
        for x in rows {
            let k = Relation(path: x.path, sex: x.sex, speaker: .his)
            guard !x.name.isEmpty, seen.insert([x.path, x.name, x.father, x.mother, "\(x.birth?.year ?? 0)"].joined(separator: "|")).inserted else { continue }
            if k.isOurs { ours.append(x) } else { r.line = x.line; r.skip("\(x.relation): \(x.name) \(x.surname)", k.isWife ? .wife : .mothersSide) }
        }
        // from the oldest to the youngest, brothers by age
        func depth(_ p: String) -> Int { p.reduce(0) { $0 + ($1 == "F" ? -1 : 1) } }
        let old = ours.enumerated().sorted { a, b in
            let x = depth(a.element.path), y = depth(b.element.path); if x != y { return x < y }
            if let u = a.element.birth?.year, let v = b.element.birth?.year, u != v { return u < v }
            return a.offset < b.offset
        }.map(\.element)
        for x in old {
            func same(_ a: String, _ b: String) -> Bool { !a.isEmpty && Letters.key(a) == Letters.key(b) }
            let up = at[Relation.parent(x.path)] ?? []
            // a grandson says by the names of his parents whose son he is
            let fit = up.count == 1 ? up : up.filter { $0.row.sex == .female ? same($0.row.name, x.mother) : same($0.row.name, x.father) }
            let line = x.path.allSatisfy { $0 == "F" }, top = line && up.isEmpty
            r.line = x.line
            var father = fit.count == 1 ? fit[0].id : nil
            // the father of the oldest man is only named in his row
            if top, !x.father.isEmpty { father = r.store(TextReader.Mention(name: x.father, sex: .male), father: nil, reference: true); r.reading.headings.insert(father!) }
            let id = r.store(TextReader.Mention(name: x.name, sex: x.sex, dead: x.dead, birth: x.birth, death: x.death, mother: x.mother.isEmpty ? nil : x.mother), father: father, reference: top && father == nil && ours.count > 1)
            if father == nil, up.count > 1 { r.reading.either.append(.init(children: [id], fathers: up.map(\.id), open: true)) }
            at[x.path, default: []].append((x, id))
        }
        // the name of the family is the one of the line of the fathers
        let title = Letters.cased(old.first { $0.path.allSatisfy { $0 == "F" } && !$0.surname.isEmpty }?.surname ?? "", .tr); if !title.isEmpty { r.reading.familyName = title }
        r.finish(); return r.reading
    }
}
