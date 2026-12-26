import Foundation

/// Several statements on one line: "Ali'nin çocukları Can ve Cem. Can'ın çocukları Efe ve Ada.", «علي عنده فايز ومحمد وفايز عنده علي ومحمد عنده سعد».
extension TextReader {
    /// "Mehmet 'in çocukları", "Ali nin çocukları": the ending belongs to the name.
    static func withEndings(_ t0: [Token]) -> [Token] {
        var t = t0, i = 1
        while i + 1 < t.count {
            if t[i].isWord, ["in", "un", "nin", "nun"].contains(t[i].key), t[i - 1].isWord, !t[i - 1].genitive, t[i + 1].isNumber || t[i + 1].isWord && (Words.turkishKid.contains(t[i + 1].key) || Words.turkishOrder.contains(t[i + 1].key) || TurkishWords.numbers[t[i + 1].key] != nil || Words.kids[t[i + 1].key]?.form == .possessive) { t[i - 1].genitive = true; t.remove(at: i) } else { i += 1 }
        }
        return t
    }
    /// The same without a sign: "Şabanın çocukları", "Alinin büyük oğlu", "Ramazanın çocuğu yok".
    func withBareEndings(_ t0: [Token]) -> [Token] {
        var t = t0
        for i in t.indices.dropLast() where t[i].isWord && !t[i].genitive && !TurkishWords.opens(t[i].key) {
            var j = i + 1; while j < t.count, t[j].isNumber || t[j].isWord && (TurkishWords.rank.contains(t[j].key) || TurkishWords.numbers[t[j].key] != nil) { j += 1 }
            guard j < t.count, t[j].isWord && ["torunu", "torunlari"].contains(t[j].key) || Words.turkishKid.contains(t[j].key) || { if case .remark = $0.kind { return TurkishWords.isChildless(Letters.words($0.text)) || ArabicRemarks.saysChildless($0.text) }; return false }(t[j]), let b = bareName(t[i]) else { continue }
            t[i].text = b; t[i].key = Letters.fold(b); t[i].genitive = true
        }
        // "Nuri'nin torunu Berk, Salih'in oğlu"
        if let i = t.indices.first(where: { t[$0].isWord && t[$0].key == "torunu" && $0 > 0 && t[$0 - 1].genitive }), let j = t.indices.last(where: { t[$0].isWord }), ["oglu", "kizi"].contains(t[j].key), t[j - 1].genitive, let c = t[(i + 1)..<j].firstIndex(where: \.isSeparator), c > i + 1, t[(i + 1)..<c].allSatisfy(\.isWord), t[(c + 1)..<j].allSatisfy(\.isWord) {
            let w = t[j].key == "oglu" ? "bin" : "bint"; t = Array(t[(i + 1)..<c]) + [Token(kind: .word, text: w, key: w, blank: true)] + Array(t[(c + 1)..<j]); t[t.count - 1].genitive = false
        }
        // "Nuri'nin torunu Berk"
        for i in t.indices.dropFirst().dropLast() where t[i].isWord && t[i].key == "torunu" && t[i - 1].genitive && t[i + 1].isWord { t[i] = TextReader.word("torunları") }
        // "2 çocuğu oldu. Sırasıyla Ali, Hasan"
        if let i = t.firstIndex(where: { $0.isWord && ["sirasiyla", "sirayla"].contains($0.key) }) {
            t.remove(at: i); if i > 1, i < t.count, case .stop = t[i - 1].kind { t[i - 1] = Token(kind: .colon) }
        }
        return t
    }
    /// Sentences of which one says that somebody has no children.
    func ownSentences(_ s: String) -> [String]? {
        guard s.count < 1500, Letters.hasArabic(s), s.contains(".") else { return nil }
        // «… عبدالله عياله عيد وفهد. مبارك ما جاه عيال. دخيل عنده عيد»: not a son of عبدالله
        let q = s.split(separator: ".").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if q.count > 1, q.allSatisfy({ $0.contains(" ") }), q.dropFirst().contains(where: { let w = Letters.words($0); return w.count > 2 && known(Letters.key(w[0])) && ["ما", "لم", "ليس", "ماله", "مالها", "بدون"].contains(w[1]) }) { return q }
        return nil
    }
    /// «عمي ناصر عنده فيصل وتركي، وعمي سعد ما تزوج، وابوي خالد عنده ماجد»: my people on one line, each with his children, as if everybody had a line of his own.
    func myPeople(_ s: String) -> [String]? {
        guard s.count < 1500, Letters.hasArabic(s) else { return nil }
        func opens(_ x: Substring) -> (and: Bool, hit: Bool) {
            let w = Letters.words(String(x.prefix(60))); guard w.count > 1, known(Letters.key(w[1])) else { return (false, false) }
            return SpokenWords.mine[w[0]] != nil ? (false, true) : (true, w[0].first == "و" && SpokenWords.mine[String(w[0].dropFirst())] != nil)
        }
        let p = s.split(whereSeparator: { "،,؛;.".contains($0) }).map { $0.drop(while: \.isWhitespace) }.filter { !$0.isEmpty }
        // «أبوي محمد وأمي نورة وعندي أخوين سعد وفهد وأنا ناصر وعيالي محمد وسارة»: no comma at all
        let colon = s.contains(":"), sign = s.split(separator: " ").firstIndex { $0.contains(":") } ?? Int.max
        if !s.contains(where: \.isNewline), p.count == 1 || colon && !s.split(separator: ":")[0].contains(where: { "،,؛;.".contains($0) }) {
            let w = s.split(separator: " ").map(String.init), k = w.map { Letters.words($0).first ?? "" }
            let have = ["عندي", "لي"], me = ["انا", "عيالي", "اولادي"]
            func role(_ i: Int) -> Bool {
                guard i + 1 < w.count, k[i].first == "و" else { return false }
                let b = String(k[i].dropFirst())
                return SpokenWords.mine[b] != nil || SpokenWords.ours.contains(b) || (have + me).contains(b) || ["اخت", "اخ"].contains(b) && ["وحده", "واحده", "واحد"].contains(k[i + 1])
            }
            let cuts = k.indices.dropFirst().filter(role)
            guard !cuts.isEmpty, cuts.last! < sign, k.count > 1, SpokenWords.mine[k[0]] != nil || SpokenWords.ours.contains(k[0]) || (have + me).contains(k[0]) || k[0] == "اسمي" else { return nil }
            // «أبوي خالد وعمي سعد» alone is read as it is
            guard cuts.count > 1 || cuts.contains(where: { have.contains(String(k[$0].dropFirst())) }) else { return nil }
            return zip([0] + cuts, cuts + [w.count]).map { a, b in w[a..<b].enumerated().map { $0 == 0 && a > 0 ? String($1.dropFirst()) : $1 }.joined(separator: " ") }
        }
        guard p.count > 1, !colon, opens(p[0]).hit, p.dropFirst().contains(where: { opens($0).hit }), Letters.words(s).contains(where: { Words.kids[$0] != nil }) else { return nil }
        var o = [String(p[0])]; for x in p.dropFirst() { let h = opens(x); if h.hit { o.append(String(h.and ? x.dropFirst() : x)) } else { o[o.count - 1] += "، " + x } }
        return o.count > 1 ? o : nil
    }
    /// "dedem ismail vefat 1980 babam yaşar vefat 2015 ben ismail 1975 kardeşim hülya": no sign at all, each of my people begins a line.
    private func openers(_ t: [Token]) -> [[Token]]? {
        guard t.count > 6, family.language != .en, !t.contains(where: { $0.isSeparator || $0.isColon }), !t.contains(where: { $0.isWord && Letters.hasArabic($0.text) }) else { return nil }
        func opens(_ i: Int) -> Bool {
            guard t[i].isWord, i + 1 < t.count, t[i + 1].isWord else { return false }
            if t[i].key == "benim" { return true }
            if i > 0, t[i - 1].key == "benim" || t[i - 1].isWord && (Words.conj.contains(t[i - 1].key) || TurkishWords.opens(t[i - 1].key)) { return false }
            if t[i].genitive { return known(t[i].key) && TurkishWords.kid.contains(t[i + 1].key) }
            return TurkishWords.relation([t[i].key], bare: false)?.speaker == .mine && known(t[i + 1].key)
        }
        let cuts = t.indices.dropFirst().filter(opens), mine = cuts.filter { !t[$0].genitive }
        guard mine.count > 1, TurkishWords.opens(t[0].key), t.contains(where: { !$0.isWord }) else { return nil }
        return zip([0] + cuts, cuts + [t.count]).map { a, b in
            // "benim çocuklar Yaşar ve Defne"
            if t[a].key == "benim", a + 2 < b, ["cocuklar", "cocuklarim", "cocuk"].contains(t[a + 1].key) { return [TextReader.word("çocuklarım"), Token(kind: .colon)] + t[(a + 2)..<b] }
            return Array(t[a..<b])
        }
    }
    /// The line is cut where a sentence begins with somebody's children, or, without any sign, where a name of the line comes again and his children are told.
    /// A name that comes for the first time stays where it is: «علي عنده فايز ومحمد عنده سعد» makes محمد a son of علي.
    func statements(_ t: [Token]) -> [[Token]] {
        func isKid(_ i: Int) -> Bool { i < t.count && t[i].isWord && (Words.turkishKid.contains(t[i].key) || Words.kids[t[i].key] != nil) }
        if let o = openers(t) { return o }
        guard t.count > 4, let first = t.indices.first(where: isKid) else { return [t] }
        /// "Şaban amcamın çocukları"
        func isOfMine(_ x: Token) -> Bool { (x.key.hasSuffix("min") || x.key.hasSuffix("mun")) && x.isWord && !x.genitive && TurkishWords.relation([x.key, "adi"], bare: false)?.speaker == .mine }
        func bare(_ x: Token) -> String { x.key.first == "و" && conjunction(x) ? String(x.key.dropFirst()) : x.key }
        func counts(_ i: Int) -> Bool { t[i].isNumber || t[i].isWord && (TurkishWords.numbers[t[i].key] != nil || Words.turkishOrder.contains(t[i].key)) }
        /// "Can'ın çocukları", «فايز عنده», «سعد بن علي عياله», "Nihat'ın iki oğlu": the length of the name.
        func subject(_ i: Int) -> (n: Int, lineage: Bool)? {
            var n = 0, names = 1
            while i + n < t.count, names < 4, t[i + n].isWord, !isKid(i + n) || n > 0 && Words.sonJoin.contains(t[i + n].key), n == 0 || !conjunction(t[i + n]) {
                n += 1; names = Words.sonJoin.contains(t[i + n - 1].key) ? 1 : names + 1
                var j = i + n; if t[j - 1].genitive { while j < t.count, counts(j) { j += 1 } }
                if j < t.count, t[j].key == "babasi", t[j - 1].genitive { return (n, false) }          // "Rasim'in babası Hurşit"
                if isKid(j), !(Words.sonJoin.contains(t[j].key)) { return t[i + n - 1].genitive || isOfMine(t[i + n - 1]) || Words.kids[t[j].key]?.form == .possessive && Letters.hasArabic(t[j].text) && t[(j + 1)...].contains(where: \.isWord) ? (n, t[i..<(i + n)].dropFirst().contains { Words.sonJoin.contains($0.key) }) : nil }
            }
            return nil
        }
        /// "Kazım'ın 3 oğlu 2 kızı vardı": the names have not been told yet.
        func names(in r: Range<Int>) -> Bool { guard let k = r.last(where: isKid) else { return false }; return t[(k + 1)..<r.upperBound].contains { $0.isWord && !Words.turkishWere.contains($0.key) && !TurkishWords.were.contains($0.key) } }
        /// "M. Ali", "1. çocuğu": no end of a sentence.
        func isEnd(_ i: Int) -> Bool { guard i > 1, case .stop = t[i - 1].kind, t[i - 1].text == "." else { return false }; return !(t[i - 2].isNumber || t[i - 2].isWord && (t[i - 2].key.count < 2 || ["dr", "prof", "doc", "av", "hz", "yrd", "op", "muh"].contains(t[i - 2].key))) }
        /// "Cemal evlenmedi.": a sentence that only says something about somebody the line has named.
        func isAbout(_ i: Int, _ seen: Set<String>) -> Bool {
            let end = t[i...].firstIndex { if case .stop = $0.kind { return true }; return false } ?? t.count, x = t[i..<end]
            return seen.contains(bare(t[i])) && !x.contains { $0.isSeparator || $0.isColon } && x.filter(\.isWord).count == 1 && x.count > 1
        }
        var cuts: [Int] = [], seen: Set<String> = t.contains { $0.isWord && Letters.hasArabic($0.text) } ? [] : Set(t[..<first].filter { $0.isWord && !$0.genitive }.map(\.key)), from = first + 1, i = 1
        while i < t.count {
            defer { i += 1 }
            guard t[i].isWord else { continue }
            let stop = isEnd(i), start = cuts.last ?? 0; var sign = false; if case .comma = t[i - 1].kind { sign = true }
            if stop, i > start + 1, Words.kids[t[i].key].map({ $0.form != .construct && !$0.grand }) ?? ([Words.turkishSon, Words.turkishDaughter].contains(t[i].key) && i + 1 < t.count && t[i + 1].isWord), !names(in: start..<i) { cuts.append(i); from = i + 1; continue }
            if stop, Words.kids[t[i].key]?.form == .construct, i + 1 < t.count, t[i + 1].isWord, t[start..<i].contains(where: { Words.kids[$0.key] != nil }) { cuts.append(i); from = i + 2; continue }
            // "Nuri ve Kamil adında 2 oğlu oldu", "Ali Demir'in Mustafa ve Gülsüm adında iki çocuğu var"
            if stop, i > start + 1, case let e = t[i...].firstIndex(where: { if case .stop = $0.kind { return true }; return false }) ?? t.count, t[i..<e].contains(where: { $0.isWord && TurkishWords.named.contains($0.key) }), let k = (i..<e).last(where: isKid), k > i { cuts.append(i); from = k + 1; i = k; continue }
            // "Kardeşlerim Emrullah ve Melek"
            if stop, i > first, let r = TurkishWords.relation(t[i...].prefix { $0.isWord }.map(\.key), bare: false), r.speaker == .mine, !r.path.isEmpty { cuts.append(i); from = i + r.end; i += r.end - 1; continue }
            if stop, i > first, isAbout(i, seen) { cuts.append(i); from = i; continue }
            guard i > first || stop, let s = subject(i) else { if i >= from { seen.insert(bare(t[i])) }; continue }
            let one = s.lineage ? bare(t[i]) : ([bare(t[i])] + t[(i + 1)..<(i + s.n)].map(\.key)).joined(separator: " "), loose = !stop && !sign && (t[i - 1].genitive || isKid(i - 1))
            let known = seen.contains(one) || s.lineage && t[(i + 2)..<(i + s.n)].contains { seen.contains($0.key) }
            if i > from || stop && i <= first, stop || !loose && known { cuts.append(i); from = i + s.n + 1; i += s.n - 1; if s.lineage { seen.insert(one) } } else { seen.insert(one); if s.lineage { i += s.n - 1 } }
        }
        guard !cuts.isEmpty else { return [t] }
        return zip([0] + cuts, cuts + [t.count]).map { a, b in
            var u = Array(t[a..<b]); if a > 0, u[0].key.first == "و", conjunction(u[0]), u[0].text.first == "و" { u[0].text.removeFirst(); u[0].key.removeFirst() }
            while let l = u.last, l.isSeparator || l.isWord && Words.conj.contains(l.key) { u.removeLast() }
            return u
        }.filter { !$0.isEmpty }
    }
}
