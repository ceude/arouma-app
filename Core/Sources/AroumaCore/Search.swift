import Foundation

/// Finds people by name or lineage. Build it once per state of the family; searching is then quick for thousands of names.
public struct NameSearch: Sendable {
    public struct Hit: Identifiable, Hashable, Sendable {
        public let id: Person.ID
        /// «ناصر بن خالد بن ناصر»: long enough to tell it from the others.
        public let lineage: String
        /// «رحمه الله · جدّك»; empty when nobody was chosen as "me" and he is alive.
        public let relation: String
        /// «الجيل 4»
        public let generation: String
        public let passedAway: Bool
    }
    private struct Entry: Sendable { let id: Person.ID, key: String, father: Int, late: Bool, level: Int }
    private let family: Family, all: [Entry], byKey: [String: [Int]]

    public init(_ f: Family) {
        family = f; var a: [Entry] = [], at: [Person.ID: Int] = [:], k: [String: [Int]] = [:]
        for p in f.allPeople { let u = p.father.flatMap { at[$0] } ?? -1; at[p.id] = a.count; let key = Letters.key(p.name); k[key, default: []].append(a.count); a.append(Entry(id: p.id, key: key, father: u, late: p.passedAway, level: u < 0 ? 1 : a[u].level + 1)) }
        all = a; byKey = k
    }

