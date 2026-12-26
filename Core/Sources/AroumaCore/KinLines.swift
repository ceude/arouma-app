import Foundation

/// Lines that say how somebody stands to the writer or to one person: "Babam Kemal", "Dedem: Hüseyin", "Baba Adı: KEMAL",
/// "Emre, babası Kemal, dedesi Hüseyin", "Kemal'in kardeşi Orhan". Each name gets the place its word gives it; the order of the lines does not matter.
struct Kin {
    /// Way from the writer (or the one the lines are about) → entries.
    var at: [String: [Int]] = [:]
    /// Way of a man → his wives, who become the mother of his children.
    var wives: [String: [(name: String, line: Int, told: Bool)]] = [:]
    /// The last man whose children can follow.
    var head: Int?
    /// Forefathers who were first named by such a line.
    var placed: Set<Int> = []
    /// Way of the person named last, for "Onun babası …" on the next line. `sheet`: only labels such as "Baba:", «الأب:» made it.
    var latest = "", sheet = true
    static func isLine(_ p: String) -> Bool { p.allSatisfy { $0 == "F" } }
}

extension TextReader {
    struct KinItem { var relation: Relation, names: [Token], open = false, last = false }

    /// Finds the relations in a line. `who`: the words before the first one, e.g. the person they belong to.
    private func kinItems(_ t: [Token]) -> (who: [Token], items: [KinItem])? {
        var who: [Token] = [], items: [KinItem] = [], i = 0, start = true, owned = false
        func words(_ k: Int) -> [String] { t[k...].prefix { $0.isWord }.map(\.key) }
        while i < t.count {
            if start {
                var j = i, ofLast = false
                while j < t.count, t[j].isNumber || t[j].isWord && (Words.fill[t[j].key] != nil || TurkishWords.pronoun.contains(t[j].key)) { ofLast = ofLast || TurkishWords.pronoun.contains(t[j].key); j += 1 }
                if j < t.count, t[j].isWord, let r = TurkishWords.relation(words(j), bare: true) {
                    let e = j + r.end, sign = e < t.count && (t[e].isColon || t[e].isDash), alone = e >= t.count || t[e].isSeparator && !t[e].isDash
                    let plain = r.speaker == .bare || r.path.allSatisfy { $0 == "C" } && r.speaker == .his
                    if plain ? !owned && (sign || bareRoles && i == 0 && !alone) : true { items.append(KinItem(relation: r, names: [], open: e < t.count && t[e].isColon, last: ofLast || owned && !items.isEmpty && r.speaker == .his)); i = e; if sign { i += 1 }; start = false; continue }
                }
                // "Ahmet amcam", "Emre ben"
                let seg = t[i...].prefix { !($0.isSeparator || $0.isColon || $0.isWord && Words.conj.contains($0.key)) }, w = Array(seg)
                if w.count > 1, w.count < 5, let l = w.last, l.isWord, !l.genitive, w.dropLast().allSatisfy({ $0.isWord && !$0.genitive && !TurkishWords.opens($0.key) }), let r = TurkishWords.relation([l.key], bare: false), r.speaker == .mine { items.append(KinItem(relation: r, names: w.dropLast())); i += w.count; start = false; continue }
            }
            let x = t[i]; start = x.isSeparator || x.isWord && Words.conj.contains(x.key) || x.genitive || x.isColon; owned = x.genitive
            if items.isEmpty { who.append(x) } else { items[items.count - 1].names.append(x) }
            i += 1
        }
        return items.isEmpty ? nil : (who, items)
    }
    private func trimmed(_ t: [Token]) -> [Token] {
        var a = t[...]
        while let f = a.first, f.isSeparator || f.isColon || f.isNumber || f.isWord && (TurkishWords.between.contains(f.key) || TurkishWords.called.contains(f.key) || Words.conj.contains(f.key)) { a.removeFirst() }
        // "Dedemiz Hamdi Trabzon'dan gelmiş, 5 kardeştiler": the rest tells about him
        if let j = a.indices.dropFirst().first(where: { a[$0].isWord && (a[$0].text.contains("'") || Words.story.contains(a[$0].key) || Words.siblings.contains(a[$0].key)) }) { a = a[..<j] }
        while let l = a.last, l.isSeparator || l.isColon || l.isNumber || l.isWord && (Words.conj.contains(l.key) || TurkishWords.were.contains(l.key)) { a.removeLast() }
        return Array(a)
    }

