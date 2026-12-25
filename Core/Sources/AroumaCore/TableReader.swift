import Foundation

/// Finds out what the columns of a list mean and reads its names.
struct TableReader {
    enum Role: Hashable {
        case name, father, grandfather(Int), id, fatherID, mother, sex, late, birth, death, note, generation(Int), child(Int), children, ignore
        var title: Text3? {
            switch self {
            case .name: return Text3(ar: "الاسم", tr: "isim", en: "name")
            case .father: return Text3(ar: "الأب", tr: "baba", en: "father")
            case .grandfather(let n): return n == 2 ? Text3(ar: "الجد", tr: "dede", en: "grandfather") : Text3(ar: "جد الأب", tr: "büyük dede", en: "great-grandfather")
            case .id: return Text3(ar: "الرقم", tr: "numara", en: "number")
            case .fatherID: return Text3(ar: "رقم الأب", tr: "baba numarası", en: "father’s number")
            case .mother: return Text3(ar: "الأم", tr: "anne", en: "mother")
            case .sex: return Text3(ar: "الجنس", tr: "cinsiyet", en: "sex")
            case .late, .death: return Text3(ar: "الوفاة", tr: "vefat", en: "death")
            case .birth: return Text3(ar: "الميلاد", tr: "doğum", en: "birth")
            case .note: return Text3(ar: "ملاحظات", tr: "notlar", en: "notes")
            case .generation(let n): return Text3(ar: Grammar.generation(n, .ar), tr: Grammar.generation(n, .tr), en: Grammar.generation(n, .en))
            case .children: return Text3(ar: "الأبناء", tr: "çocuklar", en: "children")
            case .child, .ignore: return nil
            }
        }
    }

    static func read(_ t: Table, family: Family, spaced: SpacedNames = .ask) -> ImportReading {
        var r = TableReader(table: t, reader: TextReader(family: family, spaced: spaced))
        return r.run()
    }
    let table: Table
    var reader: TextReader
    private var roles: [Role] = []
    init(table: Table, reader: TextReader) { self.table = table; self.reader = reader }

    // MARK: headings
    static func role(_ cell: String) -> Role? {
        let w = Letters.words(cell), s = Set(w); if w.isEmpty || w.count > 6 { return nil }
        func has(_ a: String...) -> Bool { a.contains { s.contains(Letters.fold($0)) } }
        func starts(_ a: String...) -> Bool { a.contains { p in let q = Letters.fold(p); return w.contains { $0.hasPrefix(q) } } }
        if has("هاتف", "الهاتف", "جوال", "الجوال", "الهويه", "tel", "telefon", "phone", "mobile", "gsm", "tc", "email", "mail", "العنوان", "adres", "address", "المدينه", "sehir", "city") { return .ignore }
        let number = has("رقم", "الرقم", "كود", "معرف", "المعرف", "id", "no", "nr", "numara", "numarasi", "kod", "kodu", "code", "ref", "kimlik")
        let great = starts("great", "buyuk") || has("الثاني", "الثالث")
        if has("الام", "ام", "الوالده", "والدته", "امه", "anne", "annesi", "mother") { return .mother }
        if has("الجد", "جد", "جده", "dede", "dedesi", "grandfather", "grandpa") { return .grandfather(great || has("الاب", "babasinin", "الجد") && has("والد") || (has("جد") && has("الاب")) ? 3 : 2) }
        if has("الاب", "الوالد", "والد", "والده", "ابوه", "اب", "baba", "babasi", "babanin", "father", "fathers", "parent", "dad") { return number ? .fatherID : .father }
        if starts("الوفاه", "وفاه", "وفاته", "vefat", "olum", "death", "died") { return .death }
        if has("متوفي", "المتوفي", "المتوفين", "الحاله", "حاله", "حي", "ميت", "durum", "durumu", "status", "rahmetli", "deceased", "alive", "late", "merhum") { return .late }
        if starts("الميلاد", "ميلاد", "الولاده", "ولاده", "مواليد", "dogum", "birth", "born") { return .birth }
        if has("الجنس", "النوع", "cinsiyet", "cinsiyeti", "sex", "gender") { return .sex }
        if starts("ملاحظ", "الملاحظ", "notlar", "notes", "remark", "aciklama", "comment") || w == ["not"] || w == ["note"] { return .note }
        if has("الجيل", "جيل", "kusak", "nesil", "generation", "gen") { return generation(w).map { .generation($0) } ?? .ignore }
        if has("العايله", "اللقب", "soyad", "soyadi", "soyisim", "surname", "family", "last"), !has("ad", "adi", "isim", "name", "الاسم") || has("last", "family") { return .ignore }
        if has("الحفيد", "حفيد", "torun", "torunu", "grandson", "grandchild") { return .child(has("ابن") ? 3 : 2) }
        if has("الابن", "الابناء", "ابن", "الولد", "ogul", "oglu", "cocuk", "cocugu", "cocuklar", "son", "sons", "child", "children") { return .child(1) }
        if has("الاسم", "اسم", "الاسماء", "isim", "ismi", "isimler", "ad", "adi", "name", "names", "person", "kisi", "الشخص") { return number && !has("الاسم", "isim", "name") ? .id : .name }
        if number || w == ["م"] || w == ["ت"] || w == ["sira"] || w == ["s"] || w == ["العدد"] || w == ["تسلسل"] { return .id }
        return nil
    }
    static func generation(_ w: [String]) -> Int? {
        for x in w { if let n = Int(x), (1...30).contains(n) { return n } }
        for (i, l) in [["الاول", "birinci", "ilk", "first"], ["الثاني", "ikinci", "second"], ["الثالث", "ucuncu", "third"], ["الرابع", "dorduncu", "fourth"], ["الخامس", "besinci", "fifth"], ["السادس", "altinci", "sixth"], ["السابع", "yedinci", "seventh"], ["الثامن", "sekizinci", "eighth"], ["التاسع", "dokuzuncu", "ninth"], ["العاشر", "onuncu", "tenth"]].enumerated() where w.contains(where: l.contains) { return i + 1 }
        return nil
    }