    /// Ids that fit, best and nearest first. Titles, words of mercy and the name of the family may stand around the name: «المرحوم خالد», "Hasan Kaya".
    public func ids(_ query: String) -> [Person.ID] {
        let query = NameSearch.withoutMercy(query), q = NameSearch.names(query); guard let first = q.first, !first.isEmpty else { return [] }
        // exactly this name; then names that begin like it; then names with one letter changed
        let exact = byKey[first] ?? []
        var found = filter(exact, q)
        if q.count == 1 {
            if found.isEmpty, first.contains(" "), let o = plain(query) { return o }
            var seen = Set(found); found += called(query).filter { seen.insert($0).inserted }
            let begins = byKey.keys.filter { $0 != first && ($0.hasPrefix(first) || $0.split(separator: " ").dropFirst().contains { $0.hasPrefix(first) }) }.sorted().flatMap { byKey[$0]! }
            let more = begins.filter { seen.insert($0).inserted }
            // no family list needs thousands of half fitting names
            return order(found) + order(more).prefix(300)
        }
        if found.isEmpty { found = called(query) }
        // "Osman oğlu Hasan Yıldırım", «خالد بن سعود العتيبي»
        if found.isEmpty, let w = Optional(query.split(separator: " ")), w.count > 2, isHouse(Letters.words(String(w.last!))[...]) { return ids(w.dropLast().joined(separator: " ")) }
        if found.isEmpty {
            // «ناصر راشد» or a double name like «محمد علي»
            let n = first.unicodeScalars.count
            if n > 2 { found = filter(byKey.keys.filter { Letters.distance($0, first, limit: 1) <= 1 }.sorted().flatMap { byKey[$0]! }, q) }
        }
        return order(found)
    }
    /// Several words in Latin letters without "oğlu" between them: name and surname, father and name, name and father. Nil: nobody.
    private func plain(_ query: String) -> [Person.ID]? {
        var w = Letters.words(query); while w.count > 1, Letters.titles.contains(w[0]) { w.removeFirst() }
        guard w.count > 1, w.count < 7 else { return nil }
        func at(_ x: ArraySlice<String>) -> String { Letters.key(x.joined(separator: " ")) }
        func below(_ n: Int, _ end: Int) -> [Int] {          // n words are the father or the son, whichever fits
            let a = at(w[..<n]), b = at(w[n..<end]); var seen = Set<Int>()
            return (filter(byKey[b] ?? [], [b, a]).filter { all[$0].father >= 0 } + filter(byKey[a] ?? [], [a, b]).filter { all[$0].father >= 0 }).filter { seen.insert($0).inserted }
        }
        // first with the last words taken as the name of the family, then as names
        let ends = (1..<w.count).filter { isHouse(w[$0...]) }
        for end in ends.reversed() { if let x = byKey[at(w[..<end])] { return order(x) } }
        for end in ends + [w.count] { for n in stride(from: end - 1, to: 0, by: -1) { let x = below(n, end); if !x.isEmpty { return order(x) } } }
        return nil
    }
    /// Are these words, the last of a query, the name of the family? "Yıldırım" of "Yıldırım Ailesi", "Yılmaz" of "Yılmazoğulları", or the last word of the plate.
    private func isHouse(_ tail: ArraySlice<String>) -> Bool {
        let n = FounderName(family.founder, title: family.title), house = Letters.words(Lineage.surname(family.title) ?? ""), last = n.after.last.map { Letters.words($0) } ?? []
        return !tail.isEmpty && (Array(tail) == house || (tail.count == 1 && last == Array(tail) && !n.fathers.contains { Letters.words($0).last == last.last }) || (tail.joined().count > 2 && house.joined().hasPrefix(tail.joined())))
    }
    /// «أبو فهد», «خالد أبو فهد», «أم فهد»: who has a son or daughter of this name.
    private func called(_ query: String) -> [Int] {
        let w = Letters.words(query); guard let i = w.firstIndex(where: { ["ابو", "ابي", "ام"].contains($0) }), i + 1 < w.count else { return [] }
        let kid = Letters.key(w[(i + 1)...].joined(separator: " ")), own = i == 0 ? nil : Letters.key(w[..<i].joined(separator: " ")), sex = w[i] == "ام" ? Sex.female : .male
        var seen = Set<Int>()
        return (byKey[kid] ?? []).map { all[$0].father }.filter { f in f >= 0 && family[all[f].id]?.sex == sex && (own == nil || all[f].key == own) && seen.insert(f).inserted }
    }
    /// Without any hit: the first words alone, then names written almost like it: "Hasan Demir" → every Hasan.
    public func similar(_ query: String) -> [Person.ID] {
        let q = NameSearch.withoutMercy(query); guard let n = NameSearch.names(q).first, n.unicodeScalars.count > 2 else { return [] }
        var o: [Person.ID] = [], seen = Set<Person.ID>()
        func near(_ k: String) { o += order(byKey.keys.filter { $0 != k && Letters.distance($0, k, limit: 1) <= 1 }.sorted().flatMap { byKey[$0]! }).filter { seen.insert($0).inserted } }
        var w = Letters.words(q); while w.count > 1, Letters.titles.contains(w[0]) { w.removeFirst() }
        w.removeAll { Lineage.sonWords.contains($0) || [Words.turkishSon, Words.turkishDaughter, "بنت", "ولد", "bin", "ibn", "son", "of"].contains($0) }
        if w.count > 1, w.count < 9 { for k in stride(from: w.count - 1, to: 0, by: -1) { o += order(byKey[Letters.key(w[..<k].joined(separator: " "))] ?? []).filter { seen.insert($0).inserted } }; if o.isEmpty { for x in w.dropFirst() where x.count > 2 { o += order(byKey[Letters.key(x)] ?? []).filter { seen.insert($0).inserted } } } }
        near(n); if o.isEmpty, w.count > 1, w[0].unicodeScalars.count > 2 { near(Letters.key(w[0])) }
        return Array(o.prefix(300))
    }
    /// «المرحوم خالد», «خالد رحمه الله», "rahmetli Osman". Only those words: they stay as they are.
    private static func withoutMercy(_ query: String) -> String {
        let w = Letters.plain(query).split(separator: " ").map(String.init), k = w.map { Letters.words($0).joined() }; var o: [String] = [], i = 0
        while i < w.count { if let p = mercy.first(where: { p in i + p.count <= k.count && zip(p, k[i...]).allSatisfy(==) }) { i += p.count } else { o.append(w[i]); i += 1 } }
        return o.contains(where: Letters.hasLetter) ? o.joined(separator: " ") : query
    }
    private static let mercy = (Words.deadBefore + Words.deadOne).filter { $0 != ["رحمه"] }.sorted { $0.count > $1.count }
    /// The name and the names of the fathers, nearest first. Understands «ناصر بن راشد», «ناصر راشد», "Raşit oğlu Nasuh", "Nasir son of Rashid".
    static func names(_ query: String) -> [String] {
        // "Hasan, Osman oğlu"
        if let c = query.firstIndex(where: { ",،".contains($0) }), let l = Letters.words(String(query[c...])).last, l == Words.turkishSon || l == Words.turkishDaughter { return names(String(query[..<c])) + names(query[query.index(after: c)...].split(separator: " ").dropLast().joined(separator: " ")) }
        let raw = Letters.words(query.replacingOccurrences(of: "'", with: " ").replacingOccurrences(of: "’", with: " ")); var parts: [[String]] = [[]], turkish = false, linked = false
        for w in raw {
            if w == "oglu" || w == "kizi" { parts.append([]); turkish = true; linked = true; continue }
            if ["بن", "ابن", "بنت", "ولد", "bin", "ibn", "bint", "of"].contains(w), !(parts.last!.isEmpty) || w == "of" { if !parts.last!.isEmpty || parts.count == 1 { parts.append([]) }; linked = true; continue }
            if w == "son" || w == "daughter" { if !parts.last!.isEmpty { parts.append([]) }; linked = true; continue }
            if ["in", "un", "nin", "nun"].contains(w), parts.last!.count > 0 { continue }
            parts[parts.count - 1].append(w)
        }
        var o = parts.filter { !$0.isEmpty }.map { Letters.key($0.joined(separator: " ")) }
        if turkish { o.reverse() }
        if !linked, let one = o.first { let w = one.split(separator: " ").map(String.init); if w.count > 1, !(w.count == 2 && KnownNames.isDouble(w[0], w[1])), Letters.hasArabic(query) { o = w } }
        return o
    }
    /// Keeps those whose fathers carry the wanted names, in this order; a forefather may be left out.
    private func filter(_ a: [Int], _ q: [String]) -> [Int] {
        guard q.count > 1 else { return a }
        return a.filter { i in
            var x = all[i].father, k = 1
            while x >= 0, k < q.count { let w = q[k]; if all[x].key == w || (k == q.count - 1 && all[x].key.hasPrefix(w)) { k += 1 }; x = all[x].father }
            if k == q.count { return true }
            // behind the oldest ancestor: the names on his plate, or the name of the family
            let plate = Set(Letters.words(family.founder) + Letters.words(family.title)); return k > 0 && q[k...].allSatisfy { $0.split(separator: " ").allSatisfy { plate.contains(String($0)) } }
        }
    }
    private func order(_ a: [Int]) -> [Person.ID] {
        guard let m = family.me, family.contains(m) else { return a.sorted { (all[$0].level, $0) < (all[$1].level, $1) }.map { all[$0].id } }
        // distance to me without building every relation
        var mine: [Person.ID: Int] = [m: 0]; for (i, p) in family.ancestors(of: m).enumerated() { mine[p.id] = i + 1 }
        func far(_ i: Int) -> (Int, Int) { var x = i, d = 0; while x >= 0 { if let u = mine[all[x].id] { return (u + d, u) }; d += 1; x = all[x].father }; return (Int.max, 0) }
        return a.map { ($0, far($0)) }.sorted { ($0.1.0, $0.1.1, $0.0) < ($1.1.0, $1.1.1, $1.0) }.map { all[$0.0].id }
    }

