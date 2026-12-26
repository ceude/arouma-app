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
    /// The word each of them was called by, and whose child the last one was: «abim», «abimin».
    var words: [Int: String] = [:], owner = ""
    /// Some of the words say «my».
    var spoken = false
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
                let seg = t[i...].prefix { !($0.isSeparator || $0.isColon || $0.isWord && Words.conj.contains($0.key)) }, w = Array(seg.prefix { $0.isWord }), said = seg.dropFirst(w.count)          // "Mehmet amcam (öğretmen)"
                if w.count > 1, w.count < 5, let l = w.last, l.isWord, !l.genitive, w.dropLast().allSatisfy({ $0.isWord && !$0.genitive && !TurkishWords.opens($0.key) }), let r = TurkishWords.relation([l.key], bare: false), r.speaker == .mine, !said.contains(where: \.isWord) { items.append(KinItem(relation: r, names: w.dropLast() + said)); i += seg.count; start = false; continue }
            }
            let x = t[i]
            // "Dedem Mustafa babam Ömer"
            if !start, x.isWord, let l = items.last?.names.last(where: \.isWord), !l.genitive, known(l.key), !(items.last!.names.last!.isSeparator || items.last!.names.last!.isColon), i + 1 < t.count, t[i + 1].isWord, known(t[i + 1].key), let r = TurkishWords.relation([x.key], bare: false), r.speaker == .mine, !r.path.isEmpty, items[items.count - 1].relation.speaker == .mine { start = true; continue }
            start = x.isSeparator || x.isWord && Words.conj.contains(x.key) || x.genitive || x.isColon; owned = x.genitive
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
        guard t.contains(where: { $0.isWord && TurkishWords.opens($0.key) }), !(family.language == .en && t.contains { $0.key == "ben" }) else { endOfHis(t); backToHim(t, m); return t }
        if let k = kidsOfKin(t, m, s) { return k }
        guard case (let who, var items)? = kinItems(t) else { backToHim(t, m); return withoutKin(t, s) }
        func isKid(_ x: Token) -> Bool { x.isWord && (Words.turkishKid.contains(x.key) || Words.kids[x.key] != nil) }
        if who.contains(where: isKid) || items.contains(where: { $0.names.contains(where: isKid) }) || items.dropFirst().contains(where: { !$0.relation.several && $0.relation.path == "C" })
            // "Amcam Halit, çocukları: Suat ve Fahri": his, not mine
            || items.count > 1 && !Kin.isLine(items[0].relation.path) && items[1].relation.path == "C" && items[1].relation.speaker != .mine { return withoutKin(t, s) }
        let onlyKids = items.allSatisfy { $0.relation.path == "C" && $0.relation.speaker != .mine }
        // "Çocukları: …" alone goes on with the person of the line before
        if who.isEmpty, onlyKids, items[0].relation.several || kin[.his]?.head == nil {
            backToHim(t, m); return t
        }
        // "Çocuklarım: …" of a writer who named nobody else
        if who.isEmpty, items.count == 1, items[0].relation.path == "C", items[0].relation.several, kin[.mine] == nil, !(speaks && items[0].relation.speaker == .mine) { return t }
        // «Torunları: …» of the man the last list was about
        if who.isEmpty, items.count == 1, items[0].relation.path == "CC", items[0].relation.speaker != .mine, kin[.his]?.head == nil { return t }
        if who.isEmpty, items.count == 1, items[0].relation.path == "S", items[0].relation.speaker != .mine { return t }
        if who.isEmpty, items.count == 1, items[0].relation.path == "FC", items[0].relation.speaker == .his, !items[0].last, brothersOf(items[0], m) { return nil }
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
                kin[.his] = seed(meant(items[0], e))
                // "Emre, Murat" and below "Babası: Kemal"
                if recent.count > 1, recent.contains(e), recent.allSatisfy({ reading.entries[$0].father == nil && (reading.entries[$0].line == reading.entries[e].line || brood.contains($0)) }) { kin[.his]!.at[""] = recent }
            }
            else if items.allSatisfy({ $0.relation.path == "M" }), lastListed != nil { return t }
            else { kin[.his] = Kin() }
        }
        if kin[key] == nil { kin[key] = Kin() }
        if key == .mine, items.contains(where: { $0.relation.speaker == .mine }) { kin[key]!.spoken = true }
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
                guard case .person(let p) = y else { if case .spaced(let u) = y { if r.several, u.count > 1 { for w in u { made.append(place(Mention(name: w), r, &key, m, ofHead: ofHead)) }; continue }; made.append(place(Mention(name: u.joined(separator: " ")), r, &key, m, ofHead: ofHead)) } else { skip(names.map(\.text).joined(separator: " "), .unclear) }; continue }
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
    /// "Ali / Babası: Hasan / Çocukları: Can, Cem", «سعد / أبوه: فهد / عياله: …»: the children of the one all these lines are about.
    private mutating func backToHim(_ t: [Token], _ m: Mark) {
        guard m.style == .none, let f = t.first, f.isWord, TurkishWords.severalKids.contains(f.key) || Words.kids[f.key].map({ $0.form == .possessive && !$0.grand }) ?? false else { return }
        // «سعد بن فهد / إخوانه: / ناصر / بدر / عياله: …»
        if let e = card, let i = stack.lastIndex(where: { $0.label && $0.entry == reading.entries[e].father }) { card = nil; stack.removeSubrange(i...); push(m, e); stack[stack.count - 1].alone = true; return }
        guard let h = kin[.his], !h.sheet, !h.latest.isEmpty, Kin.isLine(h.latest), let e = h.at[""]?.only ?? (h.latest == "FF" ? h.at["F"]?.only : nil), stack.last?.entry == h.at[h.latest]?.only,
              !t.contains(where: { $0.isWord && $0.key == Letters.key(reading.entries[e].name) }) else { return }
        push(m, e); stack[stack.count - 1].alone = true
    }
    /// "Mehmet amcam: Kemal, Selin", "Amcam Mehmet (Kemal, Selin)": his children, not uncles as well.
    private mutating func kidsOfKin(_ t: [Token], _ m: Mark, _ s: String) -> [Token]? {
        guard let c = t.firstIndex(where: { !$0.isWord }), c > 1, c < 6 else { return nil }
        var names = Array(t[(c + 1)...])
        if case .group(let g) = t[c].kind { guard names.isEmpty, g.contains(where: \.isSeparator), let b = inBrackets(g) else { return nil }; names = b.names } else if !t[c].isColon { return nil }
        guard names.contains(where: { $0.isWord && known($0.key) }), !names.contains(where: { $0.isColon || $0.isWord && (TurkishWords.opens($0.key) || Words.turkishKid.contains($0.key) || Words.kids[$0.key] != nil) }) else { return nil }
        let w = t[..<c].map(\.key), a = TurkishWords.relation(w, bare: false), b = TurkishWords.relation([w[c - 1]], bare: false)
        guard let r = a ?? b, r.speaker == .mine, r.isOurs, !r.several, !r.path.isEmpty, case var who = a != nil ? Array(t[r.end..<c]) : Array(t[..<(c - 1)]), !who.isEmpty, !who.contains(where: { $0.genitive || TurkishWords.opens($0.key) || Words.turkishKid.contains($0.key) || TurkishWords.called.contains($0.key) }), known(who[0].key) else { return nil }
        // «جدي مبارك خلف: عيسى وجاسم»
        var line = Array(t[..<c]); if who.count > 1, who.last!.key == "خلف" { who.removeLast(); if a != nil { line.removeLast() } else { line.remove(at: c - 2) } }
        guard kinLine(line, m, s) == nil else { return nil }
        who[who.count - 1].genitive = true; return who + [kids(nil), Token(kind: .colon)] + names
    }
    /// «سعد بن فهد / عياله: … / إخوانه: ناصر، بدر»: sons of فهد. Whose brothers they are the lines above tell.
    private mutating func brothersOf(_ x: KinItem, _ m: Mark) -> Bool {
        guard x.open, m.style == .none, kin[.his] == nil, var i = stack.lastIndex(where: { !$0.child && $0.indent <= m.indent }) else { return false }
        if i > 0, stack[i - 1].label, stack[i - 1].open, stack[i - 1].indent == m.indent { i -= 1 }          // behind the list of his children
        guard stack[i].entry >= 0, let f = reading.entries[stack[i].entry].father, case let e = stack[i].entry else { return false }
        let names = trimmed(x.names); stack.removeSubrange(stack.firstIndex { $0.entry == e }!...)
        if names.isEmpty { push(m, f, open: true, label: true, sex: x.relation.sex); card = e } else { list(names, father: f, sex: x.relation.sex, line: current); push(m, e); stack[stack.count - 1].alone = true }
        return true
    }
    /// The person with his fathers as far as they are known.
    private func seed(_ e: Int) -> Kin {
        var k = Kin(), a: Int? = e, p = ""
        while let i = a, p.count < 6 { k.at[p] = [i]; a = reading.entries[i].father; p += "F" }
        return k
    }
    /// «بدر بن فهد بن سعد / وله: فهد / أخوه سعد بن فهد»: his father's name tells whose brother he is.
    private func meant(_ x: KinItem, _ e: Int) -> Int {
        guard ["FC", "FFC"].contains(x.relation.path), case .person(let p)? = chunks(trimmed(x.names)).only, let u = p.up.first else { return e }
        let up = Relation.parent(x.relation.path)
        return ([e] + stack.reversed().map(\.entry).filter { $0 >= 0 } + (reading.entries.first.map { [$0.id] } ?? [])).first { c in seed(c).at[up]?.only.map { Letters.key(reading.entries[$0].name) == u.key } ?? false } ?? e
    }
    private mutating func place(_ p0: Mention, _ r: Relation, _ k: inout Relation.Speaker, _ m: Mark, ofHead: Bool) -> Int {
        var p = p0; p.sex = p.sex ?? r.sex
        if ofHead, let h = kin[k]!.head { return add(p, below: h) }
        let single = Kin.isLine(r.path)
        if let q = kin[k]!.at[r.path] {
            if let e = q.first(where: { Letters.key(reading.entries[$0].name) == p.key }) {
                // «فارس بن محمد / أبوه محمد بن فارس»
                if single, let u = p.up.first, reading.entries[e].father == nil { reading.entries[e].father = reference(u, p.up.dropFirst()); forefathers(e, r.path, k) }
                _ = enter(m); note(p, e); return e
            }
            // a second father: the next family begins
            // «الجد: هزاع / الأب: زايد / … / الجد: هزاع / الأب: طحنون»: another son of the same grandfather
            if single { let f = r.path + "F", same = kin[k]!.latest == f ? kin[k]!.at[f] : nil; close(k); kin[k] = Kin(); if let g = same { kin[k]!.at[f] = g } }
        }
        // «Babam Kemal» is one of «Dedemin çocukları: Kemal, Orhan»
        let up = Relation.parent(r.path)
        for (q, l) in kin[k]!.at where q != r.path && Relation.parent(q) == up { if single || Kin.isLine(q), let e = l.first(where: { Letters.key(reading.entries[$0].name) == p.key }) { kin[k]!.at[r.path, default: []].append(e); _ = enter(m); note(p, e); if single { kin[k]!.head = e }; return e } }
        // "Dedem Arif. Çocukları Sami, Hulusi. Babam Sami."
        if p.up.isEmpty, single || r.path == up + "C", let g = kin[k]!.at[up]?.only, case let g = reading.meant[g] ?? g, let e = reading.entries.first(where: { !$0.isReference && $0.father == g && Letters.key($0.name) == p.key })?.id { kin[k]!.at[r.path, default: []].append(e); _ = enter(m); note(p, e); if single { kin[k]!.head = e }; return e }
        let i = enter(m); var f = father(i)
        if r.speaker == .his, ["FC", "FFC"].contains(r.path), let e = f.id, let q = kin[k]!.at[up]?.only, q != e { f = (nil, nil, nil) }
        // «عيال عمي فهد: / سعد، ماجد» and then «جدي: محمد»: the list has ended
        if r.speaker == .mine, let e = f.id, let q = kin[k]!.at.first(where: { $0.value.contains(e) })?.key, Relation.parent(r.path) != q { f = (nil, nil, nil) }
        let other = single && p.up.isEmpty && isCousin(p.key, r.path, k), e = single && !r.path.isEmpty && f.id == nil && p.up.isEmpty && !other ? store(p, father: nil, reference: true) : add(p, below: f.id, sex: f.sex, mother: f.mother)
        if other { namesake[p.key] = (e, line); reading.others.insert(e) }
        if r.direct, r.path.hasSuffix("CC"), reading.entries[e].father == nil {
            let up = Relation.parent(r.path); defer { kin[k]!.owner = r.owner }
            // «abimin çocukları»: of the one who was called «abim»
            let all = kin[k]!.at[up] ?? [], same = all.filter { kin[k]!.words[$0] == r.owner }, near = same.isEmpty ? all.filter { x in r.ownerSex.map { s in reading.entries[x].sex.map { $0 == s } ?? true } ?? true } : same
            let latest = kin[k]!.latest, line = near.last.map { reading.entries[$0].line }
            var f = near.only
            if f == nil, latest == up, near.last == all.last { f = near.filter { reading.entries[$0].line == line }.only }
            if f == nil, latest == r.path, kin[k]!.owner == r.owner { f = kin[k]!.at[r.path]?.last.flatMap { reading.entries[$0].father } }
            if let f = f { reading.entries[e].father = f; if named["\(f)|\(p.key)"] == nil { named["\(f)|\(p.key)"] = e } }
        }
        kin[k]!.words[e] = r.word
        kin[k]!.at[r.path, default: []].append(e); if single { kin[k]!.head = e }; if reading.entries[e].isReference { kin[k]!.placed.insert(e) }; ownKin.insert(e)
        // «انا محمد بن خالد بن سعد» names his forefathers as well
        if single { forefathers(e, r.path, k) }
        return e
    }
    private mutating func forefathers(_ e: Int, _ path: String, _ k: Relation.Speaker) { var a = reading.entries[e].father, q = path + "F"; while let i = a, q.count < 4 { if kin[k]!.at[q] == nil { kin[k]!.at[q] = [i] }; a = reading.entries[i].father; q += "F" } }
    /// «عمي خالد عياله سعود وفهد» and then «ابوي سعود»: my father is no son of my uncle, they have the same name.
    func isCousin(_ key: String, _ path: String, _ k: Relation.Speaker) -> Bool {
        guard ["F", "FF", "FFC"].contains(path), k == .mine, kin[k] != nil || cousins != nil, !(kin[k]?.at[path] ?? []).contains(where: { Letters.key(reading.entries[$0].name) == key }) else { return false }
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
        // "Emre / Babam Kemal / Dedem Hasan": the writer began with himself
        if let i = closed.indices.first(where: { closed[$0].at[""] == nil && closed[$0].at["FF"]?.count == 1 && !(closed[$0].at["F"] ?? []).isEmpty }), closed[i].spoken, let f = closed[i].at["F"]?.only, let e = reading.entries.first, !e.isReference, e.father == nil, e.grandfather == nil, reading.peers[e.id] == nil, !reading.entries.contains(where: { $0.father == e.id }), !closed[i].at.values.contains(where: { l in l.contains(e.id) || l.contains { Letters.key(reading.entries[$0].name) == Letters.key(e.name) } }), reading.entries.dropFirst().first.map({ $0.line > e.line }) ?? false {
            reading.entries[e.id].father = f; closed[i].at[""] = [e.id]
        }
        for b in closed {
            for (p, w) in b.wives {
                var used = false
                if let f = b.at[p]?.only, let x = w.only { for i in reading.entries.indices where reading.entries[i].father == f { if reading.entries[i].mother == nil { reading.entries[i].mother = x.name }; used = used || reading.entries[i].mother == x.name } }
                if !used { for x in w where !x.told { let l = line; line = x.line; skip(x.name, .wife); line = l } }
            }
            // «عيال عمي سعد: فهد / عيال عمي فهد: سعد»: two brothers, and each has called a son after the other
            if b.at["FF"] == nil, let u = b.at["FFC"], u.count > 1 { for e in u where reading.entries[e].father == nil && reading.entries.contains(where: { x in x.id != e && Letters.key(x.name) == Letters.key(reading.entries[e].name) && x.father.map(u.contains) ?? false }) { reading.others.insert(e); reading.headings.remove(e); reading.entries[e].isReference = false } }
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