    // MARK: reading
    mutating func run() -> ImportReading {
        var rows = table.rows, width = rows.map(\.cells.count).max() ?? 0
        guard width > 0 else { return reader.reading }
        reader.internSingles = true
        // the heading: the first line in which at least two cells have a known meaning, or the only column is called "name"
        for (i, r) in rows.prefix(15).enumerated() {
            let g = r.cells.map(TableReader.role), known = g.compactMap { $0 }.count, filled = r.cells.filter { !$0.isEmpty }.count
            guard known >= 2 || (known == 1 && filled == 1 && g.contains(.name)), known * 2 >= filled || known >= 3 else { continue }
            // a line of real names can look like headings only by accident
            roles = g.map { $0 ?? .ignore } + Array(repeating: .ignore, count: width - r.cells.count)
            for t in rows[..<i] { reader.line = t.line; reader.skip(t.cells.joined(separator: " "), .notNames) }
            rows.removeFirst(i + 1); break
        }
        if roles.isEmpty { guess(rows, width) } else { settle() }
        width = roles.count
        rows = rows.filter { r in
            if r.cells.map(TableReader.role) == roles.prefix(r.cells.count).map({ $0 }) && roles.contains(.name) { return false }                  // heading repeated on every printed page
            guard let f = r.cells.first(where: { !$0.isEmpty }) else { return false }
            if ["المجموع", "الاجمالي", "العدد الكلي", "toplam", "total"].contains(Letters.words(f).joined(separator: " ")) { reader.line = r.line; reader.skip(r.cells.joined(separator: " "), .notNames); return false }
            return true
        }
        let generations = roles.contains { if case .generation = $0 { return true }; return false }
        if roles.filter({ $0 != .ignore }).count == 1 && roles.contains(.name) && !generations { return lines(rows) }
        if generations { byGeneration(rows) } else if roles.contains(.id) && roles.contains(.fatherID) { byNumber(rows) } else { byFather(rows) }
        reader.finish()
        reader.reading.isTable = true
        var seen = Set<Text3>(); let all = roles.compactMap(\.title), g = roles.filter { if case .generation = $0 { return true }; return false }.count
        reader.reading.columns = (g > 3 ? [Text3(ar: Grammar.count(g, .generation, .ar), tr: Grammar.count(g, .generation, .tr), en: Grammar.count(g, .generation, .en))] : all).filter { seen.insert($0).inserted }
        return reader.reading
    }
    /// One column of names is read like a text, with all it may contain.
    private mutating func lines(_ rows: [(line: Int, cells: [String])]) -> ImportReading {
        let c = roles.firstIndex(of: .name)!
        var text: [String] = [], number: [Int] = []
        for r in rows where r.cells.indices.contains(c) { text.append(r.cells[c]); number.append(r.line) }
        var o = TextReader.read(text.joined(separator: "\n"), family: reader.family, spaced: reader.spaced)
        func at(_ l: Int) -> Int { l > 0 && l <= number.count ? number[l - 1] : l }
        for i in o.entries.indices { o.entries[i].line = at(o.entries[i].line) }
        for i in o.unread.indices { o.unread[i].line = at(o.unread[i].line) }
        o.spacedLines = o.spacedLines.map(at); o.skipped = reader.reading.skipped + o.skipped.map { SkippedLine(line: at($0.line), text: $0.text, reason: $0.reason) }
        o.isTable = true; o.columns = [Role.name.title!]; return o
    }