    /// Ready lines for the page "Search".
    public func hits(_ query: String, _ l: Language, limit: Int = 200) -> [Hit] { hits(Array(ids(query).prefix(limit)), l) }
    public func hits(_ ids: [Person.ID], _ l: Language) -> [Hit] {
        let t = Lineage.distinct(ids, in: family, l)
        return ids.compactMap { id in
            guard let p = family[id] else { return nil }
            let late = p.passedAway ? Text3(ar: p.sex == .male ? "رحمه الله" : "رحمها الله", tr: "Rahmetli", en: "Deceased")[l] : ""
            var rel = family.me.flatMap { Kinship($0, id, in: family) }?.inList(l) ?? ""; if late.isEmpty { rel = Grammar.sentence(rel, l) }
            let g = family.generation(of: id)
            return Hit(id: id, lineage: t[id] ?? p.name, relation: [late, rel].filter { !$0.isEmpty }.joined(separator: " · "), generation: Text3(ar: Grammar.generation(g, .ar), tr: "\(g). kuşak", en: "Generation \(g)")[l], passedAway: p.passedAway)
        }
    }
    /// «تسعة باسم ناصر», «ثلاث باسم نورة», "Altı Nasuh var", "Nine people named Nasir". `women`: all of them are women; nil: as far as the name says so.
    public static func heading(_ n: Int, _ name: String, _ l: Language, women: Bool? = nil) -> String {
        let name = Letters.clean(name); if n == 0 { return Text3(ar: "لا أحد باسم \(name)", tr: "\(name) bulunamadı", en: "Nobody named \(name)")[l] }
        let she = l == .ar && (women ?? Grammar.isWoman(name)), w = she && n <= 10 ? ["", "واحدة", "اثنتان", "ثلاث", "أربع", "خمس", "ست", "سبع", "ثمانٍ", "تسع", "عشر"][n] : Grammar.sentence(Grammar.numberWord(n, l), l)
        return Text3(ar: "\(w) باسم \(name)", tr: "\(w) \(name) var", en: n == 1 ? "One person named \(name)" : "\(w) people named \(name)")[l]
    }
}