    /// Reads such a line whole, or takes the relations out of a heading: "Babam Hüseyin'in çocukları: ben Emre, kardeşim Murat". nil: the line is done.
    mutating func kinLine(_ t0: [Token], _ m: Mark, _ s: String) -> [Token]? {
        var t = t0
        // "Babam Suat, çocukları: ben Fahri ve Mehmet": «ben» is no part of his name
        if family.language != .en, let i = t.firstIndex(where: { $0.isWord && $0.key == "ben" }), i > 1, i + 1 < t.count, t[i - 1].isColon || t[i - 1].isSeparator || Words.conj.contains(t[i - 1].key), t[..<i].contains(where: { Words.turkishKid.contains($0.key) }),
           t[i + 1].isWord, !t[i + 1].genitive, !Words.conj.contains(t[i + 1].key), !t[(i + 1)...].contains(where: { TurkishWords.opens($0.key) }) { mentioned.append(("", t[i + 1].key)); t.remove(at: i) }
        guard t.contains(where: { $0.isWord && TurkishWords.opens($0.key) }), !(family.language == .en && t.contains { $0.key == "ben" }) else { endOfHis(t); return t }
        guard case (let who, var items)? = kinItems(t) else { return withoutKin(t, s) }
        func isKid(_ x: Token) -> Bool { x.isWord && (Words.turkishKid.contains(x.key) || Words.kids[x.key] != nil) }
        if who.contains(where: isKid) || items.contains(where: { $0.names.contains(where: isKid) }) || items.dropFirst().contains(where: { !$0.relation.several && $0.relation.path == "C" })
            // "Amcam Halit, çocukları: Suat ve Fahri": his, not mine
            || items.count > 1 && !Kin.isLine(items[0].relation.path) && items[1].relation.path == "C" && items[1].relation.speaker != .mine { return withoutKin(t, s) }
        let onlyKids = items.allSatisfy { $0.relation.path == "C" && $0.relation.speaker != .mine }
        // "Çocukları: …" alone goes on with the person of the line before
        if who.isEmpty, onlyKids, items[0].relation.several || kin[.his]?.head == nil { return t }
        // "Çocuklarım: …" of a writer who named nobody else
        if who.isEmpty, items.count == 1, items[0].relation.path == "C", items[0].relation.several, kin[.mine] == nil, !(speaks && items[0].relation.speaker == .mine) { return t }
        // «Torunları: …» of the man the last list was about
        if who.isEmpty, items.count == 1, items[0].relation.path == "CC", items[0].relation.speaker != .mine, kin[.his]?.head == nil { return t }
        if who.isEmpty, items.count == 1, items[0].relation.path == "S", items[0].relation.speaker != .mine { return t }
        var key = items.contains { $0.relation.speaker == .mine } || kin[.his] == nil && kin[.mine] != nil && items.allSatisfy { $0.relation.speaker == .bare } ? Relation.Speaker.mine : .his
        // "Dedem Hasan" and then "Onun babası Süleyman", "Babası Süleyman": the way goes on from the one named last
        var base = ""
        if who.isEmpty, items[0].last || key == .his && kin[.his] == nil && items[0].relation.speaker == .his, let k = kin[.his] != nil ? Relation.Speaker.his : kin[.mine] != nil ? .mine : nil, k == .his ? items[0].last : !onlyKids {
            key = k; base = kin[k]!.latest; items[0].last = false
        }
        // "Father: …", "Uncles: …" and then "Me: …"
        if key == .mine, kin[.mine] == nil, let h = kin[.his], h.sheet, h.at[""] == nil { kin[.mine] = h; kin[.his] = nil }
        let whoWords = trimmed(who)
        if !whoWords.isEmpty {
            // "Emre, babası Kemal", "Emre'nin babası Kemal"; otherwise the words before are no person
            guard key == .his, case let c = chunks(whoWords), c.count == 1, case .person(let p) = c[0] else { return items.contains { $0.relation.isWife } ? t : withoutKin(t, s) }
            if items.allSatisfy({ $0.relation.path == "S" }) { return t }
            let genitive = whoWords.last { $0.isWord }?.genitive ?? false
            close(.his)
            var e = genitive ? reading.entries.last { Letters.key($0.name) == p.key }?.id : nil
            if e == nil { let i = enter(m), f = father(i); let n = add(p, below: f.id, sex: f.sex, mother: f.mother); push(m, n); e = n }
            kin[.his] = seed(e!)
        } else if key == .his, kin[.his] == nil {
            if items.contains(where: { $0.relation.speaker == .his && !$0.relation.path.isEmpty || $0.relation.speaker == .bare && Kin.isLine($0.relation.path) }), let e = lastListed, items[0].relation.speaker == .his || reading.entries[e].father == nil {
                kin[.his] = seed(e)
                // "Emre, Murat" and below "Babası: Kemal"
                if recent.count > 1, recent.contains(e), recent.allSatisfy({ reading.entries[$0].father == nil && (reading.entries[$0].line == reading.entries[e].line || brood.contains($0)) }) { kin[.his]!.at[""] = recent }
            }
            else if items.allSatisfy({ $0.relation.path == "M" }), lastListed != nil { return t }
            else { kin[.his] = Kin() }
        }
        if kin[key] == nil { kin[key] = Kin() }
        var last = base; kin[key]!.sheet = kin[key]!.sheet && items.allSatisfy { $0.relation.speaker == .bare }
        for x in items {
            var r = x.relation; if x.last { r.path = Relation.shorter(last + r.path) } else if !base.isEmpty { r.path = Relation.shorter(base + r.path) }
            // "Baba: Kemal" and in the same line "Çocuklar: …"
            let ofHead = r.path == "C" && r.speaker != .mine && kin[key]!.at[""] == nil
            let names = trimmed(x.names), c = chunks(names)
            if names.isEmpty || c.isEmpty {
                if x.open, x.names.isEmpty, r.several { _ = enter(m, heading: true); push(m, kin[key]!.at[Relation.parent(r.path)]?.first ?? -1, open: true, label: true, sex: r.sex) } else { skip(s, .noName) }
                continue
            }
            var made: [Int] = []
            for y in c {
                guard case .person(let p) = y else { if case .spaced(let u) = y { made.append(place(Mention(name: u.joined(separator: " ")), r, &key, m, ofHead: ofHead)) } else { skip(names.map(\.text).joined(separator: " "), .unclear) }; continue }
                // "Babam çok iyi bir insandı" names nobody
                if p.name.split(separator: " ").count > 2, p.name.first?.isLowercase ?? false, !holdsNames(p.name) { skip(s, .notNames); return nil }
                if r.isWife { wife(p.name, of: r.path.last == "S" ? String(r.path.dropLast()) : String(r.path.dropLast()) + "F", key, told: r.path.last == "S"); continue }
                if !r.isOurs { skip(names.map(\.text).joined(separator: " "), r.path.hasSuffix("CS") ? .wife : .mothersSide); break }
                // "Babam Kemal, Orhan": a second name nobody can place
                if !made.isEmpty, Kin.isLine(r.path) { brothers([add(p, below: nil)]); continue }
                made.append(place(p, r, &key, m, ofHead: ofHead))
            }
            last = r.path
            if !made.isEmpty { push(m, made.count == 1 ? made[0] : -1); kin[key]!.latest = r.path }
        }
        link(key)
        // "Dede: Hasan", «الأب: سعد», "Dedem Hasan" and below it plain names: his children
        if items.count == 1, let r = items.first?.relation, !r.path.isEmpty, Kin.isLine(r.path), kin[key]?.at[""] == nil, let e = kin[key]?.at[r.path]?.only, r.speaker == .bare || r.speaker == .mine && reading.entries.count == 1, stack.last?.entry == e { eldest = e }
        return nil
    }
    /// The person with his fathers as far as they are known.
    private func seed(_ e: Int) -> Kin {
        var k = Kin(), a: Int? = e, p = ""
        while let i = a, p.count < 6 { k.at[p] = [i]; a = reading.entries[i].father; p += "F" }
        return k
    }
    private mutating func place(_ p0: Mention, _ r: Relation, _ k: inout Relation.Speaker, _ m: Mark, ofHead: Bool) -> Int {
        var p = p0; p.sex = p.sex ?? r.sex
        if ofHead, let h = kin[k]!.head { return add(p, below: h) }
        let single = Kin.isLine(r.path)
        if let q = kin[k]!.at[r.path] {
            if let e = q.first(where: { Letters.key(reading.entries[$0].name) == p.key }) { note(p, e); return e }
            // a second father: the next family begins
            if single { close(k); kin[k] = Kin() }
        }
        // «Babam Kemal» is one of «Dedemin çocukları: Kemal, Orhan»
        let up = Relation.parent(r.path)
        for (q, l) in kin[k]!.at where q != r.path && Relation.parent(q) == up { if single || Kin.isLine(q), let e = l.first(where: { Letters.key(reading.entries[$0].name) == p.key }) { kin[k]!.at[r.path, default: []].append(e); note(p, e); if single { kin[k]!.head = e }; return e } }
        let i = enter(m), f = father(i)
        let other = single && p.up.isEmpty && isCousin(p.key, r.path, k), e = single && !r.path.isEmpty && f.id == nil && p.up.isEmpty && !other ? store(p, father: nil, reference: true) : add(p, below: f.id, sex: f.sex, mother: f.mother)
        if other { namesake[p.key] = (e, line); reading.others.insert(e) }
        kin[k]!.at[r.path, default: []].append(e); if single { kin[k]!.head = e }; if reading.entries[e].isReference { kin[k]!.placed.insert(e) }; ownKin.insert(e)
        // «انا محمد بن خالد بن سعد» names his forefathers as well
        if r.path.isEmpty { var a = reading.entries[e].father, q = "F"; while let i = a, q.count < 4 { if kin[k]!.at[q] == nil { kin[k]!.at[q] = [i] }; a = reading.entries[i].father; q += "F" } }
        return e
    }
    /// «عمي خالد عياله سعود وفهد» and then «ابوي سعود»: my father is no son of my uncle, they have the same name.
    func isCousin(_ key: String, _ path: String, _ k: Relation.Speaker) -> Bool {
        guard path == "F" || path == "FF", k == .mine, kin[k] != nil || cousins != nil else { return false }
        let l = reading.entries.filter { !$0.isReference && Letters.key($0.name) == key }, uncles = Set(["FFC", "FC"].flatMap { kin[k]?.at[$0] ?? [] })
        return !l.isEmpty && l.allSatisfy { e in e.father.map { f in cousins != nil && f >= cousins! || uncles.contains(f) || uncles.contains { reading.entries[f].isReference && Letters.key(reading.entries[$0].name) == Letters.key(reading.entries[f].name) } } ?? false }
    }
    private mutating func wife(_ name: String, of path: String, _ k: Relation.Speaker, told: Bool) {
        kin[k]!.wives[path, default: []].append((name, line, told)); if told { skip(name, .wife) }
    }
    /// Gives everybody the father whose place is known by now.
    private mutating func link(_ k: Relation.Speaker) {
        guard let b = kin[k] else { return }
        for (p, l) in b.at { if let f = b.at[Relation.parent(p)]?.only { for e in l where e != f && reading.entries[e].father == nil && !isBelow(f, e) && !p.hasSuffix("CC") { reading.entries[e].father = f; if named["\(f)|\(Letters.key(reading.entries[e].name))"] == nil { named["\(f)|\(Letters.key(reading.entries[e].name))"] = e } } } }
    }
    private func isBelow(_ e: Int, _ f: Int) -> Bool { var a: Int? = e, n = 0; while let i = a, n < 10_000 { if i == f { return true }; a = reading.entries[i].father; n += 1 }; return false }
    /// Entry of somebody named by a relation, for «Kemal'in çocukları: …» further down.
    func kinEntry(_ key: String) -> Int? { let e = Set(kin.values.flatMap { $0.at.values.joined() }.filter { Letters.key(reading.entries[$0].name) == key }); return e.count == 1 ? e.first : nil }

