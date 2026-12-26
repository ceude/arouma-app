import Foundation

/// The way Turkish families tell it: "Hüseyin'in eşi Fatma, çocukları …", "Ahmet + Fatma: Ali, Veli", "Hüseyin: 3 çocuk", "Mehmet'in Ahmet ve Ayşe adında iki çocuğu var".
/// Such a line is brought to the forms the reader knows («Hüseyin'in çocukları: …»). Wives are reported and become the mother of the children.
extension TextReader {
    func kids(_ x: Sex?) -> Token { let w = x == nil ? "çocukları" : x == .male ? "oğulları" : "kızları"; return Token(kind: .word, text: w, key: Letters.fold(w), blank: true) }
    private func isKid(_ x: Token) -> Bool { x.isWord && (Words.turkishKid.contains(x.key) || Words.kids[x.key] != nil) }
    private func says(_ x: some Sequence<Token>) -> Bool { x.contains { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) } }

    /// What only the whole text tells.
    mutating func lookAhead(_ lines: [Substring]) {
        var roles = Set<String>(), pairs = 0
        // of an Arabic line only a couple matters here; to cut every line twice would cost half of the reading
        var tally: [String: (sure: Int, open: Int, same: Int, at: [Int])] = [:], single: Set<Int> = []
        for l in lines.prefix(400) where l.count < 200 && (l.contains { "+&-–—/".contains($0) } || !Letters.hasArabic(String(l))) {
            let t = tokenizer.tokens(Mark(String(l)).rest)
            if !blankLists, let k = t.lastIndex(where: { $0.isColon || isKid($0) }), k > 0, t.count > k + 3, t[(k + 1)...].allSatisfy({ $0.isWord && known(Letters.key($0.text)) }), !Letters.hasArabic(t[k + 1].text) { blankLists = true }
            if let f = t.first, f.isWord, let r = TurkishWords.relation([f.key], bare: true), r.speaker == .bare { roles.insert(f.key) }
            if t.contains(where: isPlus), let c = couple(of: t), c.woman != nil { pairs += 1 }
            tallyPair(t, Mark(String(l)).indent, &tally, &single)
        }
        findOwners(lines)
        // «فهد (بدر، سلطان) / وليد (سعد)»: in such a list one name in brackets is a son as well
        bracketLists = lines.prefix(400).contains { l in
            guard l.count < 200, l.contains("("), !l.contains(":") else { return false }
            return tokenizer.tokens(Mark(String(l)).rest).contains { if case .group(let g) = $0.kind { return g.contains(where: \.isSeparator) && inBrackets(g) != nil }; return false }
        }
        // «سعد / فهد (بدر، سلطان) / وليد (ناصر)»: the one above, without brackets, is their father
        let l = lines.prefix(400).filter { !$0.allSatisfy(\.isWhitespace) }.map(String.init)
        if bracketLists, l.count > 2, case let f = tokenizer.tokens(Mark(l[0]).rest), case .person(let p)? = chunks(f).only, p.up.isEmpty, known(p.key), !f.contains(where: { $0.isColon || $0.isSeparator || isKid($0) || $0.genitive }), l.dropFirst().allSatisfy({ s in s.count < 200 && Mark(s).indent == Mark(l[0]).indent && { if case .group(let g)? = tokenizer.tokens(Mark(s).rest).last?.kind { return inBrackets(g) != nil }; return false }() }) { bracketHead = true }
        // "Dede: Hasan / Babaanne: Fatma" and then their children: the head of the tree and his wife
        bareRoles = roles.count > (roles.isDisjoint(with: ["babaanne", "nine", "grandmother", "grandma"]) || roles.isDisjoint(with: ["dede", "buyukbaba", "grandfather", "grandpa"]) ? 1 : 2); plusCouples = pairs > 1
        for (s, n) in tally where n.sure > 0 && n.same == 0 { if n.sure + n.open > 1 { pairSigns.insert(s) } else if !single.isDisjoint(with: n.at) { lonePairs.insert(s) } }
    }

    /// One line as the reader understands it; a line that tells two things becomes two.
    mutating func spoken(_ t0: [Token], _ m: Mark, _ s: String) -> [[Token]] {
        guard t0.contains(where: { $0.isWord }) else { return [t0] }
        var t = t0; announced = nil
        if !Letters.hasArabic(s) {
            // "bir de Recep", "en büyük Mustafa"
            while let i = t.indices.dropLast(2).first(where: { t[$0].key == "bir" && t[$0 + 1].key == "de" && t[$0 + 2].isWord || t[$0].key == "bir" && t[$0 + 1].key == "de" && { if case .remark = $0.kind { return true }; return false }(t[$0 + 2]) }) { t.replaceSubrange(i...(i + 1), with: [Token(kind: .comma)]) }
            if t.count > 2, t[0].key == "en", ["buyuk", "buyugumuz", "yasli", "bas"].contains(t[1].key), t[2].isWord, !isKid(t[2]), !TurkishWords.opens(t[2].key) { t.removeFirst(2) }
            // "Mustafa'nın çocukları ve torunları:"
            if let i = t.indices.dropLast(2).first(where: { isKid(t[$0]) && t[$0 + 1].isWord && Words.conj.contains(t[$0 + 1].key) && t[$0 + 2].key == "torunlari" }), i > 0, !says(t[(i + 3)...]) { t.removeSubrange((i + 1)...(i + 2)) }
            t = withoutWives(marriedTo(t)); if t.isEmpty { return [] }
        }
        t = withoutCouples(t, m)
        if Letters.hasArabic(s) { return [t] }
        t = counted(t, m, s)
        var o: [[Token]] = []
        // "Mustafa'nın oğlu Hüseyin, onun oğlu Kemal"
        var part: [Token] = []
        for (i, x) in t.enumerated() { if i > 0, x.isWord, TurkishWords.pronoun.contains(x.key), t[i - 1].isSeparator, i + 1 < t.count, says(part) { o.append(part); part = [] }; part.append(x) }
        o.append(part)
        return o.flatMap(sentence)
    }

    /// "Hüseyin: Kemal Orhan" in a text that elsewhere writes "Mustafa: Hüseyin Ali Zeliha": two children, unless it can be one name.
    func twoNames(_ p: Mention, several: Bool = false) -> (names: [String], sure: Bool)? {
        guard p.up.isEmpty else { return nil }
        let w = p.name.split(separator: " ").map(String.init), k = w.map(Letters.key)
        // "Hüseyin'in çocukları Kemal Orhan": the word says more than one
        if !blankLists || several {
            let l: [String] = Letters.words(current)
            func said(_ i: Int) -> Bool { i > 1 && l[i] == k[1] && l[i - 1] == k[0] && TurkishWords.severalKids.contains(l[i - 2]) }
            guard k.count == 2, !TurkishWords.surnames.contains(k[1]), l.filter({ $0 == k[1] }).count == 1, l.indices.contains(where: said) else { return nil }
        }
        guard k.count == 2, k.allSatisfy(known), !KnownNames.isDouble(k[0], k[1]), !known(Letters.key(p.name)) else { return nil }
        return (w, !TurkishWords.oftenFirst.contains(k[0]))
    }

    /// "Çocukları Erol Erdal ve Emel", and further down "Erdal'ın kızı": the first two are two, although a comma is missing.
    func areTwo(_ p: Mention, _ all: [Chunk], _ t: [Token]) -> Bool {
        guard let n = twoNames(p, several: true), !t.contains(where: { if case .comma = $0.kind { return true }; return false }), all.allSatisfy({ if case .person(let q) = $0 { return q.key == p.key || !q.name.contains(" ") }; return false }) else { return false }
        let k = n.names.map(Letters.key); return owners[k[1]] ?? false || owners[k[0]] != nil && !reading.entries.contains { Letters.key($0.name) == k[0] }
    }
    /// Names whose children the text tells: "Erdal'ın kızı", "erdalın çocukları"; false: another name stands before each of them.
    mutating func findOwners(_ lines: [Substring]) {
        for l in lines.prefix(400) where l.count < 400 && !Letters.hasArabic(String(l.prefix(40))) {
            let t = withBareEndings(TextReader.withEndings(tokenizer.tokens(Mark(String(l)).rest)))
            for i in t.indices.dropLast() where t[i].isWord && t[i].genitive && (TurkishWords.kid.contains(t[i + 1].key) || t[i + 1].isNumber || t[i + 1].isWord && TurkishWords.numbers[t[i + 1].key] != nil) { owners[t[i].key] = owners[t[i].key] ?? false || !(i > 0 && t[i - 1].isWord && known(t[i - 1].key) && !Words.conj.contains(t[i - 1].key)) }
        }
    }

    // MARK: wives and husbands
    /// "Elif - Mehmet ile evli", "Hüseyin Döndü'yle evlendi", "Hüseyin ile Döndü evlendi": the one who was listed first stays.
    private mutating func marriedTo(_ t: [Token]) -> [Token] {
        guard let v = t.indices.first(where: { t[$0].isWord && ["evli", "evlidir", "evlendi", "evlenmis"].contains(t[$0].key) || { if case .remark = $0.kind { return ["evli", "evlidir"].contains(Letters.fold($0.text)) }; return false }(t[$0]) }), v > 1, v + 1 == t.count || !t[v + 1].isWord || isKid(t[v + 1]) else { return t }
        var e = v - 1, name = t[e]
        if name.key == "ile", e > 0 { e -= 1; name = t[e] } else if let c = name.text.lastIndex(of: "'"), ["le", "la", "yle", "yla"].contains(Letters.fold(String(name.text[name.text.index(after: c)...]))) { name.text = String(name.text[..<c]); name.key = Letters.fold(name.text) } else {
            guard let c = couple(of: Array(t[..<v])), let w = c.woman, !c.hers else { return t }
            skip(w, .wife); spouse = w; return c.man + t[(v + 1)...]
        }
        guard e > 0, name.isWord else { return t }
        var a = e; while a > 0, t[a - 1].isWord, !Words.conj.contains(t[a - 1].key), !t[a - 1].genitive, !isKid(t[a - 1]) { a -= 1 }
        var from = a
        if a > 0, t[a - 1].isSeparator { from = a - 1 } else if a < e, case let f = KnownNames.isFemale(name.key) || KnownNames.isFemale(t[e - 1].key) && e - 1 > a, KnownNames.isFemale(t[a].key) != f { from = a + 1; a = from } else { return t }
        guard from > 0 else { return t }
        let who = (t[a..<e] + [name]).map(\.text).joined(separator: " "); skip(who, .wife); if KnownNames.isFemale(Letters.key(who)) || KnownNames.isFemale(name.key) { spouse = who }
        return Array(t[..<from]) + Array(t[(v + 1)...])
    }
    /// "Hüseyin'in eşi Fatma, çocukları: …" → "Hüseyin'in çocukları: …"
    private mutating func withoutWives(_ t0: [Token]) -> [Token] {
        var t = t0, i = 1, found: [String] = [], husband = false
        func isRank(_ k: Int) -> Bool { t[k].isNumber || t[k].isWord && TurkishWords.rank.contains(t[k].key) || { if case .stop = $0.kind { return true }; return false }(t[k]) && k > 0 && t[k - 1].isNumber }
        while i < t.count {
            guard t[i].isWord else { i += 1; continue }
            let from = TurkishWords.fromSpouse.contains(t[i].key), told = TurkishWords.spouse.contains(t[i].key)
            // "Mustafa'nın Emine'den çocukları"
            if !told, !from, t[i - 1].genitive, let q = t[i].text.split(separator: "'").map(String.init) as [String]?, q.count == 2, ["den", "dan", "ten", "tan"].contains(Letters.fold(q[1])), let k = t[(i + 1)...].first(where: { $0.isWord && !["olan", "dogan"].contains($0.key) }), isKid(k) {
                found.append(q[0]); skip(q[0], .wife); let e = t[i...].firstIndex(where: isKid)!; t.removeSubrange(i..<e); continue
            }
            guard from || told else { i += 1; continue }
            var a = i; while a > 0, isRank(a - 1) { a -= 1 }
            if from { var e = i + 1; while e < t.count, ["olan", "dogan"].contains(t[e].key) { e += 1 }; t.removeSubrange(a..<e); i = max(a, 1); continue }
            while a > 0, t[a - 1].isSeparator || t[a - 1].isWord && Words.conj.contains(t[a - 1].key) { a -= 1 }
            // the name of the wife, with what is said about her
            var e = i + 1; if e + 1 < t.count, t[e].isColon, t[e + 1].isWord { e += 1 }
            let n = e
            while e < t.count, e < n + 3, t[e].isWord, !isKid(t[e]), !Words.conj.contains(t[e].key), !TurkishWords.opens(t[e].key), !(e > n && (t[e - 1].genitive || t[e - 1].text.contains("'"))) { e += 1 }
            guard e > n, a > 0, says(t[..<a]) else { i += 1; continue }
            var name = t[n..<e].map(\.text).joined(separator: " "); if let c = name.firstIndex(of: "'") { name = String(name[..<c]) }
            skip(t[i].text + " " + name, .wife); found.append(name); husband = husband || t[i].key == "kocasi" || known(Letters.key(name)) && !KnownNames.isFemale(Letters.key(name))
            let owner = t[e - 1].genitive
            while e < t.count, { switch $0.kind { case .born, .died, .date, .dead, .remark, .number: return true; case .group(let g): return !g.contains(where: \.isWord); default: return false } }(t[e]) { e += 1 }
            let single = !says(t[e...]) && t[..<a].last(where: \.isWord)?.genitive ?? false
            t.removeSubrange(a..<e)
            if owner, let k = t[..<a].lastIndex(where: \.isWord) { t[k].genitive = true }
            // "Mustafa'nın hanımı Emine" of somebody who is listed says nothing new about him
            if single, case .person(let p)? = chunks(t).first, reading.entries.contains(where: { Letters.key($0.name) == p.key }) { return [] }
            i = max(a, 1)
        }
        if !husband, let w = found.only { spouse = w }
        return t
    }
    /// "+", "-" or "/" between names.
    private func pairSign(_ x: Token) -> String? { if isPlus(x) { return "+" }; switch x.kind { case .dash: return "-"; case .slash: return "/"; default: return nil } }
    /// Which signs stand between a man and a woman, and between two men or in longer lists.
    private func tallyPair(_ t: [Token], _ margin: Int, _ n: inout [String: (sure: Int, open: Int, same: Int, at: [Int])], _ single: inout Set<Int>) {
        let a = t.firstIndex { $0.isColon || $0.isArrow || isKid($0) || Words.kids[$0.key] != nil } ?? t.count
        for (part, head) in [(Array(t[..<a]), true), (Array(t[min(a + 1, t.count)...]), false)] where !part.isEmpty {
            let s = Set(part.compactMap(pairSign)), p = pieces(part)
            if s.isEmpty, head, a == t.count, p.count == 1, case .person? = chunks(p[0]).only { single.insert(margin) }
            guard s.count == 1, let x = s.first, !part.contains(where: { $0.isSeparator && pairSign($0) == nil }) else { continue }
            let q = p.compactMap { y -> String? in if case .person(let z)? = chunks(y).only, z.up.isEmpty { return z.key }; return nil }
            guard q.count == p.count, q.count > 1 else { continue }
            var v = n[x] ?? (0, 0, 0, []); defer { n[x] = v }
            if q.count > 2 || !head { v.same += 1; continue }
            let f = q.map(KnownNames.isFemale), m = q.map(TextReader.isMale)
            if f[0] != f[1], m[0] || m[1] { v.sure += 1; v.at.append(margin) } else if f[0] && f[1] || m[0] && m[1] { v.same += 1 } else if f[0] || f[1] || m[0] || m[1] { v.open += 1 }
        }
    }
    /// "Kemal", "Kemal Şimşek"
    private static func isKnownName(_ k: String) -> Bool { KnownNames.isKnown(k) || KnownNames.isKnown(k.split(separator: " ").first.map(String.init) ?? k) }
    private static func isMale(_ k: String) -> Bool { isKnownName(k) && !KnownNames.isFemale(k) && !KnownNames.isUnclear(k) }
    /// Does this line stand below somebody?
    private func parent(_ m: Mark) -> Int? { var r = self; let at = r.enter(m); return r.father(at).id }
    /// "Ali - Zehra" among lines of one name each.
    mutating func childOrSpouse(_ key: String) {
        guard let i = reading.entries.lastIndex(where: { $0.line == line && Letters.key($0.name) == key && !$0.isReference }), let f = reading.entries[i].father, i > 0, let b = reading.entries[..<i].last, b.line == line, b.father == f else { return }
        let w = reading.entries[i].name, man = KnownNames.isFemale(Letters.key(b.name)); if man { reading.entries[i].sex = .male }
        reading.entries[i].father = nil
        reading.either.append(.init(children: [i], fathers: [f], reason: Text3(ar: "«\(b.name) - \(w)»: هل \(w) \(man ? "أخوها أم زوجها" : "أخته أم زوجته")؟", tr: "“\(b.name) - \(w)”: \(w) \(Turkish.genitive(b.name)) kardeşi mi, eşi mi?", en: "“\(b.name) - \(w)”: is \(w) a \(man ? "brother or the husband" : "sister or the wife")?"), open: true, spouse: true))
    }
    private func isPlus(_ x: Token) -> Bool { if case .comma = x.kind { return x.text == "+" || x.text == "&" }; return false }
    /// Two people between whom "+", "&", "ve", "ile", "-" stands, one man and one woman.
    private func couple(of l: [Token], pair: Bool = false, child: Bool = false) -> (man: [Token], woman: String?, sign: Bool, hers: Bool)? {
        var p = pieces(l)
        if pair, p.count == 1, p[0].count == 2, p[0].allSatisfy(\.isWord) { p = [[p[0][0]], [p[0][1]]] }
        guard p.count == 2, !l.contains(where: { if case .comma = $0.kind { return !isPlus($0) }; if case .stop = $0.kind { return true }; return $0.isColon }) else { return nil }
        func person(_ x: [Token]) -> Mention? {
            var y = x; if let r = TurkishWords.relation(x.prefix { $0.isWord }.map(\.key), bare: false), r.end < x.count { y.removeFirst(r.end) }
            if case .person(let q) = chunk(y), q.up.isEmpty { return q }; return nil
        }
        guard let a = person(p[0]), let b = person(p[1]) else { return nil }
        let x = KnownNames.isFemale(a.key), y = KnownNames.isFemale(b.key)
        let known = pairSigns.intersection(l.compactMap(pairSign)).count == 1
        guard x != y || known && !x && !(TextReader.isMale(a.key) && TextReader.isMale(b.key)) && (TextReader.isKnownName(a.key) || TextReader.isKnownName(b.key)), !(x ? b : a).key.contains("yok"), !(child ? a : b).key.contains("yok") else { return nil }
        // both are listed as children of one man
        if named.count < 3000, named.keys.contains(where: { k in k.hasSuffix("|" + a.key) && named[k.dropLast(a.key.count) + b.key] != nil }) { return nil }
        // below a father the first one is the child, further down the one who was listed: "Fadime + Orhan"
        let hers = child ? x : x && counts[a.key] != nil && counts[b.key] == nil || y && counts[b.key] != nil && counts[a.key] == nil
        let first = x == y ? !hers : x == hers
        return (first ? p[0] : p[1], (first ? b : a).name, l.contains(where: isPlus), hers)
    }
    /// "Ahmet + Fatma: Ali, Veli" → "Ahmet: Ali, Veli"; "Mustafa: Hüseyin + Fatma, Ali + Zehra" → "Mustafa: Hüseyin, Ali".
    private mutating func withoutCouples(_ t0: [Token], _ m: Mark) -> [Token] {
        var t = t0
        // "Hüseyin ve Emine'den olan çocuklar"
        if let i = t.indices.dropLast().first(where: { t[$0].isWord && t[$0].text.contains("'") && ["olan", "dogan", "olma"].contains(t[$0 + 1].key) }), let q = t[i].text.split(separator: "'").first, couple(of: t[..<i] + [Token(kind: .word, text: String(q), key: Letters.fold(String(q)), blank: true)]) != nil { t[i].text = String(q); t[i].key = Letters.fold(t[i].text); t.remove(at: i + 1) }
        let pair = t.firstIndex { $0.isWord && TurkishWords.couple.contains($0.key) }, e = pair ?? t.firstIndex { $0.isColon || $0.isArrow || isKid($0) || Words.kids[$0.key]?.form == .possessive } ?? t.count
        let head = Array(t[..<e]), signs = Set(head.compactMap(pairSign)), known = !signs.isDisjoint(with: pairSigns), below = known || !signs.isEmpty || pair != nil ? parent(m) : nil
        if let c = couple(of: head, pair: pair != nil, child: below != nil), e < t.count || nested || known || c.sign && plusCouples, !(e < t.count && t[e].isWord && Words.kids[t[e].key]?.form == .construct) {
            var man = c.man; if e < t.count, !t[e].isColon, !t[e].isArrow, let k = man.lastIndex(where: \.isWord) { man[k].genitive = true }
            skip(c.woman!, .wife); spouse = c.hers ? nil : c.woman; t = man + t[(pair.map { $0 + 1 } ?? e)...]
        }
        if e == t.count, below != nil, !signs.isDisjoint(with: lonePairs), let c = couple(of: head, child: true) { unsureSpouse = Letters.key(c.woman!) }
        // pairs inside a list, if the sign is not used between all the names
        let s = t.firstIndex { $0.isColon || $0.isArrow }.map { $0 + 1 } ?? 0, r = t[s...].split { if case .comma = $0.kind { return !isPlus($0) }; return false }.map(Array.init)
        guard r.count > 1 else { return t }
        let with = r.filter { $0.contains(where: isPlus) }, found = with.compactMap { couple(of: $0, child: true) }
        guard !with.isEmpty, found.count == with.count else { return t }
        for c in found { skip(c.woman!, .wife) }
        return Array(t[..<s]) + r.map { x in x.contains(where: isPlus) ? couple(of: x, child: true)!.man : x }.joined(separator: [Token(kind: .comma, text: ",")])
    }

    // MARK: numbers of children
    /// "3 çocuk", "2 oğlan 1 kız", "iki kızı var" at `i`.
    private func count(_ t: [Token], _ i: Int) -> (end: Int, n: Int, sex: Sex?)? {
        var j = i, n = 0, boys = false, girls = false
        while j < t.count {
            guard let v = t[j].isNumber ? Int(t[j].text) : t[j].isWord ? TurkishWords.numbers[t[j].key] : nil, v < 40 else { break }
            var k = j + 1; while k < t.count, ["tane", "adet"].contains(t[k].key) { k += 1 }
            let a = k; while k < t.count, k < a + 2, t[k].isWord, TurkishWords.kid.contains(t[k].key) { if TurkishWords.boy.contains(t[k].key) { boys = true } else if TurkishWords.girl.contains(t[k].key) { girls = true }; k += 1 }
            guard k > a else { break }
            if !(TurkishWords.boy.contains(t[a].key) || TurkishWords.girl.contains(t[a].key)) { boys = true; girls = true }
            n += v; j = k
            if j + 1 < t.count, t[j].isSeparator || t[j].isWord && Words.conj.contains(t[j].key), t[j + 1].isNumber || TurkishWords.numbers[t[j + 1].key] != nil { j += 1 }
        }
        guard n > 0 else { return nil }
        while j > i, t[j - 1].isSeparator || t[j - 1].isWord && Words.conj.contains(t[j - 1].key) { j -= 1 }
        while j < t.count, t[j].isWord, TurkishWords.were.contains(t[j].key) { j += 1 }
        return (j, n, boys == girls ? nil : boys ? .male : .female)
    }
    /// "Hüseyin: 3 çocuk" opens a list of three names, "Hüseyin (3 çocuk)" says nothing.
    private mutating func counted(_ t0: [Token], _ m: Mark, _ s: String) -> [Token] {
        // "(evli, 3 çocuk)"
        let t = t0.compactMap { x -> Token? in
            guard case .group(var g) = x.kind, let i = g.indices.first(where: { count(g, $0) != nil }), let c = count(g, i) else { return x }
            g.removeSubrange(i..<c.end); while let l = g.last, l.isSeparator { g.removeLast() }
            var y = x; y.kind = .group(g); return g.isEmpty ? nil : y
        }
        guard let i = t.indices.first(where: { count(t, $0) != nil }), let c = count(t, i), !t.contains(where: { $0.isWord && TurkishWords.named.contains($0.key) }) else { return t }
        // "Ömer'in de bir kızı var, adı Zeynep"
        if let a = t[c.end...].firstIndex(where: \.isWord), ["adi", "ismi", "adlari", "isimleri"].contains(t[a].key), t[(a + 1)...].contains(where: \.isWord), let g = t[..<i].lastIndex(where: \.genitive), t[(g + 1)..<i].allSatisfy({ $0.isWord && TurkishWords.too.contains($0.key) }) { return t[...g] + [kids(c.sex), Token(kind: .colon)] + t[(a + 1)...].drop { $0.isColon } }
        var before = Array(t[..<i]); while let l = before.last, l.isColon || l.isSeparator { before.removeLast() }
        let rest = Array(t[c.end...].drop { $0.isColon || $0.isSeparator || $0.isArrow })
        if !says(rest) {
            if !says(before), stack.isEmpty { skip(s, .noName); return [] }
            // the names stand on the lines below, unless these go on with somebody else
            let own = below.map { l -> Bool in let b = Mark(l), w = tokenizer.tokens(b.rest); return m.style == .none && (b.indent == m.indent && !w.contains { $0.isColon || isKid($0) }
                // "1) İsmail - çocukları Mehmet, Fatma", or the text has only begun: whoever stands below is his child
                || (b.style != .none || reading.entries.isEmpty && b.indent >= m.indent) && !w.contains(where: \.genitive) && w.first.map { $0.isWord && !isKid($0) && !TurkishWords.opens($0.key) && !Words.wife.contains($0.key) && known($0.key) } ?? false) } ?? false
            announced = own ? c.n : 0
            return says(before) ? before + [Token(kind: .colon)] : [kids(c.sex), Token(kind: .colon)]
        }
        guard !before.contains(where: { $0.isSeparator || isKid($0) }), !rest.contains(where: { isKid($0) || $0.isColon }) else { return t }
        var names = rest
        // "2 çocuk Yusuf Tarık"
        if c.n > 1, rest.count == c.n, rest.allSatisfy(\.isWord) { names = Array(rest.map { [$0] }.joined(separator: [Token(kind: .comma, text: ",")])) }
        else if before.contains(where: \.genitive) { return t }
        return before + [kids(c.sex), Token(kind: .colon)] + names
    }

    // MARK: sentences
    private func sentence(_ t: [Token]) -> [[Token]] {
        guard !t.contains(where: \.isColon) else { return [t] }
        var t = t
        // "Nuri, Kamil ve Yaşar adında 3 oğlu oldu": of the one the text speaks about
        if !t.contains(where: \.genitive), let n = t.firstIndex(where: { $0.isWord && TurkishWords.named.contains($0.key) }), n > 0, stack.last.map({ $0.entry >= 0 }) ?? false, let k = t[n...].firstIndex(where: { $0.isWord && TurkishWords.kid.contains($0.key) }), !t[(k + 1)...].contains(where: { $0.isWord && !TurkishWords.were.contains($0.key) }), t[(n + 1)..<k].allSatisfy(isRank), t[..<n].allSatisfy({ $0.isSeparator || $0.isWord && !isKid($0) && !TurkishWords.opens($0.key) }) {
            return [[kids(TurkishWords.boy.contains(t[k].key) ? .male : TurkishWords.girl.contains(t[k].key) ? .female : nil), Token(kind: .colon)] + t[..<n]]
        }
        if let g = t.firstIndex(where: \.genitive) {
            // "Nuri'nin büyük oğlu Salih küçük oğlu Hakan"
            for i in t.indices.reversed() where i > g + 2 && t[i].isWord && TurkishWords.rank.contains(t[i].key) && t[i - 1].isWord && !t[i - 1].genitive && !TurkishWords.rank.contains(t[i - 1].key) && TurkishWords.numbers[t[i - 1].key] == nil && !Words.conj.contains(t[i - 1].key) && !isKid(t[i - 1]) {
                if let k = t[i...].first(where: { !TurkishWords.rank.contains($0.key) }), ["oglu", "kizi", "cocugu"].contains(k.key) { t.insert(Token(kind: .comma, text: ","), at: i) }
            }
        }
        if let i = t.indices.first(where: { t[$0].isWord && $0 + 1 < t.count }), !t[i].genitive, t.contains(where: { $0.isWord && TurkishWords.named.contains($0.key) }), let b = bareName(t[i]) { t[i].text = b; t[i].key = Letters.fold(b); t[i].genitive = true }
        func isRank(_ x: Token) -> Bool { x.isNumber || x.isWord && (TurkishWords.rank.contains(x.key) || TurkishWords.numbers[x.key] != nil) }
        func owns(_ x: Token) -> Bool { x.genitive || x.isWord && x.key.hasSuffix("in") && TurkishWords.relation([x.key, "adi"], bare: false)?.end == 2 }
        // "Mehmet'in Ahmet, Ali isimli iki oğlu, Ayşe adında bir kızı var"
        if let g = t.firstIndex(where: owns), t[(g + 1)...].contains(where: { $0.isWord && TurkishWords.named.contains($0.key) }) {
            var o: [[Token]] = [], i = g + 1
            while i < t.count {
                guard let k = t[i...].firstIndex(where: { $0.isWord && TurkishWords.named.contains($0.key) }) else { return [t] }
                let names = Array(t[i..<k]); var j = k + 1, boys = false, girls = false
                while j < t.count, isRank(t[j]) || isKid(t[j]) || t[j].isWord && (TurkishWords.kid.contains(t[j].key) || TurkishWords.were.contains(t[j].key)) { if TurkishWords.boy.contains(t[j].key) { boys = true }; if TurkishWords.girl.contains(t[j].key) { girls = true }; j += 1 }
                guard says(names), j == t.count || t[j].isSeparator || t[j].isWord && Words.conj.contains(t[j].key), !names.contains(where: { isKid($0) || $0.genitive }) else { return [t] }
                o.append(Array(t[...g]) + [kids(boys == girls ? nil : boys ? .male : .female), Token(kind: .colon)] + names)
                while j < t.count, t[j].isSeparator || t[j].isWord && Words.conj.contains(t[j].key) { j += 1 }
                i = j
            }
            return o.isEmpty ? [t] : o
        }
        // "Hüseyin'in büyük oğlu Kemal, küçük oğlu Orhan"
        if let g = t.firstIndex(where: owns), g + 1 < t.count {
            var seg: [[Token]] = [[]]; for x in t[(g + 1)...] { if x.isSeparator || x.isWord && Words.conj.contains(x.key) { seg.append([]) } else { seg[seg.count - 1].append(x) } }
            seg.removeAll { $0.isEmpty }
            let cut = seg.map { x -> [Token]? in let y = Array(x.drop(while: isRank)); return y.count > 1 && ["oglu", "kizi", "cocugu"].contains(y[0].key) && y[1].isWord ? y : nil }
            if let f = cut.first, f != nil, cut.compactMap({ $0 }).count > 1, !seg.joined().contains(where: { $0.genitive || $0.isWord && Words.kids[$0.key]?.form == .possessive && $0.key != "cocugu" }) {
                let l = zip(seg, cut).map { x, y in y.map { $0[0].key == "cocugu" ? Array($0.dropFirst()) : $0 } ?? x }
                return [Array(t[...g]) + [kids(nil), Token(kind: .colon)] + l.joined(separator: [Token(kind: .comma, text: ",")])]
            }
        }
        // "Yusuf, kızı Elif, oğlu Can"
        let part = t.split { $0.isSeparator || $0.isWord && Words.conj.contains($0.key) }.map(Array.init)
        if part.count > 1, !t.contains(where: \.isArrow), !part[0].contains(where: { $0.genitive || isKid($0) || $0.isWord && TurkishWords.opens($0.key) }), case let c = chunks(part[0]), c.count == 1, case .person = c[0], part.dropFirst().allSatisfy({ x in let y = Array(x.drop(while: isRank)); return y.count > 1 && y.count < 5 && ["oglu", "kizi"].contains(y[0].key) && y[1].isWord && !y.dropFirst().contains(where: { isKid($0) || $0.genitive }) }) {
            let named = Array(part.dropFirst().map { Array($0.drop(while: isRank)) }.joined(separator: [Token(kind: .comma, text: ",")]))
            return [part[0] + [kids(nil), Token(kind: .colon)] + named]
        }
        // "Orhan da Hüseyin'in oğlu", "Yusuf Ali'nin oğlu", "Kemal ve Orhan Hüseyin'in oğulları"
        guard var last = t.last?.key, t.last!.isWord else { return [t] }
        for e in ["dur", "dir"] where last.hasSuffix(e) { last = String(last.dropLast(3)) }
        guard ["oglu", "kizi", "cocugu", "ogullari", "kizlari", "cocuklari"].contains(last), var g = t.lastIndex(where: \.genitive), g > 0, t[(g + 1)...].dropLast().allSatisfy(isRank) else { return [t] }
        let end = g
        if g > 1, t[g - 1].isWord, KnownNames.isDouble(t[g - 1].key, t[g].key) { g -= 1 }
        var who = Array(t[..<g]); let also = who.last.map { $0.isWord && TurkishWords.too.contains($0.key) } ?? false; if also { who.removeLast() }
        if let l = who.last, l.isSeparator { return [t] }
        guard !who.isEmpty, who.allSatisfy({ $0.isSeparator || $0.isWord && !$0.genitive && !isKid($0) && !TurkishWords.opens($0.key) && !Words.founder.contains($0.key) && !isRank($0) && !Words.prose.contains($0.key) && !Words.lead.contains($0.key) }) else { return [t] }
        let c = chunks(who), many = c.count > 1 || last.hasSuffix("lari")
        if many, c.count < 2, !also { return [t] }
        // a man the text calls «Yusuf Ali»
        if !also, reading.entries.contains(where: { Letters.key($0.name) == Letters.key((who + t[g...end]).map(\.text).joined(separator: " ")) }) { return [t] }
        var father = Array(t[g...end]); let girl = last == "kizi" || last == "kizlari"
        if many { return [father + [kids(girl ? .female : last.hasPrefix("og") ? .male : nil), Token(kind: .colon)] + who] }
        father[father.count - 1].genitive = false; let w = girl ? "bint" : "bin"
        return [who + [Token(kind: .word, text: w, key: w, blank: true)] + father]
    }

    // MARK: "his children"
    /// "Onun çocukları: …" is about the man named last. nil: the line is done.
    mutating func pronoun(_ t: [Token], _ m: Mark, _ s: String) -> [Token]? {
        guard let i = t.firstIndex(where: { $0.isWord && !Words.conj.contains($0.key) }), TurkishWords.pronoun.contains(t[i].key) || TurkishWords.pronouns.contains(t[i].key) else { return t }
        let all = TurkishWords.pronouns.contains(t[i].key); var j = i + 1; while j < t.count, t[j].isWord, TurkishWords.too.contains(t[j].key) || TurkishWords.rank.contains(t[j].key) { j += 1 }
        guard j < t.count, isKid(t[j]) else { return t }
        var o = Array(t[j...]); let one = o[0].key == "oglu" || o[0].key == "kizi"
        if one { o[0] = kids(o[0].key == "oglu" ? .male : .female) }
        let top = stack.last?.entry ?? -1; var men = all ? recent : recent.count > 1 ? [recent.last!, top].filter { $0 >= 0 } : recent
        if men.isEmpty, top >= 0 { men = [top] }
        men = men.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        guard men.count > 1 else { if let e = men.first { if e != top { push(m, e) } else { stack[stack.count - 1].child = false } }; return o }
        let names = Array(o.dropFirst().drop { $0.isColon || $0.isSeparator }), sex = Words.kids[o[0].key]?.sex
        if says(names) { reading.either.append(.init(children: list(names, father: nil, sex: sex, line: s), fathers: men, open: true)) }
        else { push(m, -1, open: true, label: true, sex: sex); reading.either.append(.init(children: [], fathers: men, open: true)); stack[stack.count - 1].either = reading.either.count - 1 }
        return nil
    }
}