/// Two entries that may be the same person. Only a hint; merging is up to the user.
public struct DuplicatePair: Identifiable, Hashable, Sendable {
    public enum Reason: Sendable { case sameFather, similarName, sameLineage }
    public let first: Person.ID, second: Person.ID, reason: Reason
    public var id: String { "\(first)-\(second)" }
    public func text(in f: Family, _ l: Language) -> String {
        let a = Lineage.text(first, in: f, l, names: 3)
        switch reason {
        case .sameFather: return Text3(ar: "«\(a)» مكتوب مرتين تحت الأب نفسه", tr: "“\(a)” aynı babanın altında iki kez yazılı", en: "“\(a)” is written twice below the same father")[l]
        case .similarName: return Text3(ar: "«\(f[first]?.name ?? "")» و«\(f[second]?.name ?? "")» \(f[first]?.sex == .female ? "أختان باسمين متقاربين" : "أخوان باسمين متقاربين")", tr: "“\(f[first]?.name ?? "")” ve “\(f[second]?.name ?? "")” kardeş, isimleri de çok benziyor", en: "“\(f[first]?.name ?? "")” and “\(f[second]?.name ?? "")” are siblings with almost the same name")[l]
        case .sameLineage: return Text3(ar: "«\(a)» مكتوب في فرعين", tr: "“\(a)” iki ayrı dalda yazılı", en: "“\(a)” is written in two branches")[l]
        }
    }

    public static func find(in f: Family, limit: Int = 200) -> [DuplicatePair] {
        let all = f.allPeople; var o: [DuplicatePair] = []; let key = Dictionary(uniqueKeysWithValues: all.map { ($0.id, Letters.key($0.name)) })
        for p in all {
            let c = f.children(of: p.id); guard c.count > 1 else { continue }
            for i in c.indices { for j in (i + 1)..<c.count where c[i].sex == c[j].sex {
                let a = key[c[i].id]!, b = key[c[j].id]!
                if a == b { o.append(DuplicatePair(first: c[i].id, second: c[j].id, reason: .sameFather)) }
                else if min(a.count, b.count) > 4, Letters.distance(a, b, limit: 1) <= 1, same(f, key, c[i].id, c[j].id) >= 1 { o.append(DuplicatePair(first: c[i].id, second: c[j].id, reason: .similarName)) }
            }; if o.count >= limit { return o } }
        }
        // the same father and son in two branches, with children both know
        var lines: [String: [Person.ID]] = [:]
        for p in all { if let q = f.father(of: p.id), f.childIDs(of: p.id).count > 1 { lines[key[p.id]! + "<" + key[q.id]!, default: []].append(p.id) } }
        for (_, g) in lines.sorted(by: { $0.value[0] < $1.value[0] }) where g.count > 1 && g.count < 60 {
            for i in g.indices { for j in (i + 1)..<g.count where f[g[i]]!.father != f[g[j]]!.father && same(f, key, g[i], g[j]) >= 2 { o.append(DuplicatePair(first: g[i], second: g[j], reason: .sameLineage)); if o.count >= limit { return o } } }
        }
        return o
    }
    /// Children with the same names.
    private static func same(_ f: Family, _ key: [Person.ID: String], _ a: Person.ID, _ b: Person.ID) -> Int { let x = Set(f.childIDs(of: a).map { key[$0]! }); return f.childIDs(of: b).filter { x.contains(key[$0]!) }.count }
}