    /// Ends one set of relations: what is still without a father is asked about together.
    mutating func close(_ k: Relation.Speaker) {
        guard let b = kin.removeValue(forKey: k) else { return }
        kin[k] = b; link(k); kin[k] = nil; closed.append(b)
    }
    mutating func closeKin() { close(.mine); close(.his) }
    /// After the last line: mothers, open questions.
    mutating func finishKin() {
        closeKin()
        for b in closed {
            for (p, w) in b.wives {
                var used = false
                if let f = b.at[p]?.only, let x = w.only { for i in reading.entries.indices where reading.entries[i].father == f { if reading.entries[i].mother == nil { reading.entries[i].mother = x.name }; used = used || reading.entries[i].mother == x.name } }
                if !used { for x in w where !x.told { let l = line; line = x.line; skip(x.name, .wife); line = l } }
            }
            var open: [String: [Int]] = [:]
            for (p, l) in b.at {
                let up = Relation.parent(p), f = b.at[up] ?? []
                let lost = l.filter { e in reading.entries[e].father == nil && !f.contains { isBelow($0, e) } }
                // «Torunlar»: children of one of his children
                if p == "CC", f.isEmpty, let h = b.at[""]?.only ?? b.head { for e in lost { reading.entries[e].grandfather = h }; continue }
                if !f.isEmpty, !lost.isEmpty { reading.either.append(.init(children: lost, fathers: f, open: true)) } else { open[up, default: []] += lost }
            }
            for l in open.values where l.count > 1 { brothers(l.sorted()) }
            for (p, l) in b.at where Kin.isLine(p) && !p.isEmpty { for e in l where b.placed.contains(e) {
                // only the first of the line is looked for in the tree; the others stand below him
                if reading.entries[e].father == nil, reading.entries.contains(where: { $0.father == e }) { reading.headings.insert(e) } else { reading.entries[e].isReference = false }
            } }
        }
        closed = []
    }
    /// A line of names ends what was said about one person.
    private mutating func endOfHis(_ t: [Token]) { if kin[.his] != nil, t.contains(where: \.isWord), kidsWord(t)?.at != 0 { close(.his) } }