    /// Doubled or contradicting headings are put in order.
    private mutating func settle() {
        let children = roles.contains { if case .child = $0 { return true }; return false }
        // الأب | الأبناء: every line names a father and one or more of his children
        if !roles.contains(.name), roles.contains(.father), roles.contains(.child(1)), !roles.contains(where: { if case .grandfather = $0 { return true }; return $0 == .child(2) }) { roles = roles.map { $0 == .child(1) ? .children : $0 }; return }
        if !roles.contains(.name), children {
            // الجد | الأب | الابن | الحفيد: one column per generation
            let up = roles.compactMap { r -> Int? in if case .grandfather(let n) = r { return n }; return r == .father ? 1 : nil }.max() ?? 0
            roles = roles.map { r in switch r { case .grandfather(let n): return .generation(up - n + 1); case .father: return .generation(up); case .child(let n): return .generation(up + n); default: return r } }
        }
        if !roles.contains(.name), !roles.contains(where: { if case .generation = $0 { return true }; return false }), let i = roles.firstIndex(of: .ignore) { roles[i] = .name }
        var seen = Set<Role>()
        for i in roles.indices { if case .child = roles[i] { roles[i] = .ignore }; if roles[i] != .ignore, !seen.insert(roles[i]).inserted { roles[i] = roles[i] == .name && !seen.contains(.father) ? .ignore : .ignore } }
    }

    /// No headings: the contents tell.
    private mutating func guess(_ rows: [(line: Int, cells: [String])], _ width: Int) {
        roles = Array(repeating: .ignore, count: width)
        struct Column { var filled = 0, letters = 0, numbers = 0, dates = 0, dead = 0, keys: Set<String> = [], values: Set<String> = [] }
        var c = Array(repeating: Column(), count: width)
        for r in rows.prefix(3000) { for (i, x) in r.cells.enumerated() where !x.isEmpty {
            c[i].filled += 1; let p = Letters.plain(x)
            if Letters.hasLetter(p), LifeDate.parse(p) == nil || Letters.words(p).count > 3 { c[i].letters += 1; let k = Letters.key(p); c[i].keys.insert(k); if TableReader.isLate(p) != nil, reader.mentions(x).isEmpty { c[i].dead += 1 } }
            else if Int(p.trimmingCharacters(in: .whitespaces)) != nil { c[i].numbers += 1; c[i].values.insert(p.trimmingCharacters(in: .whitespaces)) } else if LifeDate.parse(p) != nil { c[i].dates += 1 }
        } }
        for i in c.indices where c[i].filled > 0 && c[i].dead * 2 > c[i].filled { roles[i] = .late }
        let names = c.indices.filter { c[$0].letters * 2 > c[$0].filled && roles[$0] == .ignore }
        let numbers = c.indices.filter { c[$0].numbers * 10 >= c[$0].filled * 9 && c[$0].numbers > 1 }
        guard let first = names.first else { return }
        // number and father's number
        for a in numbers where c[a].values.count == c[a].filled {
            if let b = numbers.first(where: { $0 != a && c[$0].values.count < c[$0].filled + 1 && c[$0].values.filter(c[a].values.contains).count * 10 >= c[$0].values.count * 8 && c[$0].filled <= c[a].filled && !(c[$0].values == c[a].values) }) { roles[a] = .id; roles[b] = .fatherID; roles[first] = .name; return }
        }
        if names.count == 1 { roles[first] = .name; dates(c.map(\.dates)); return }
        let single = rows.filter { r in names.filter { $0 < r.cells.count && !r.cells[$0].isEmpty }.count == 1 }.count
        let a = c[names[0]].keys.count, b = c[names[1]].keys.count
        if names.count == 2, single == 0, a < b { roles[names[0]] = .father; roles[names[1]] = .children }
        else if (single * 10 > rows.count * 7 && names.count > 1) || a < b && !(names.count == 2 && rows.count < 4 && single == 0) {
            for (n, i) in names.enumerated() { roles[i] = .generation(n + 1) }
        } else {
            roles[names[0]] = .name; roles[names[1]] = .father
            for (n, i) in names.dropFirst(2).prefix(3).enumerated() { roles[i] = .grandfather(n + 2) }
        }
        dates(c.map(\.dates))
    }
    private mutating func dates(_ d: [Int]) { let i = d.indices.filter { d[$0] > 0 && roles[$0] == .ignore }; if i.count == 2 { roles[i[0]] = .birth; roles[i[1]] = .death } else if i.count == 1 { roles[i[0]] = .birth } }

