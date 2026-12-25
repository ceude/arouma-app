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

    /// Ids that fit, best and nearest first.
    public func ids(_ query: String) -> [Person.ID] {
        let q = NameSearch.names(query); guard let first = q.first, !first.isEmpty else { return [] }
        // exactly this name; then names that begin like it; then names with one letter changed
        let exact = byKey[first] ?? []
        var found = filter(exact, q)
        if q.count == 1 {
            var seen = Set(found)
            let begins = byKey.keys.filter { $0 != first && ($0.hasPrefix(first) || $0.split(separator: " ").dropFirst().contains { $0.hasPrefix(first) }) }.sorted().flatMap { byKey[$0]! }
            let more = begins.filter { seen.insert($0).inserted }
            // no family list needs thousands of half fitting names
            return order(found) + order(more).prefix(300)
        }
        if found.isEmpty {
            // «ناصر راشد» or a double name like «محمد علي»
            let n = first.unicodeScalars.count
            if n > 2 { found = filter(byKey.keys.filter { Letters.distance($0, first, limit: 1) <= 1 }.sorted().flatMap { byKey[$0]! }, q) }
        }
        return order(found)
    }
    /// Without any hit: names written almost like it.
    public func similar(_ query: String) -> [Person.ID] {
        guard let n = NameSearch.names(query).first, n.unicodeScalars.count > 2 else { return [] }
        return order(byKey.keys.filter { $0 != n && Letters.distance($0, n, limit: 1) <= 1 }.sorted().flatMap { byKey[$0]! })
    }
    /// The name and the names of the fathers, nearest first. Understands «ناصر بن راشد», «ناصر راشد», "Raşit oğlu Nasuh", "Nasir son of Rashid".
    static func names(_ query: String) -> [String] {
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
            return Hit(id: id, lineage: t[id] ?? p.name, relation: [late, rel].filter { !$0.isEmpty }.joined(separator: " · "), generation: Text3(ar: "الجيل \(g)", tr: "\(g). kuşak", en: "Generation \(g)")[l], passedAway: p.passedAway)
        }
    }
    /// «تسعة باسم ناصر», "Altı Nasuh var", "Nine people named Nasir"
    public static func heading(_ n: Int, _ name: String, _ l: Language) -> String {
        let name = Letters.clean(name); if n == 0 { return Text3(ar: "لا أحد باسم \(name)", tr: "\(name) bulunamadı", en: "Nobody named \(name)")[l] }
        let w = Grammar.sentence(Grammar.numberWord(n, l), l)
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