    /// "Babam Hüseyin'in çocukları: ben Emre, kardeşim Murat" → "Hüseyin'in çocukları: Emre, Murat"
    private mutating func withoutKin(_ t: [Token], _ s: String) -> [Token] {
        var o: [Token] = [], i = 0, start = true
        while i < t.count {
            let x = t[i]
            if start, x.isWord, let r = TurkishWords.relation(t[i...].prefix { $0.isWord }.map(\.key), bare: false), r.speaker == .mine, i + r.end < t.count, t[i + r.end].isWord, !Words.turkishKid.contains(t[i + r.end].key), !Words.conj.contains(t[i + r.end].key) {
                i += r.end; mentioned.append((r.path, t[i].key)); start = false; continue
            }
            // "Ahmet amcamın çocukları"
            if !start, x.isWord, let l = o.last, l.isWord, !l.genitive, x.key.hasSuffix("min") || x.key.hasSuffix("mun"), let r = TurkishWords.relation([x.key, "adi"], bare: false), r.speaker == .mine { o[o.count - 1].genitive = true; mentioned.append((r.path, l.key)); i += 1; continue }
            start = x.isSeparator || x.isColon || x.genitive || x.isWord && (Words.conj.contains(x.key) || Words.turkishKid.contains(x.key)); o.append(x); i += 1
        }
        return withoutMe(o, s)
    }
    /// "Kemalin çocukları Murat, ben ve Elif": «ben» is nobody's name.
    private mutating func withoutMe(_ t: [Token], _ s: String) -> [Token] {
        guard family.language != .en, let i = t.firstIndex(where: { $0.isWord && ["ben", "sen", "kendim"].contains($0.key) }), t.contains(where: { $0.isWord && $0.key != t[i].key }) else { return t }
        func edge(_ k: Int) -> Bool { !t.indices.contains(k) || t[k].isSeparator || t[k].isColon || t[k].isWord && (Words.conj.contains(t[k].key) || Words.turkishKid.contains(t[k].key)) }
        // "çocukları: ben Fahri ve Mehmet"
        if t[i].key == "ben", edge(i - 1), !edge(i + 1), !t[i + 1].genitive { mentioned.append(("", t[i + 1].key)); var o = t; o.remove(at: i); return o }
        guard edge(i - 1), edge(i + 1) else { return t }
        skip(t[i].text, .noName); var o = t; o.remove(at: i)
        if i < o.count, i > 0, o[i].isSeparator || o[i].isWord && Words.conj.contains(o[i].key), !o[i - 1].isColon { o[i] = Token(kind: .comma) }
        return o
    }
    /// The people of «withoutKin» are found again when the line is read.
    mutating func rememberKin(from n: Int) {
        for (p, k) in mentioned where Relation(path: p, sex: nil, speaker: .mine).isOurs {
            guard let e = reading.entries.last(where: { $0.id >= n && Letters.key($0.name) == Letters.key(k) })?.id ?? kinEntry(Letters.key(k)) else { continue }
            if kin[.mine] == nil { kin[.mine] = Kin() }
            if !(kin[.mine]!.at[p] ?? []).contains(e), !Kin.isLine(p) || kin[.mine]!.at[p] == nil { kin[.mine]!.at[p, default: []].append(e) }
        }
        mentioned = []; if kin[.mine] != nil { link(.mine) }
    }
}