    /// «متوفى», "sağ", "x", "yes" … nil when the cell says nothing about it.
    static func isLate(_ s: String) -> Bool? {
        let w = Letters.words(s); if w.isEmpty { return nil }
        let j = w.joined(separator: " ")
        if ["حي", "حيه", "علي قيد الحياه", "لا", "sag", "yasiyor", "hayatta", "hayir", "no", "alive", "living", "false", "0"].contains(j) || (w.contains("قيد") && w.contains("الحياه")) { return false }
        if ["نعم", "x", "evet", "yes", "true", "1", "ميت", "متوفي", "متوفيه", "متوفاه"].contains(j) { return true }
        for p in Words.deadOne + Words.deadBefore where w.count >= p.count && w.indices.contains(where: { $0 + p.count <= w.count && Array(w[$0..<($0 + p.count)]) == p }) { return true }
        return nil
    }
    private func cell(_ r: [String], _ role: Role) -> String { roles.firstIndex(of: role).flatMap { r.indices.contains($0) ? r[$0] : nil } ?? "" }

    /// What the other columns of a row say about the person.
    private func complete(_ m: inout TextReader.Mention, _ r: [String]) {
        let late = cell(r, .late), death = cell(r, .death), birth = cell(r, .birth), sex = Letters.words(cell(r, .sex)).first ?? ""
        if TableReader.isLate(late) == true { m.dead = true }
        if let d = LifeDate.parse(death) { m.death = d; m.dead = true } else if TableReader.isLate(death) == true { m.dead = true } else if !death.isEmpty, TableReader.isLate(death) == nil, Letters.hasLetter(death) { m.add(note: death) }
        if let d = LifeDate.parse(late) { m.death = m.death ?? d; m.dead = true }
        if let b = LifeDate.parse(birth) { m.birth = b }
        if Words.girlMark.contains(sex) || ["انثي", "بنت", "bayan", "kadin", "k"].contains(sex) { m.sex = .female } else if Words.boyMark.contains(sex) || ["ذكر", "bay", "e"].contains(sex) { m.sex = .male }
        let mother = Letters.clean(cell(r, .mother)); if Letters.hasLetter(mother) { m.mother = mother }
        m.add(note: Letters.clean(cell(r, .note)))
    }
    /// The one person a cell of names speaks of.
    private mutating func person(_ s: String, fatherKey: String? = nil) -> TextReader.Mention? {
        for c in reader.chunks(reader.tokenizer.tokens(TextReader.Mark(Letters.plain(s)).rest)) {
            switch c {
            case .person(let p), .sibling(let p): return p
            case .spaced(let u):
                // «سعد راشد» beside the father «راشد»
                if let f = fatherKey, u.count > 1, Letters.key(u[1]) == f { return TextReader.Mention(name: u[0]) }
                if fatherKey != nil { return TextReader.Mention(name: u.joined(separator: " ")) }
                switch reader.spaced {
                case .lineage: return TextReader.Mention(name: u[0], up: u.dropFirst().map { TextReader.Mention(name: $0) })
                case .oneName: return TextReader.Mention(name: u.joined(separator: " "))
                case .siblings: return nil
                case .ask: reader.unread(u, nil); return nil
                }
            default: continue
            }
        }
        return nil
    }

    private mutating func byNumber(_ rows: [(line: Int, cells: [String])]) {
        func code(_ s: String) -> String { Letters.plain(s).trimmingCharacters(in: .whitespaces).lowercased() }
        var at: [String: Int] = [:], link: [(Int, String, String)] = []
        for r in rows {
            reader.line = r.line
            guard var m = person(cell(r.cells, .name), fatherKey: "") else { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            complete(&m, r.cells); m.up = []
            let e = reader.store(m, father: nil, reference: false), id = code(cell(r.cells, .id))
            if !id.isEmpty, at[id] == nil { at[id] = e }
            link.append((e, code(cell(r.cells, .fatherID)), cell(r.cells, .father)))
        }
        for (e, f, name) in link {
            if let p = at[f], p != e { reader.reading.entries[e].father = p } else if Letters.hasLetter(name), let p = person(name, fatherKey: "") { reader.line = reader.reading.entries[e].line; reader.reading.entries[e].father = reader.father(p) }
        }
    }

    private mutating func byFather(_ rows: [(line: Int, cells: [String])]) {
        let hasFather = roles.contains(.father)
        if roles.contains(.children) {
            var last: TextReader.Mention?
            for r in rows {
                reader.line = r.line; let f = cell(r.cells, .father); if Letters.hasLetter(f) { last = person(f, fatherKey: "") }
                let names = reader.mentions(cell(r.cells, .children)); if names.isEmpty { if last == nil { reader.skip(r.cells.joined(separator: " "), .noName) } else { _ = reader.father(last!) }; continue }
                for n in names { var m = n; if let l = last { m.up = [l] + l.up }; reader.add(m, below: nil) }
            }
            return
        }
        for r in rows {
            reader.line = r.line
            let fatherCell = cell(r.cells, .father), father = Letters.hasLetter(fatherCell) ? person(fatherCell, fatherKey: "") : nil
            let nameCell = cell(r.cells, .name), before = reader.reading.unread.count
            guard var m = person(nameCell, fatherKey: father?.key ?? (hasFather && !fatherCell.isEmpty ? "" : nil)) else { if reader.reading.unread.count == before { reader.skip(r.cells.joined(separator: " "), .noName) }; continue }
            complete(&m, r.cells)
            if var f = father {
                var up = f.up; f.up = []
                if up.isEmpty { for n in 2...5 { let g = cell(r.cells, .grandfather(n)); guard Letters.hasLetter(g), let p = person(g, fatherKey: "") else { break }; up.append(p); up += p.up; if !p.up.isEmpty { break } } }
                if up.isEmpty, m.up.first?.key == f.key { up = Array(m.up.dropFirst()) }
                m.up = [f] + up
            }
            reader.add(m, below: nil)
        }
    }

    private mutating func byGeneration(_ rows: [(line: Int, cells: [String])]) {
        let columns = roles.indices.compactMap { i -> (Int, Int)? in if case .generation(let n) = roles[i] { return (n, i) } else { return nil } }.sorted { $0.0 < $1.0 }.map(\.1)
        var path = [Int?](repeating: nil, count: columns.count), made: [String: (entry: Int, ends: Bool)] = [:]
        for r in rows {
            reader.line = r.line
            let filled = columns.indices.filter { columns[$0] < r.cells.count && Letters.hasLetter(r.cells[columns[$0]]) }
            guard let last = filled.last else { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            for k in filled {
                let up = path[..<k].last { $0 != nil } ?? nil
                let names = reader.mentions(r.cells[columns[k]])
                if names.isEmpty { if k == last { reader.skip(r.cells[columns[k]], .noName) }; continue }
                for (n, m0) in names.enumerated() {
                    var m = m0; m.up = []; let id = "\(up ?? -1)|\(m.key)"
                    if let old = made[id], k != last || !old.ends { if k == last { made[id]!.ends = true; complete(&m, r.cells); reader.merge(m, into: old.entry) }; if n == 0, path[k] != old.entry { for j in k..<path.count { path[j] = nil } }; path[k] = old.entry; continue }
                    if k == last { complete(&m, r.cells) }
                    let e = reader.store(m, father: up, reference: false); made[id] = (e, k == last)
                    for j in k..<path.count { path[j] = nil }
                    path[k] = e
                }
            }
        }
    }
}

extension TextReader {
    /// All people a cell names.
    func mentions(_ s: String) -> [Mention] {
        chunks(tokenizer.tokens(Mark(Letters.plain(s)).rest)).flatMap { c -> [Mention] in switch c { case .person(let p), .sibling(let p): return [p]; case .spaced(let u): return [Mention(name: u.joined(separator: " "))]; default: return [] } }
    }
    mutating func father(_ p: Mention) -> Int { reference(p, p.up[...]) }
    mutating func merge(_ m: Mention, into e: Int) {
        if m.dead { reading.entries[e].passedAway = true }
        reading.entries[e].birth = reading.entries[e].birth ?? m.birth; reading.entries[e].death = reading.entries[e].death ?? m.death; reading.entries[e].mother = reading.entries[e].mother ?? m.mother
        if reading.entries[e].sex == nil { reading.entries[e].sex = m.sex }; if reading.entries[e].note.isEmpty { reading.entries[e].note = m.note }
    }
}
