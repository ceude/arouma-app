import Foundation

/// Brings a line of everyday language to the forms the reader knows, with the words of `SpokenWords`.
extension TextReader {
    /// What only the whole text tells: does somebody speak of himself, is it a chat that was copied without day and time?
    mutating func listen(_ lines: [Substring], _ heads: inout [WhatsApp.Head]) {
        var roles = Set<String>(), sheet = Set<String>(), labels: [(line: Int, who: String, rest: String)] = [], margins = Set<Int>(), above: Int?
        for (i, l) in lines.prefix(heads.count).enumerated() where l.count < 400 {
            guard let f = l.first(where: { !$0.isWhitespace }) else { continue }
            let w = Letters.words(String(l.prefix(60)))
            if myPeople(String(l)) != nil { roles.insert("name") }
            if let k = w.first, ["خلف", "وخلف"].contains(k), w.count > 1, SpokenWords.counts.contains(w[1]) || w[1].allSatisfy(\.isNumber) { leaves += 2 } else if w.count > 1, let z = Letters.words(String(l)).last, z == "خلف" { leaves += 1 }
            if !remarking, l.count < 60, l.contains(" - ") || l.contains(" – ") || l.contains("،") || l.contains(", "), case let t = tokenizer.tokens(Mark(String(l)).rest), t.count == 3, t[1].isSeparator, case .remark(dead: false) = t[2].kind { remarking = true }
            if let k = w.first {
                if k == "ben", w.count > 1, Words.kids[w[1]] == nil { roles.formUnion(["ben", "name"]) }
                if SpokenWords.ours.contains(k) || SpokenWords.we.contains(k), w.count > 1 { roles.insert("name") }          // whoever says «ابونا» or «احنا» speaks of himself
                if k == "عندي" { roles.insert("ben") } else if k.first == "و", w.count > 1, let r = SpokenWords.mine[String(k.dropFirst())] { roles.insert(r) }
                if let r = SpokenWords.mine[k] { roles.insert(r) } else if SpokenWords.me.contains(k), w.count > 1, Words.kids[w[1]] == nil, !Words.fill.keys.contains(w[1]) { roles.insert("ben"); if known(w[1]) || SpokenWords.myName.contains(w[1]) { roles.insert("name") } }
                if let r = SpokenWords.bare[k], l.contains(":") || w.count == 1 { sheet.insert(r) }
            }
            if TextReader.isSonLine(w, tail: false, label: l.contains(":") || l.contains("-")) || l.count < 80 && TextReader.isSonLine(Letters.words(String(l)), tail: l.contains("(") || l.contains("-") || l.contains("–")) {
                let d = Mark(String(l)); if d.style == .none { if margins.isEmpty { above = lines[..<i].last { !$0.allSatisfy(\.isWhitespace) }.map { Mark(String($0)).indent } }; margins.insert(d.indent) }
            }
            // "name: words": perhaps who sent it
            guard case .none = heads[i], f.isLetter || f == "+", let c = l.firstIndex(of: ":"), case let who = l[..<c], who.count < 32 else { continue }
            let n = Letters.words(String(who)), rest = String(l[l.index(after: c)...])
            guard !n.isEmpty, n.count < 5, !n.contains(where: { Words.kids[$0] != nil || Words.turkishKid.contains($0) || Words.fill[$0] != nil || SpokenWords.rank.contains($0) || Words.sonJoin.contains($0) || SpokenWords.isRole($0) || Words.generation.contains($0) || Words.nameLabel.contains($0) || Words.wife.contains($0) || SpokenWords.wives.contains($0) || Words.mother.contains($0) || Words.title.contains($0) || SpokenWords.correction.contains($0) || TurkishWords.opens($0) }), SpokenWords.label(n) == nil, !who.contains(where: { "-–,،(/".contains($0) }), rest.contains(where: \.isLetter) else { continue }
            labels.append((i, String(who).trimmingCharacters(in: .whitespaces), rest))
        }
        sons.flat = margins.count < 2; sons.lift = margins.min().map { m in above.map { m <= $0 } ?? true } ?? false
        speaks = roles.contains("name") || roles.count > 1; sheeted = sheet.count > 1 && sheet != ["dede", "babaanne"]
        guard labels.count > 1, labels.contains(where: { SpokenWords.isTalk($0.rest) }) else { return }
        // a father of the list is named in it again, or his children are; somebody who writes is not
        let names = Dictionary(grouping: labels) { Letters.key($0.who) }
        func kunya(_ k: String) -> Bool { ["ابو", "ام"].contains { k.hasPrefix($0) } && !known(k) }
        func plainList(_ s: String) -> Bool { !SpokenWords.isTalk(s) && !Letters.words(s).contains { Words.kids[$0] != nil || Words.kids[String($0.dropFirst())] != nil || Words.turkishKid.contains($0) || Words.prose.contains($0) } && holdsNames(s) }
        let said = Set(lines.indices.prefix(heads.count).flatMap { i -> [String] in let l = labels.first { $0.line == i }; return Letters.words(l?.rest ?? String(lines[i])) }.map(Letters.key))
        for (k, l) in names {
            if !kunya(k), l.allSatisfy({ plainList($0.rest) }), said.contains(k) || l.contains(where: { x in Letters.words(x.rest).contains { names[Letters.key($0)] != nil } }) { continue }
            for x in l { heads[x.line] = .message(x.who, x.rest.trimmingCharacters(in: .whitespaces)) }
        }
    }

    /// «(عيال حمد: راشد، فهد)», also over several lines: a list in brackets is a list. «(متوفى)» below a name stays what it is.
    static func withoutBrackets(_ s: String) -> String {
        guard s.contains("(") else { return s }
        var l = s.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init), from: Int?
        func list(_ x: String) -> Bool { x.contains(":") || Letters.words(x).contains { Words.kids[$0] != nil || Words.turkishKid.contains($0) } }
        for i in l.indices {
            let t = l[i].trimmingCharacters(in: .whitespaces), a = t.filter { $0 == "(" }.count, b = t.filter { $0 == ")" }.count
            if t.first == "(", b == 0, a == 1, t.count > 1 { from = i } else if let f = from, b > a {
                if b == a + 1, t.last == ")", l[f...i].contains(where: list) { l[f] = String(l[f][l[f].index(after: l[f].firstIndex(of: "(")!)...]).trimmingCharacters(in: .whitespaces); l[i].remove(at: l[i].lastIndex(of: ")")!) }; from = nil
            } else if t.first == "(", t.last == ")", a == 1, b == 1, list(t) { l[i] = l[i].filter { $0 != "(" && $0 != ")" } }
        }
        return l.joined(separator: "\n")
    }
    /// "Ali nin çocukları", "Hüseyin in 2 oğlu": the ending written apart is no name.
    static func withApostrophes(_ s: String) -> String {
        var s = s
        // «أ.د. احمد»: one title
        if s.contains("د") { s = s.replacingOccurrences(of: "(?m)(^|[\\s،,:\\-])[أا] ?\\.? ?د(?:\\. ?| )(?=\\p{L}{2})", with: "$1د. ", options: .regularExpression) }
        // «د. فهد وأ. بدر»
        if s.contains(".") { s = s.replacingOccurrences(of: "(?m)(^|\\s)و(?:[أادم]\\. ?){1,2}(?=\\p{L}{2})", with: "$1و", options: .regularExpression) }
        // "1925te doğmuş"
        if s.contains(where: \.isNumber) { s = s.replacingOccurrences(of: "(?<![\\d./])(\\d{4})([dt][ea]n?)(?!\\p{L})", with: "$1'$2", options: .regularExpression) }
        guard [" nin ", " nın ", " nun ", " nün ", " in ", " ın ", " un ", " ün "].contains(where: { s.contains($0) }), s.contains(where: { "çğışöüÇĞİŞÖÜ".contains($0) }) || s.contains("cocuk") else { return s }
        return s.replacingOccurrences(of: "(\\p{L}{2,}) (n[iıuü]n|[iıuü]n) (?=(?:\\d+\\.? |tek |ilk |büyük |küçük |diğer )?(?:[çc]ocu[kğg]|o[ğg][lu]|k[ıi]z|e[şs]i|babası|babasi|annesi|karde[şs]|torun|hanımı|karısı|dedesi|amcası|ailesi))", with: "$1'$2 ", options: .regularExpression)
    }

    /// «(توفي)», «رحمه الله» on a line of its own: about the one above.
    mutating func saidOfLast(_ t: [Token]) -> Bool {
        guard !t.isEmpty, t.count < 4, let e = recent.only, reading.entries[e].line == line - 1 else { return false }
        var x = Mention(); func take(_ k: Token) -> Bool { switch k.kind { case .dead(.one, _), .died, .born: x.take(k.kind); return true; case .group(let g): return !g.isEmpty && g.allSatisfy { take($0) }; default: return false } }
        guard t.allSatisfy({ take($0) }) else { return false }
        note(x, e); return true
    }
    /// "ben (Hakan)", «انا (فهد)»: Hakan. "Hakan (ben)": Hakan as well.
    static func withoutMyself(_ t: [Token]) -> [Token] {
        var o: [Token] = []; func me(_ k: String) -> Bool { SpokenWords.me.contains(k) || ["ben", "me", "myself"].contains(k) }
        for (i, x) in t.enumerated() {
            guard case .group(let g) = x.kind, !g.isEmpty, g.allSatisfy(\.isWord) else { o.append(x); continue }
            if i > 0, g.count == 1, me(g[0].key), t[i - 1].isWord, !me(t[i - 1].key) { continue }
            if let l = o.last, l.isWord, me(l.key), !me(g[0].key), i < 2 || !me(t[i - 2].key) { if o.count > 1 { o.removeLast() }; o += g } else { o.append(x) }
        }
        return o
    }

    /// Words that are easily taken for a name.
    static func plainWords(_ t0: [Token]) -> [Token] {
        var t = t0
        // "Dedenin adı Cevdet"
        if t.count > 2, ["adi", "ismi"].contains(t[1].key), ["dedenin", "babanin", "amcanin", "halanin", "dayinin"].contains(t[0].key) { t[0] = word(["dedenin": "dedemin", "babanin": "babamın", "amcanin": "amcamın", "halanin": "halamın"][t[0].key] ?? "dayımın") }
        for i in t.indices.dropLast() where t[i].isWord {
            // «سعد تزوج نورة وخلف منها محمد»: here no name
            if ["خلف", "وخلف"].contains(t[i].key), ["منها", "منهن"].contains(t[i + 1].key), i > 0 { t[i] = word(t[i].key.first == "و" ? "وأنجب" : "أنجب") }
        }
        // «رأس العائلة: سعد», "Aile reisi: Şükrü"
        if let c = t.firstIndex(where: \.isColon), c == 2 || c == 3, t.count > c + 1, t[..<c].allSatisfy(\.isWord), SpokenWords.heads.contains(t[..<c].map(\.key).joined(separator: " ")) { t.replaceSubrange(..<c, with: [word(Letters.hasArabic(t[0].text) ? "الجد" : "dede")]) }
        func isCount(_ i: Int) -> Bool { i < t.count && (t[i].isNumber || t[i].isWord && (TurkishWords.numbers[t[i].key] != nil || SpokenWords.counts.contains(t[i].key))) }
        // "İdris Kaptan'ın 3 hanımdan 8 çocuğu var"
        if let i = t.indices.dropFirst().first(where: { t[$0].isWord && ["hanimdan", "esten", "esinden", "karidan", "evlilikten", "evliliginden"].contains(t[$0].key) && isCount($0 - 1) }), i > 1, t[i - 2].isWord { t.removeSubrange((i - 1)...i) }
        // «وعندي أخوين سعد وفهد وأخت وحدة هيا»
        for i in t.indices.reversed() where i + 2 < t.count && t[i].isWord && ["عندي", "وعندي", "لي", "ولي"].contains(t[i].key) {
            var j = i + 1; while isCount(j) { j += 1 }
            guard j + 1 < t.count, t[j].isWord, let r = ["اخوين": "اخواني", "اخوان": "اخواني", "اخوه": "اخواني", "خوان": "اخواني", "اخ": "اخوي", "اخو": "اخوي", "اخت": "اختي", "اختين": "خواتي", "اخوات": "خواتي", "خوات": "خواتي", "عمين": "عمامي", "عمام": "عمامي", "اعمام": "عمامي"][t[j].key] else { continue }
            let and = t[i].key.first == "و"; var e = j + 1; if e < t.count, ["وحده", "واحده", "واحد"].contains(t[e].key) { e += 1 }
            if e < t.count, t[e].isWord || t[e].isColon { t.replaceSubrange(i..<e, with: [word((and ? "و" : "") + r)]) }
        }
        for i in t.indices.dropLast(2).reversed() where t[i].isWord && ["واخت", "واخ", "واخو", "اخت", "اخ"].contains(t[i].key) && ["وحده", "واحده", "واحد"].contains(t[i + 1].key) && t[i + 2].isWord { t.replaceSubrange(i...(i + 1), with: [word((t[i].key.first == "و" ? "و" : "") + (t[i].key.hasSuffix("خت") ? "اختي" : "اخوي"))]) }
        // «إخواتي سعيد وعلي»: brothers, as it is said in Egypt
        for i in t.indices.dropLast() where t[i].isWord && ["اخواتي", "واخواتي"].contains(t[i].key) && t[(i + 1)...].first(where: \.isWord).map({ KnownNames.isKnown($0.key) && !KnownNames.isFemale($0.key) }) ?? false { t[i] = word(t[i].key.first == "و" ? "واخواني" : "اخواني") }
        // «أبوي اسمه خالد», «وولدي اسمه فهد»
        for i in t.indices.dropFirst().dropLast().reversed() where t[i].isWord && ["اسمه", "اسمها", "واسمه", "واسمها"].contains(t[i].key) && t[i - 1].isWord && t[i + 1].isWord {
            let k = t[i - 1].key, bare = k.first == "و" ? String(k.dropFirst()) : k
            if SpokenWords.mine[k] != nil || SpokenWords.mine[bare] != nil || ["ولدي", "ابني", "بنتي", "ابنتي", "زوجتي", "حرمتي"].contains(bare) || SpokenWords.ours.contains(bare) { t.remove(at: i) }
        }
        // «جدي الكبير اسمه عيد، جاب عبدالله ومبارك»
        if t.count > 2, let i = t.indices.prefix(4).dropFirst().first(where: { t[$0].key == "اسمه" }), i + 1 < t.count, t[i + 1].isWord, SpokenWords.founder.contains(t[0].key), t[1..<i].allSatisfy({ SpokenWords.rank.contains($0.key) }) { t.remove(at: i) }
        for i in t.indices.dropFirst(2).dropLast().reversed() where t[i].isWord && ["جاب", "وجاب", "انجب", "وانجب"].contains(t[i].key) && t[i + 1].isWord && t[i + 1].key != "الله" && t[i - 1].isSeparator && t[i - 2].isWord && !{ if case .stop = $0.kind { return true }; return false }(t[i - 1]) { t.remove(at: i - 1); break }
        // "onun da oğlu Mete var"
        if t.count > 3, let l = t.lastIndex(where: \.isWord), l > 2, l + 2 >= t.count, ["var", "vardi", "vardir"].contains(t[l].key), t[l - 1].isWord, ["oglu", "kizi", "cocugu"].contains(t[l - 2].key), !TurkishWords.kid.contains(t[l - 1].key), !isCount(l - 1) { t.remove(at: l) }
        // «محمد: ٣ عيال»
        if t.count > 3, let k = t.last, k.isWord, Words.kids[k.key].map({ $0.form == .construct && !$0.grand }) ?? false, Letters.hasArabic(k.text), isCount(t.count - 2), t[t.count - 3].isColon || t[t.count - 3].isSeparator, t[..<(t.count - 3)].allSatisfy(\.isWord), !t[..<(t.count - 3)].contains(where: { Words.kids[$0.key] != nil }) { t[t.count - 3] = word("عنده") }
        // "Tevfik ben ve Pınar", "ben Ziya, ablam Rukiye": the writer is no part of a name
        for i in t.indices.reversed() where i > 0 && t[i].key == "ben" && t[i].isWord && t[i - 1].isWord && !SpokenWords.me.contains(t[i - 1].key) && !Words.conj.contains(t[i - 1].key) && (i + 1 == t.count || t[i + 1].isSeparator || Words.conj.contains(t[i + 1].key)) { t.remove(at: i) }
        // "Onların Sami, Hulusi ve Neriman isimli üç çocukları olmuş"
        if t.count > 3, ["onlarin", "bunlarin", "onun"].contains(t[0].key), t.contains(where: { ["isimli", "adinda", "adli", "isminde", "diye"].contains($0.key) }) { t.removeFirst() }
        for i in t.indices where i > 1 && ["onlarin", "bunlarin"].contains(t[i].key) && { if case .stop = $0.kind { return true }; return false }(t[i - 1]) && t[i...].contains(where: { ["isimli", "adinda", "adli", "isminde", "diye"].contains($0.key) }) { t.remove(at: i); break }
        // "biz 4 kardeşiz: Murat, Serkan, ben", «احنا أربع اخوان: طلال ونايف»
        for i in t.indices where t[i].isWord {
            var j = i; if SpokenWords.we.contains(t[j].key) { j += 1 }; let we = j > i; while isCount(j) { j += 1 }
            guard j > i, j < t.count, t[j].isWord, t[j].key == "kardesiz" || we && ["اخوان", "اخوه", "خوان", "الاخوان"].contains(t[j].key) else {
                // «احنا أربعة: …», "Biz: …"
                if we, j > i + 1 || i == 0, j < t.count, t[j].isColon { t.replaceSubrange(i..<j, with: [word(Letters.hasArabic(t[i].text) ? "اخواني" : "kardeşlerim")]); break }
                continue
            }
            var e = j + 1; if e < t.count, t[e].isColon || t[e].isSeparator { e += 1 }
            t.replaceSubrange(i..<e, with: [word(Letters.hasArabic(t[j].text) ? "اخواني" : "kardeşlerim")] + (i == 0 ? [Token(kind: .colon)] : []))
            if i + 1 < t.count, case let k = i == 0 ? 2 : i + 1, k + 1 < t.count, t[k].key == "ben", t[k + 1].isWord { t.remove(at: k) }
            break
        }
        // "Nihat'ın Rasim ve Elif diye iki çocuğu var"
        for i in t.indices.dropFirst(2) where t[i].isWord && ["diye", "isimli", "isminde", "adli"].contains(t[i].key) && (isCount(i + 1) || i + 1 < t.count && Words.turkishKid.contains(t[i + 1].key)) { t[i] = word("adında") }
        // «أحفاد الجد سعيد»
        if t.count > 2, ["احفاد", "ابناء", "اولاد", "عيال"].contains(t[0].key), ["الجد", "جدي", "جدنا"].contains(t[1].key), t[2].isWord, SpokenWords.bare[t[2].key] == nil { t.remove(at: 1) }
        // «عبدالله تزوج نورة وعنده منها فهد»
        if t.contains(where: { ["تزوج", "متزوج"].contains($0.key) || { if case .remark = $0.kind { return Letters.fold($0.text) == "متزوج" }; return false }($0) }), let i = t.indices.dropFirst().dropLast().first(where: { t[$0].key == "منها" && t[$0 - 1].isWord && t[$0 + 1].isWord && Words.kids[t[$0 - 1].key.first == "و" ? String(t[$0 - 1].key.dropFirst()) : t[$0 - 1].key] != nil }) { t.remove(at: i) }
        // «عيد ومبارك وبنتين هيفاء وريم»
        for i in t.indices.dropFirst(2).dropLast().reversed() where t[i].isWord && ["وبنتين", "وبنات", "وبنت", "وبنتان"].contains(t[i].key) && t[i + 1].isWord && KnownNames.isFemale(t[i + 1].key) { t.insert(Token(kind: .colon), at: i + 1) }
        // «سعد وناصر ومن البنات: نورة»
        if let i = t.indices.dropLast(2).first(where: { t[$0].key == "ومن" && t[$0 + 1].isWord && Words.kids[t[$0 + 1].key] != nil && t[$0 + 2].isColon }) { t[i + 1] = word("و" + t[i + 1].text); t.remove(at: i) }
        return t
    }
    /// A sign or a word that stands where it says something else.
    mutating func misplaced(_ t: [Token]) -> [Token] {
        // "Cem ve Ceyda Ali'nin çocukları": of two of whom only the grandfather was known
        if t.count > 3, let l = t.last, l.isWord, TurkishWords.severalKids.contains(l.key), case let who = t[t.count - 2], who.genitive, t[t.count - 3].isWord, !Words.conj.contains(t[t.count - 3].key), case let c = chunks(Array(t[..<(t.count - 2)])), c.count > 1, reading.entries.contains(where: { Letters.key($0.name) == who.key }),
           c.allSatisfy({ x in if case .person(let p) = x { return p.up.isEmpty && reading.entries.contains { $0.father == nil && $0.grandfather != nil && Letters.key($0.name) == p.key } }; return false }) { return [who, l, Token(kind: .colon)] + t[..<(t.count - 2)] }
        // "Ata: Abdülkadir" at the top
        if t.count == 3, t[0].key == "ata", t[1].isColon, t[2].isWord, known(t[2].key), reading.entries.isEmpty, family.rootID == nil { return [TextReader.word("dede")] + t[1...] }
        // «أحفاد جدي صالح رحمه الله من ابنه إبراهيم: صالح، ياسر», and on the next line «ومن ابنه عبدالعزيز: …»
        if let c = t.firstIndex(where: \.isColon), c < 12, let i = t[..<c].firstIndex(where: { ["من", "ومن"].contains($0.key) }), i + 2 < c, ["ابنه", "ولده", "بنته", "ابنته"].contains(t[i + 1].key), t[(i + 2)..<c].allSatisfy({ $0.isWord && !Words.sonJoin.contains($0.key) }), isName(t, i + 2), t[(c + 1)...].contains(where: \.isWord) {
            if i > 0, ["احفاد", "الاحفاد"].contains(t[0].key) { let g = t[1..<i].filter { $0.isWord && !["جدي", "الجد", "جدنا", "المرحوم"].contains($0.key) }; if !g.isEmpty, g.count < 4 { grandName = Array(g) } } else if i > 0 || grandOf != nil && grandName.isEmpty { grandName = [] }
            if !grandName.isEmpty { let link = TextReader.word(["ابنه", "ولده"].contains(t[i + 1].key) ? "بن" : "بنت"), o: [Token] = [TextReader.word("أبناء")] + Array(t[(i + 2)..<c]) + [link] + grandName; return o + Array(t[c...]) }
        }
        // «أحفاد سليمان من حمود: وليد»: sons of حمود بن سليمان
        if t.count > 5, ["احفاد", "الاحفاد"].contains(t[0].key), let c = t.firstIndex(where: \.isColon), c < 9, let i = t[..<c].firstIndex(where: { $0.key == "من" }), i > 1, i + 1 < c, t[..<c].allSatisfy(\.isWord), !KnownNames.isFemale(t[i + 1].key), known(t[i + 1].key) || heard(t[i + 1].key) { return [TextReader.word("أبناء")] + t[(i + 1)..<c] + [TextReader.word("بن")] + t[1..<i] + t[c...] }
        // «أحفاد الجد سعيد / من ابنه علي: سعيد وراشد»
        if t.count > 4, t[0].key == "من", ["ابنه", "ولده", "بنته", "ابنته"].contains(t[1].key), let c = t.firstIndex(where: \.isColon), c > 2, c < 6, t[2..<c].allSatisfy(\.isWord), isName(t, 2), let g = grandOf, !Words.sonJoin.contains(where: { j in t[2..<c].contains { $0.key == j } }) {
            return [TextReader.word("أبناء")] + t[2..<c] + [TextReader.word(["ابنه", "ولده"].contains(t[1].key) ? "بن" : "بنت")] + tokenizer.tokens(reading.entries[g].name) + t[c...]
        }
        // «سالم خلف» and his sons below, where the text says it like this again and again
        if leaves > 1, t.count > 1, let l = t.last, l.isWord, l.key == "خلف", !t.contains(where: \.isColon), t[0].isWord, Words.kids[t[0].key] == nil, !Words.sonJoin.contains(t[t.count - 2].key) { return t.dropLast() + [TextReader.word("أبناؤه"), Token(kind: .colon)] }
        guard t.count > 1, t[0].isWord, t[1].isColon else { return t }
        // «إخوانه:» above a list
        if t.count == 2, let r = SpokenWords.his[t[0].key], lastListed != nil { return [TextReader.word(r), t[1]] }
        // «مطر بن سالم / خلف: سالم، سيف»: he left two sons, unless a خلف is in the list
        if t[0].key == "خلف", let e = reading.entries.last(where: { !$0.isReference }), e.line == line - 1, !reading.entries.contains(where: { Letters.key($0.name) == "خلف" || $0.line == e.line && $0.id != e.id && !$0.isReference }) { return [TextReader.word("أبناؤه")] + t[1...] }
        return t
    }
    /// «خلف ثلاثة: عوض وعايض», "En büyüğü Nihat sonra Cevat", «يعقوب يوسف العنزي / أبناؤه: …»: told in passing.
    mutating func toldInPassing(_ t0: [Token]) -> [Token] {
        var t = t0; guard t.count > 1, t[0].isWord else { return t }
        func isCount(_ i: Int) -> Bool { i < t.count && (t[i].isNumber || t[i].isWord && (TurkishWords.numbers[t[i].key] != nil || SpokenWords.counts.contains(t[i].key))) }
        if ["خلف", "وخلف", "انجب", "وانجب", "ترك", "وترك", "رزق"].contains(t[0].key), isCount(1), let e = reading.entries.last(where: { !$0.isReference }), Letters.key(e.name) != "خلف" {
            var j = 2; while j < t.count, isCount(j) || t[j].isWord && (Words.kids[t[j].key] != nil || ["ذكور", "اناث", "ابناء", "رجال", "و", "بنتين", "وبنتين", "وبنت", "وبنات", "ولدين"].contains(t[j].key)) { j += 1 }
            // and nothing else: they stand below
            if j < t.count, t[j].isColon { j += 1 }; return [TextReader.word("أبناؤه"), Token(kind: .colon)] + t[j...]
        }
        // «عياله: فهد، بدر / أكبرهم فهد» says nothing new about the names
        if ["اكبرهم", "كبيرهم", "اصغرهم", "صغيرهم", "اكبرهن", "اصغرهن"].contains(t[0].key), t[1].isWord, unit(t, 1) == t.count, case let k = Letters.key(text(t[1...])), recent.contains(where: { Letters.key(reading.entries[$0].name) == k }) { return [] }
        // «سعد / أكبرهم فهد ثم بدر ثم ناصر»: his sons
        if ["اكبرهم", "كبيرهم", "الاكبر", "الكبير", "البكر"].contains(t[0].key), t[1].isWord, known(t[1].key), !t.contains(where: \.isColon), t[0].key.hasSuffix("هم") || t.contains(where: { SpokenWords.then.contains($0.key) }), t.contains(where: { $0.isSeparator || SpokenWords.then.contains($0.key) }), let e = reading.entries.last, !e.isReference, e.line == line - 1, !reading.entries.contains(where: { $0.father == e.id || $0.line == e.line && $0.id != e.id && !$0.isReference }) { t = [TextReader.word("أبناؤه"), Token(kind: .colon)] + t }
        // "En büyüğü Nihat sonra Cevat sonra Fikret", «أكبرهم سعد ثم فهد»
        let next: Set<String> = ["sonra", "ardindan", "ثم", "وبعده", "بعده", "وبعدها", "بعدها"]
        for i in t.indices.dropFirst().dropLast().reversed() where t[i].isWord && next.contains(t[i].key) && t[i + 1].isWord && known(t[i + 1].key) && t[i - 1].isWord && known(t[i - 1].key) && (i + 2 == t.count || !t[i + 2].isWord || next.contains(t[i + 2].key)) { t[i] = Token(kind: .comma) }
        // «يعقوب يوسف العنزي / أبناؤه: …»: one man, his father and his surname
        if spaced == .ask, let b = below, t.allSatisfy(\.isWord), Letters.hasArabic(t[0].text), case let u = units(t), (2...4).contains(u.count), case let n = tokenizer.tokens(Mark(b).rest), let f = n.first, f.isWord, Words.kids[f.key].map({ $0.form == .possessive && !$0.grand }) ?? false, !t.contains(where: { isKin($0.key) || Words.sonJoin.contains($0.key) || Words.daughterJoin.contains($0.key) }), isMan(u[0]), isMan(u[1]) || u.count == 2 && isNisba(u[1]) {
            var w = u.map { Array($0) }; if w.count > 1, let l = w.last, isNisba(l) { w.removeLast(); if family.title.isEmpty, reading.familyName == nil { reading.familyName = text(l[...]) } }
            if w.dropFirst().allSatisfy(isMan) { return Array(w.map { $0 }.joined(separator: [TextReader.word("بن")])) }
        }
        return t
    }
    /// "Mete'nin öbür oğlu Şevket": he had a son before, so of two men called Mete it is the one with children. The men who may be meant.
    mutating func otherSon(_ t: inout [Token]) -> (name: String, men: [Int], first: Int)? {
        guard let i = t.indices.dropFirst().dropLast().first(where: { t[$0].isWord && ["obur", "diger", "oteki"].contains(t[$0].key) && t[$0 - 1].genitive && t[$0 - 1].isWord && TextReader.sonWords.contains(t[$0 + 1].key) }) else { return nil }
        let k = t[i - 1].key; t.remove(at: i)
        let men = Set(reading.entries.compactMap { x in x.father.map { reading.meant[$0] ?? $0 } }).filter { Letters.key(reading.entries[$0].name) == k }
        // his own row and the headings above his children are one man; the first heading stands for the oldest of them
        let row = men.filter { !reading.entries[$0].isReference }.min(), one = men.filter { m in !reading.entries[m].isReference || m == men.min() && row.map { m < $0 } ?? true }
        return (k, one.sorted(), reading.entries.count)
    }
    /// Binds what `otherSon` found, or leaves the question who of them it is.
    mutating func settle(_ o: (name: String, men: [Int], first: Int)) {
        let r = reading.entries.dropFirst(o.first).first { $0.isReference && Letters.key($0.name) == o.name }?.id
        if let r = r, let m = o.men.only { reading.meant[r] = m; return }
        let c = reading.entries.dropFirst(o.first).filter { x in !x.isReference && x.father.map { $0 == r || $0 < o.first && Letters.key(reading.entries[$0].name) == o.name } ?? false }.map(\.id); if c.isEmpty || o.men.isEmpty { return }
        for x in c { reading.entries[x].father = o.men.only }; if o.men.count > 1 { reading.either.append(.init(children: c, fathers: o.men, open: true)) }
    }
    private func isMan(_ u: [Token]) -> Bool { known(Letters.key(text(u[...]))) }
    private func isNisba(_ u: [Token]) -> Bool { let k = u.map(\.key).joined(); return k.count > 4 && k.hasPrefix("ال") && k.hasSuffix("ي") && !KnownNames.isKnown(k) }
    func sonsOfWhom(_ t: [Token]) -> [Token] {
        guard t.count > 1, t[0].isWord, t[1].isColon else { return t }
        // «أولاد: خالد بن عبدالعزيز / عبدالعزيز، تركي»: whose sons follow
        if let k = Words.kids[t[0].key], k.form == .construct, !t[2...].contains(where: { !$0.isWord }), t[2...].contains(where: { Words.sonJoin.contains($0.key) }), let b = below, case let n = tokenizer.tokens(Mark(b).rest), n.contains(where: { if case .comma = $0.kind { return true }; return false }) || chunks(n).count == 1 && n.contains(where: { $0.isWord && known($0.key) }), !n.contains(where: { $0.isColon || $0.isWord && (isKin($0.key) || Words.sonJoin.contains($0.key)) }) { return [t[0]] + t[2...] + [t[1]] }
        return t
    }
    /// «وتزوج منيرة», «ثم تزوج منيرة وخلف منها سعد وهند»: one more wife of the man the lines above are about.
    mutating func laterWife(_ t: [Token], _ m: Mark) -> Bool {
        guard m.style == .none, t.count > 1, t.count < 60 else { return false }
        var i = 0; while ["ثم", "بعدها", "وبعدها", "كما", "ايضا"].contains(key(t, i)) { i += 1 }
        guard ["تزوج", "وتزوج"].contains(key(t, i)) else { return false }
        i += 1; while ["من", "ايضا", "بعدها", "مره", "ثانيه", "اخري", "ب"].contains(key(t, i)) || SpokenWords.wifeOrdinal.contains(key(t, i)) { i += 1 }
        guard isName(t, i), KnownNames.isFemale(key(t, i)), let man = husband ?? (wed.entry >= 0 ? wed.entry : stack.last { !$0.child && $0.entry >= 0 }?.entry) else { return false }
        var e = unit(t, i); while Words.daughterJoin.contains(key(t, e)), isName(t, e + 1) { e = unit(t, e + 1) }
        e = min(e, t.count); let name = text(t[i..<e]); var r = Array(t[e...].drop { $0.isSeparator })
        func bare(_ x: Token) -> String { x.key.first == "و" ? String(x.key.dropFirst()) : x.key }
        let bore: Set<String> = ["انجب", "خلف", "جاب", "رزق", "انجبت", "جابت", "خلفت", "ولدت", "له", "منها", "منهن", "لها"]
        var says = false; while let f = r.first, f.isWord, bore.contains(bare(f)) || Words.kids[bare(f)].map({ $0.form == .possessive }) ?? false { says = true; r.removeFirst() }
        r = Array(r.drop { $0.isColon || $0.isSeparator })
        guard r.isEmpty != says else { return false }          // «وتزوج من سارة وأنجبت له:» opens a list
        if let x = stack.lastIndex(where: { $0.entry == man && !$0.child }) { stack.removeSubrange((x + 1)...); stack[x].open = false } else { stack = []; push(Mark(""), man) }
        skip(name, .wife); spouse = name; wed = Wed(entry: man, rank: max(2, wed.rank + 1), name: r.isEmpty ? name : nil, line: line)
        if !r.isEmpty { var k = m; k.path = []; tell([TextReader.word("أولاده"), Token(kind: .colon)] + r, k, text(t[...])) }
        return true
    }

    // MARK: a label and what belongs to it
    /// «المهنة: معلم», "Doğum yeri: Sivas", "Çocuk sayısı: 2", «التاريخ: …»: true if the line is done.
    mutating func labelLine(_ m: Mark, _ s: String) -> Bool {
        guard s.count < 200 else { return false }
        var w: [String], r = ""
        if let c = m.rest.firstIndex(where: { $0 == ":" || $0 == "=" }) { guard m.rest[..<c].count < 40 else { return false }; w = Letters.words(String(m.rest[..<c])); r = String(m.rest[m.rest.index(after: c)...]).trimmingCharacters(in: .whitespaces) }
        else { guard m.rest.last?.isNumber ?? false else { return false }; w = Letters.words(m.rest); while let l = w.last, l.allSatisfy(\.isNumber) { w.removeLast() }; if w.count < 2 { return false } }
        while w.count > 1, w.last!.allSatisfy(\.isNumber) { w.removeLast() }          // "Not 2: …"
        guard let k = SpokenWords.label(w) else { return false }
        // «ملاحظة: سعد عنده فهد» goes on with the list
        if k == .plain || k == .list, r.contains(":") || Letters.words(r).contains(where: { Words.kids[$0] != nil || Words.turkishKid.contains($0) }) { tell(tokenizer.tokens(r), m, s); return true }
        if k == .surname { if r.isEmpty { return false }; reading.familyName = Letters.clean(r); return true }
        // "Not: Mehmet amca Almanya'da yaşıyor": about him, not about the one named last
        if k == .plain, case let n = Set(Letters.words(r).map(Letters.key)), holdsNames(r) {
            let e = reading.entries.filter { !$0.isReference && n.contains(Letters.key($0.name).split(separator: " ").first.map(String.init) ?? "") }
            if e.count == 1 { reading.entries[e[0].id].note = Letters.noted(e[0].note, Letters.clean(r)) } else { skip(s, .notNames) }
            return true
        }
        let last = recent.count == 1 ? recent.first : recent.isEmpty ? lastListed : nil
        if k != .list, let e = last, !r.isEmpty { let n = k == .plain ? Letters.clean(r) : Letters.clean(m.rest); if !reading.entries[e].note.contains(n) { reading.entries[e].note = Letters.noted(reading.entries[e].note, n) }; return true }
        skip(s, .notNames); return true
    }

    /// «الفرع الأول: سالم», "2. kol: Ali", "Birinci dal": the words only count the branches. True if the line is done.
    mutating func branchLine(_ m: Mark, _ s: String) -> Bool {
        let c = m.rest.firstIndex(of: ":") ?? m.rest.firstIndex(of: "-") ?? m.rest.endIndex; guard s.count < 200, m.rest.distance(from: m.rest.startIndex, to: c) < 24 else { return false }
        let w = Letters.words(String(m.rest[..<c])); guard (1...2).contains(w.count), let b = w.firstIndex(where: { SpokenWords.branch.contains($0) }) else { return false }
        let o = w.count == 1 ? nil : w[1 - b], n = o.flatMap { k in Int(k) ?? ListMarks.nth.firstIndex { $0.contains(k) }.map { $0 + 1 } ?? TurkishWords.ordinals.firstIndex(of: k).map { $0 + 1 } } ?? (o == nil && m.path.count == 1 ? m.path[0] : nil)
        guard let n = n else { return false }
        let r = c < m.rest.endIndex ? String(m.rest[m.rest.index(after: c)...]) : "", t = tokenizer.tokens(r); guard t.contains(where: \.isWord) else { skip(s, .notNames); branchHead = (n, line); return true }
        branch(n, t, m, s); return true
    }
    /// «الفرع الأول» and on the next line «سالم».
    mutating func belowBranch(_ m: Mark, _ s: String) -> Bool {
        guard let b = branchHead else { return false }; branchHead = nil
        guard b.line == line - 1, m.style == .none, case let t = tokenizer.tokens(m.rest), !t.contains(where: { $0.isColon || $0.isSeparator || $0.genitive || $0.isWord && isKin($0.key) }), chunks(t).count == 1, let f = t.first, f.isWord, known(f.key) else { return false }
        branch(b.n, t, m, s); return true
    }
    private mutating func branch(_ n: Int, _ t: [Token], _ m: Mark, _ s: String) {
        var k = m; if kidsWord(t) == nil { k.style = .number; k.path = [n] }
        tell(t, k, s)
        if let e = stack.last?.entry, e >= 0 { stack[stack.count - 1].alone = true; if reading.entries[e].father == nil, reading.entries.contains(where: { $0.id != e && Letters.key($0.name) == Letters.key(reading.entries[e].name) }) { reading.others.insert(e) } }          // the head of a branch is no grandson of another
    }

    /// "Baba: Kemal / Dede: Hasan / Çocuklar: Ali": the children of the father, whoever was named last; of the man himself, if he has a line of his own.
    mutating func headOfSheet(_ t: [Token], _ m: Mark) {
        guard let b = kin[.his], b.sheet, let k = kidsWord(t), k.at == 0, k.kids.form != .construct, !k.kids.grand else { return }
        var e = b.at[""]?.only ?? b.at["F"]?.only
        if let i = b.at[""]?.only, let f = b.at["F"]?.only, t[k.end...].contains(where: { $0.isWord && Letters.key($0.text) == Letters.key(reading.entries[i].name) }) { e = f }
        if let e = e, stack.last?.entry != e { stack = []; push(m, e) }
    }
    /// "Ali Osman Kaya": a double name with a surname, or the surname of somebody named before.
    func isFullName(_ k: [String]) -> Bool {
        !KnownNames.isFemale(k[2]) && (KnownNames.isDouble(k[0], k[1]) || Letters.words(family.title).contains(k[2]) || reading.entries.suffix(300).contains { let w = Letters.key($0.name).split(separator: " "); return w.count > 1 && w.last! == k[2] })
    }

    // MARK: one line
    private static let triggers: Set<String> = SpokenWords.rank.union(SpokenWords.most).union(SpokenWords.then).union(SpokenWords.sons).union(SpokenWords.behind).union(SpokenWords.before).union(SpokenWords.front).union(SpokenWords.these).union(SpokenWords.correction).union(SpokenWords.wives).union(SpokenWords.me)
        .union(SpokenWords.bare.keys).union(SpokenWords.his.keys).union(SpokenWords.mine.keys).union(SpokenWords.several.keys).union(["وولده", "وولدها", "وابنه", "وابنها", "وبنته", "وابنته", "oglu", "kizi", "his", "her", "en", "ortanca", "ilk", "buyuk", "kucuk"]).union(ArabicLine.numberWords).union(["عيالي", "اولادي", "ابنائي", "بناتي", "nin", "nun", "in", "un", "esi", "hanimi", "karisi", "kocasi", "esinden", "hanimindan", "karisindan", "torunu", "cocuk", "child", "عايله", "اسره", "جد", "الجد", "جدنا", "الشايب", "غير", "سوي", "سواه", "لسا", "لسه", "لسى", "للحين", "للان", "زوجتين", "زوجتان", "زوجات", "حرمتين", "oldu", "dogdu", "olmus", "dogmus", "daughter", "الحفيد", "ailesi", "شجره", "مشجره", "تزوج", "وتزوج", "متزوج", "تزوجت", "متزوجه", "زوجها", "حفيده", "حفيدته", "وديمه", "هلا", "من", "ومن"])
    /// The forms the reader knows. A line that says two things becomes two; none: it was done here.
    mutating func everyday(_ t0: [Token], _ m: Mark, _ s: String) -> [[Token]] {
        let group = t0.contains { if case .group = $0.kind { return true }; return false }
        func hit(_ x: Token) -> Bool { x.isWord && (TextReader.triggers.contains(x.key) || x.key.first == "و" && TextReader.triggers.contains(String(x.key.dropFirst()))) || { if case .remark = x.kind { return true }; return false }() }
        let numbers = t0.contains(where: \.isNumber), hits = t0.contains(where: hit)
        var t = t0
        if s.count < 400 { t = withoutChat(t, s); if t.isEmpty, !t0.isEmpty { return [] } }
        // «الأب» and his name on the next line
        if let h = held { held = nil; if !t.contains(where: \.isColon) { t = [h, Token(kind: .colon)] + t; return everyday(t, m, s) } }
        if let f = t.first, f.isWord, t.dropFirst().allSatisfy(\.isColon), ["الاب", "الوالد", "الام", "الوالده", "الجد", "الجده", "baba", "anne", "dede", "babaanne", "father", "mother", "grandfather"].contains(f.key) {
            guard let b = below, case let w = Letters.words(String(Mark(b).rest.prefix(60))), !w.isEmpty, w.count < 6, !b.contains(":"), !w.contains(where: isKin) else { skip(s, .notNames); return [] }
            held = f; return []
        }
        // «الاخوان: حسن، يوسف» as the first line: nobody's name
        if reading.entries.isEmpty, t.count > 2, t[1].isColon, ["الاخوان", "الاخوه", "الاشقاء", "اخوان", "اخوه", "kardesler", "brothers", "siblings"].contains(key(t, 0)) { t.removeFirst(2) }
        // «ابوهم حمد» below or behind his sons
        if let l = theirParent(t, m) { return l }
        // «فهد - العريس», «خالد - طالب», «نورة - ام سعد» in a text that writes «محمد - طبيب»
        if remarking, t.count < 7, let d = t.firstIndex(where: \.isSeparator), d > 0, d + 1 < t.count, t[..<d].allSatisfy(\.isWord), t[(d + 1)...].allSatisfy(\.isWord), let f = t[d + 1].text.first, case let k = t[d + 1].key,
           k == "طالب" || ["ابو", "ام"].contains(k) && t.count > d + 2 || !t[(d + 1)...].contains(where: { heard($0.key) || isKin($0.key) }) && (Letters.hasArabic(t[d + 1].text) ? k.hasPrefix("ال") : f.isLowercase) { t.replaceSubrange(d..., with: [Token(kind: .remark(dead: false), text: text(t[(d + 1)...]))]) }
        // "Kızılcık köyünden" on a line of its own is about the man above
        if t.count < 6, t.allSatisfy({ $0.isWord && !$0.genitive }), m.style == .none, !t.contains(where: { known($0.key) || isKin($0.key) }), SpokenRemarks.isRemark(t, known), let e = recent.count == 1 ? recent.first : nil, reading.entries[e].line == line - 1 { reading.entries[e].note = Letters.noted(reading.entries[e].note, text(t[...])); return [] }
        // «سالم: ابو خالد» and «عياله: …» below: his by-name
        if t.count > 3, t.count < 7, let c = t.firstIndex(where: \.isColon), c > 0, key(t, c + 1) == "ابو", unit(t, c + 1) == t.count, !["بكر", "طالب"].contains(key(t, c + 2)), t[..<c].allSatisfy(\.isWord), known(key(t, 0)), !isKin(key(t, 0)), below.flatMap({ Letters.words(Mark($0).rest).first }).map({ isKin($0) }) ?? false { t.remove(at: c) }
        // «أبو محمد: سالم» and «عياله: …» below
        if t.count > 3, key(t, 0) == "ابو", case let c = unit(t, 0), c < t.count, t[c].isColon, c + 1 < t.count, unit(t, c + 1) == t.count, known(key(t, c + 1)), below.flatMap({ Letters.words(Mark($0).rest).first }).map({ isKin($0) }) ?? false { t = Array(t[(c + 1)...]) + [Token(kind: .remark(dead: false), text: text(t[..<c]))] }
        // «ولد سماه سعد على جده»
        if let a = t.indices.dropFirst().first(where: { t[$0].text == "على" || t[$0].key == "علي" && key(t, $0 + 1) == "اسم" }), case let b = key(t, a + 1) == "اسم" ? a + 2 : a + 1, ["جده", "جدها", "جدي", "جدنا", "ابوه", "ابوها", "ابوي", "عمه", "عمها", "خاله", "جدته", "جدتها", "امه", "امها", "والده"].contains(key(t, b)) { t.replaceSubrange(a...b, with: [Token(kind: .remark(dead: false), text: text(t[a...b]))]) }
        // «علي: ما عنده»
        var none = false
        if let c = t.firstIndex(where: \.isColon), c > 0, c + 1 < t.count, case let r = t[(c + 1)...], r.allSatisfy(\.isWord), ArabicRemarks.saysChildless(text(r)) { t.replaceSubrange((c + 1)..., with: [Token(kind: .remark(dead: false), text: text(r))]); none = true }
        // «خالد بن محمد: لم يخلف», «سعد: متزوج ولا عنده عيال»: about him, nobody's name
        if let c = t.firstIndex(where: \.isColon), c > 0, c + 1 < t.count, case let r = t[(c + 1)...], t[..<c].contains(where: \.isWord), !t[..<c].contains(where: { isKin($0.key) && !Words.sonJoin.contains($0.key) && !Words.daughterJoin.contains($0.key) }) {
            func said(_ x: Token) -> Bool { switch x.kind { case .remark, .dead, .died, .born: return true; default: return false } }
            let w = r.filter { !said($0) }, more = w.enumerated().map { $0 == 0 && $1.key == "ولا" ? "ما" : $0 == 0 && $1.key.first == "و" ? String($1.text.dropFirst()) : $1.text }.joined(separator: " ")
            if w.count < r.count, w.isEmpty || w.allSatisfy(\.isWord) && ArabicRemarks.saysChildless(more) {
                if !w.isEmpty { t.replaceSubrange((c + 1)..., with: [Token(kind: .remark(dead: false), text: text(r))]) }
                t.remove(at: c); t.append(Token(kind: .colon)); lone = line; none = true
            }
        }
        guard group || numbers || hits || none else { return [t] }
        t = corrected(t, s); if t.isEmpty, !t0.isEmpty { return [] }
        if let f = t.first, f.isWord, SpokenWords.these.contains(f.key), listAbove(Array(t.dropFirst()), m) { return [] }
        // «عيال عمتي نورة»
        if let k = kidsWord(t), k.at == 0, k.kids.form == .construct, let r = SpokenWords.mine[key(t, k.end)], ["halam", "teyzem", "annem", "babaannem", "ablam"].contains(r), isName(t, k.end + 1) { t.remove(at: k.end) }
        // «عيال عمي سعد: …»: سعد is remembered as my uncle
        if let k = kidsWord(t), k.at == 0, k.kids.form == .construct, let r = SpokenWords.mine[key(t, k.end)], ["amcam", "dedem", "babam"].contains(r), isName(t, k.end + 1), let p = TurkishWords.relation([Letters.fold(r)], bare: false)?.path { mentioned.append((p, Letters.key(text(t[(k.end + 1)..<min(unit(t, k.end + 1), t.count)])))) }
        // «عيال عمتي»: her name is not written, so nobody is their father yet
        if let k = kidsWord(t), k.at == 0, k.kids.form == .construct, let j = t.indices.first(where: { $0 >= k.end && t[$0].isWord }), let r = SpokenWords.mine[t[j].key], !["babam", "dedem"].contains(r), j + 1 == t.count || t[j + 1].isColon {
            if ["amcam", "amcalarim"].contains(Letters.key(r)) { cousins = reading.entries.count }
            skip(text(t[...j]), .notNames); _ = enter(m, heading: true, explicit: true); push(m, -1, open: true); return j + 2 < t.count ? [Array(t[(j + 2)...])] : []
        }
        if !Letters.hasArabic(s) { t = joined(t) }
        var o: [[Token]] = []
        for x in opened(t) {
            if let l = byMothers(x) { o += l; continue }
            for y in roles(smallWords(ordered(x))) { var z = family(y); if Letters.hasArabic(s) { z = counting(z) }; o += withoutMothersBetween(weddings(z, s)) }
        }
        return o
    }
    private mutating func theirParent(_ t0: [Token], _ m: Mark) -> [[Token]]? {
        var t = t0
        // "Bunların babası Kemal", "Their father is Kemal"
        if let j = t.indices.dropLast().first(where: { ["bunlarin", "onlarin", "hepsinin", "their"].contains(key(t, $0)) && ["babasi", "father"].contains(key(t, $0 + 1)) }) { t.replaceSubrange(j...(j + 1), with: [TextReader.word("babaları")]); if key(t, j + 1) == "is" { t.remove(at: j + 1) } }
        guard let i = t.firstIndex(where: { SpokenWords.theirFather.contains($0.key) || SpokenWords.theirMother.contains($0.key) || ["babalarinin", "annelerinin"].contains($0.key) }) else { return nil }
        let she = t[i].key.hasPrefix("anne") || SpokenWords.theirMother.contains(t[i].key)
        var p = Array(t[(i + 1)...].drop { $0.isColon || $0.isDash || Words.isNamed.contains($0.key) || ["adi", "ismi"].contains($0.key) }); while let l = p.last, l.isSeparator { p.removeLast() }
        guard case .person(let x)? = chunks(p).only, !p.contains(where: { $0.isColon || isKin($0.key) && !Words.sonJoin.contains($0.key) }) else { return nil }
        if i > 0 {
            var n = Array(t[..<i]); while let l = n.last, l.isSeparator || ["اخوان", "اخوه", "اشقاء", "kardes", "kardesler", "kardestir"].contains(l.key) { n.removeLast() }
            guard !she, isName(n, 0), !n.contains(where: { $0.isColon || isKin($0.key) }) else { return nil }
            return [[TextReader.word("أبناء")] + p + [Token(kind: .colon)] + n]
        }
        if she { skip(text(p[...]), .wife); for e in recent where reading.entries[e].mother == nil { reading.entries[e].mother = x.name }; return [] }
        if !listAbove([TextReader.word("أبناء")] + p, m, sure: true) { skip(text(t[...]), .notNames) }
        return []
    }
    /// «راشد وولده سالم», "Ali ve oğlu Can" in a list: a son of the man before him. Behind a comma he may as well be the next of the list, then `sonsBetween` asks.
    private mutating func sonsAfter(_ t0: [Token]) -> [Token] {
        var t = t0, i = 1, made = false
        func mark(_ i: Int) -> (next: Int, girl: Bool, sure: Bool)? {
            let k = key(t, i), n = key(t, i + 1), sign: Bool = { if case .comma = t[i].kind { return true }; return false }()
            if ["وولده", "وولدها", "وابنه", "وابنها"].contains(k) { return (i + 1, false, true) }
            if ["وبنته", "وابنته"].contains(k) {
                // «سعد عنده ناصر وفيصل وبنته نورة»: the daughter of سعد
                if case let e = min(unit(t, i + 1), t.count), e == t.count, let f = t[..<i].firstIndex(where: { isKin($0.key) && !Words.sonJoin.contains($0.key) }), f > 0, f + 1 < i, !t[..<i].contains(where: \.isSeparator) { return nil }
                return (i + 1, true, true)
            }
            if sign, ["ولده", "ابنه", "بنته", "ابنته"].contains(n) { return (i + 2, n.contains("بنت"), false) }
            if sign || Words.conj.contains(k), ["his", "her"].contains(n), ["son", "daughter"].contains(key(t, i + 2)) { return (i + 3, key(t, i + 2) == "daughter", true) }
            if ["ve", "ile"].contains(k), ["oglu", "kizi"].contains(n) { return (i + 2, n == "kizi", true) }
            if sign, n == "oglu", case let e = unit(t, i + 2), e + 1 < t.count, t[e].isSeparator, isName(t, e + 1), !t[(e + 1)...].contains(where: { TextReader.sonWords.contains($0.key) }) { return (i + 2, false, false) }
            return nil
        }
        while i < t.count {
            guard let x = mark(i), isName(t, x.next), made || isName(t, i - 1) && !t[i - 1].genitive, !t[..<i].contains(where: { TextReader.sonWords.contains($0.key) }), case let e = min(unit(t, x.next), t.count), !t[e - 1].genitive, e == t.count || !(t[e].isColon || t[e].isWord && isKin(t[e].key)) else { made = false; i += 1; continue }
            let name = Array(t[x.next..<e])
            if x.sure || made {
                if made, case .group(let g) = t[i - 1].kind { t[i - 1] = Token(kind: .group(g + [Token(kind: .comma, text: ",")] + name), text: "", blank: true); t.removeSubrange(i..<e) }
                else { t.replaceSubrange(i..<e, with: [Token(kind: .group([TextReader.word(Letters.hasArabic(name[0].text) ? "أولاده" : "çocukları"), Token(kind: .colon)] + name), text: "", blank: true)]); i += 1 }
                made = true; continue
            }
            var a = i - 1; while a > 0, isName(t, a - 1), unit(t, a - 1) >= i { a -= 1 }
            marked.append((Letters.key(text(t[a..<i])), name)); t.removeSubrange(i..<e)
        }
        return t
    }
    /// «عيال حمد: راشد، ولده سالم، فهد»: a son of راشد or of حمد?
    mutating func sonsBetween() {
        for x in marked {
            guard case .person(let p)? = chunks(x.name).only, let o = reading.entries.last(where: { !$0.isReference && Letters.key($0.name) == x.after }) ?? reading.entries.last(where: { Letters.key($0.name) == x.after }) else { skip(text(x.name[...]), .notNames); continue }
            if let f = o.father { reading.either.append(.init(children: [add(p, below: nil)], fathers: [o.id, f], open: true)) } else { add(p, below: o.id) }
        }
        marked = []
    }
    /// «ناصر / فهد / هذولا عيال عبدالعزيز»: the names above, if nobody has said whose sons they are and no names follow. True if the line is done.
    private mutating func listAbove(_ t: [Token], _ m: Mark, sure: Bool = false) -> Bool {
        guard let k = kidsWord(t), k.at == 0, k.kids.form == .construct, !k.kids.grand, !t.contains(where: \.isColon), case .person(let p)? = chunks(Array(t[k.end...])).only else { return false }
        if !sure, let b = below, !b.contains(":"), !Letters.words(b).contains(where: { Words.kids[$0] != nil || Words.prose.contains($0) || $0.first == "و" && Words.kids[String($0.dropFirst())] != nil }) { return false }
        var l = line - 1, sons: [Int] = []
        for e in reading.entries.reversed() where !e.isReference { if e.line < l || e.father != nil || Letters.key(e.name) == p.key { break }; l = e.line - 1; sons.append(e.id) }
        guard !sons.isEmpty else { return false }
        let f = reference(p, p.up[...]); reading.headings.insert(f)
        for e in sons { reading.entries[e].father = f; reading.peers[e] = nil; named["\(f)|\(Letters.key(reading.entries[e].name))"] = e }
        _ = enter(m, heading: true, explicit: true); push(m, f, open: true); return true
    }
    /// "Dedem İsa, babaannem Hacer. 2 çocukları var: Musa, Davut": his children are a sentence of their own.
    private func withoutMothersBetween(_ t: [Token]) -> [[Token]] {
        guard t.contains(where: { $0.isWord && TurkishWords.opens($0.key) && !isKin($0.key) }), let c = t.firstIndex(where: \.isColon), var a = t[..<c].lastIndex(where: \.isSeparator), a > 0 else { return [t] }
        let cut = a; a += 1; while a < c, t[a].isNumber || Words.fill[key(t, a)] != nil { a += 1 }
        guard ["cocuklari", "cocugu", "ogullari", "cocuk"].contains(key(t, a)), t[(a + 1)..<c].allSatisfy({ ["var", "vardi", "oldu", "olmus"].contains($0.key) }) else { return [t] }
        return [Array(t[..<cut]), [TextReader.word("çocukları")] + t[c...]]
    }
    private func key(_ t: [Token], _ i: Int) -> String { t.indices.contains(i) && t[i].isWord ? t[i].key : "" }
    /// A word that says "children", «ابنه», "oğlu".
    private func isKin(_ k: String) -> Bool { !k.isEmpty && (Words.kids[k] != nil || k.first == "و" && Words.kids[String(k.dropFirst())] != nil || Words.turkishKid.contains(k) || SpokenWords.sons.contains(k)) }
    private func isName(_ t: [Token], _ i: Int) -> Bool { let k = key(t, i); return !k.isEmpty && !isKin(k) && Words.fill[k] == nil && !Words.prose.contains(k) && !Words.sonJoin.contains(k) && !Words.conj.contains(k) }
    /// Seen in the text or the tree, or known as a first name.
    private func heard(_ k: String) -> Bool { known(k) || counts[k] != nil || reading.entries.contains { Letters.key($0.name) == k } }
    /// Behind one name: «عبد الله», «الشيخ سالم».
    private func unit(_ t: [Token], _ i: Int) -> Int {
        var j = i; while Letters.titles.contains(key(t, j)), isName(t, j + 1) { j += 1 }
        while ["عبد", "ابو", "ابي", "ام"].contains(key(t, j)), !key(t, j + 1).isEmpty { j += 1 }
        return ["الدين", "الله"].contains(key(t, j + 1)) ? j + 2 : j + 1
    }
    private func text(_ t: ArraySlice<Token>) -> String { Letters.clean(t.map(\.text).joined(separator: " ")) }
    static func word(_ s: String, _ key: String? = nil) -> Token { Token(kind: .word, text: s, key: key ?? Letters.fold(s), blank: true) }

    /// «عيال سعد: محمد، ما ادري اسم الثالث», "Ali, bu kadar", "Osman'ın çocukları kimdi".
    private mutating func withoutChat(_ t: [Token], _ s: String) -> [Token] {
        guard t.contains(where: { $0.isWord && SpokenWords.isTalk([$0.key]) }) || SpokenWords.isGreeting(t.prefix { $0.isWord }.map(\.key)) || t.last(where: \.isWord)?.key == "kim" else { return t }
        var parts: [(sign: Token?, words: [Token])] = [(nil, [])]
        for x in t { if x.isSeparator || x.isColon { parts.append((x, [])) } else { parts[parts.count - 1].words.append(x) } }
        func talks(_ p: [Token]) -> Bool { let w = p.filter(\.isWord).map(\.key); return !w.isEmpty && SpokenWords.isTalk(w) }
        // "Osman'ın çocukları kimdi?" and on the next line their names
        if !parts.dropFirst().contains(where: { !$0.words.isEmpty }), let a = t.lastIndex(where: { $0.isWord && !SpokenWords.asked.contains($0.key) }), a + 1 < t.count, t[a + 1].isWord, Words.turkishKid.contains(key(t, a)), t[..<a].contains(where: \.genitive), !SpokenWords.isTalk(t[...a].map(\.key)) { return Array(t[...a]) + [Token(kind: .colon)] }
        let bad = parts.map { talks($0.words) }; guard bad.contains(true) else { return t }
        var o: [Token] = [], lost: [String] = []
        for (n, p) in parts.enumerated() {
            if bad[n] { lost.append(text(p.words[...])); continue }
            if let x = p.sign, !(o.isEmpty || n > 0 && bad[n - 1] && x.isColon) { o.append(x) }
            o += p.words
        }
        while let l = o.last, l.isSeparator { o.removeLast() }
        // a message with its sender, «سعود: ممكن تكتبون …», or a polite line around no name: "Sayın yetkili, liste ektedir"
        if !o.contains(where: \.isWord) || !holdsNames(text(o[...])) && !o.contains(where: { isKin($0.key) }) || zip(parts, bad).contains(where: { $1 && $0.sign?.isColon ?? false }) && !o.contains(where: { isKin($0.key) }) { skip(s, .notNames); return [] }
        for l in lost { skip(l, .notNames) }
        return o
    }
    /// «تصحيح: سعد عنده فهد», «عفوا ناسي ولد غازي سعد», "Pardon, Ali'nin oğlu Can": the list goes on behind these words.
    private mutating func corrected(_ t0: [Token], _ s: String) -> [Token] {
        var i = 0, found = false
        while i < t0.count, t0[i].isWord ? SpokenWords.correction.contains(t0[i].key) || found && SpokenWords.withCorrection.contains(t0[i].key) || ["ozur", "kusura"].contains(t0[i].key) : found && (t0[i].isSeparator || t0[i].isColon) { found = true; i += 1 }
        guard found else { return ["ولد", "بنت"].contains(key(t0, 0)) && t0.contains(where: { ["اسمه", "اسمها"].contains($0.key) }) ? forgotten(t0) : t0 }
        let t = Array(t0[i...])
        // «بدر مو فهد», "Veli değil Can"
        if let n = t.firstIndex(where: { ["degil", "مو", "مب", "مش", "وليس", "ليس", "بدل", "not"].contains($0.key) }), case .person(let a)? = chunks(Array(t[..<n])).only, case .person(let b)? = chunks(t[(n + 1)...].filter { !$0.isSeparator && !["olacak", "olmali", "olacakti", "dogrusu"].contains($0.key) }).only, a.up.isEmpty, b.up.isEmpty {
            let new = t[n].key == "degil" ? b : a, old = t[n].key == "degil" ? a : b, l = reading.entries.filter { !$0.isReference && Letters.key($0.name) == old.key }
            if let e = l.only, !reading.entries.contains(where: { Letters.key($0.name) == new.key && $0.father == e.father }) {
                for i in reading.entries.indices where Letters.key(reading.entries[i].name) == old.key { reading.entries[i].name = new.name }
                if let f = e.father { named["\(f)|\(old.key)"] = nil; named["\(f)|\(new.key)"] = e.id }; return []
            }
        }
        if !t.contains(where: \.isWord) || t.contains(where: { ["degil", "مو", "مش", "وليس", "ليس", "بدل"].contains($0.key) }) { skip(s, .notNames); return [] }
        return forgotten(t)
    }
    /// «ولد غازي سعد», «بنت محمد اسمها ريم», «ولد ثالث لسعد اسمه خالد»: a child of somebody the list knows.
    private func forgotten(_ t: [Token]) -> [Token] {
        guard ["ولد", "ابن", "بنت", "ابنه"].contains(key(t, 0)), !t.contains(where: { $0.isColon || $0.isSeparator }) else { return t }
        var i = 1; while SpokenWords.rank.contains(key(t, i)) || ListMarks.nth.contains(where: { $0.contains(key(t, i)) }) || ["ثاني", "ثالث", "رابع", "خامس", "اخر", "جديد", "عند", "ل"].contains(key(t, i)) { i += 1 }
        guard i < t.count, t[i].isWord else { return t }
        var father = Array(t[i..<min(unit(t, i), t.count)]); let named = t.firstIndex { ["اسمه", "اسمها", "واسمه", "واسمها"].contains($0.key) }
        if let n = named, n > i { father = Array(t[i..<n]) }
        if let f = father.first, f.key.first == "ل", !heard(f.key), heard(String(f.key.dropFirst())) { father[0].text = String(f.text.dropFirst()); father[0].key = String(f.key.dropFirst()) }
        let rest = Array(t[(named.map { $0 + 1 } ?? i + father.count)...])
        guard heard(Letters.key(text(father[...]))), rest.contains(where: \.isWord), named != nil || !heard(Letters.key(text((father + rest)[...]))) else { return t }
        return [TextReader.word(key(t, 0) == "بنت" || key(t, 0) == "ابنه" ? "بنات" : "أبناء")] + father + [Token(kind: .colon)] + rest
    }
    /// "Ali nin çocukları" → "Ali'nin çocukları"; "Ali's daughter Elif" → "Ali's daughters: Elif"
    private func joined(_ t0: [Token]) -> [Token] {
        var t = t0, i = 1
        if let g = t.firstIndex(where: \.genitive), ["son", "daughter", "child"].contains(key(t, g + 1)), isName(t, g + 2), !t.contains(where: \.isColon) { t[g + 1] = TextReader.word(["son": "sons", "daughter": "daughters"][key(t, g + 1)] ?? "children"); t.insert(Token(kind: .colon), at: g + 2) }
        // "Ayten, Aydın ve Ayla oldu"
        var n = t.count; while n > 0, case .stop = t[n - 1].kind { n -= 1 }
        if n > 2, ["oldu", "dogdu", "olmus", "dogmus"].contains(key(t, n - 1)), let l = t[n - 2].text.first, known(key(t, n - 2)) || l.isUppercase && t[..<(n - 2)].contains(where: { $0.isSeparator || Words.conj.contains($0.key) }) {
            t.removeSubrange((n - 1)...)
            // "Ali Sevim'le evlendi, Cem ve Ceyda oldu"
            if let v = t.firstIndex(where: { $0.isWord && $0.key == "evlendi" }), v + 2 < t.count, t[v + 1].isSeparator, !t.contains(where: { $0.isColon || isKin($0.key) }) { t.replaceSubrange((v + 1)...(v + 1), with: [TextReader.word("çocukları"), Token(kind: .colon)]) }
            // "Mustafa'dan Ayten, Aydın ve Ayla oldu"
            if case let q = t[0].text.split(separator: "'"), q.count == 2, ["den", "dan", "ten", "tan"].contains(Letters.fold(String(q[1]))), case let f = Letters.fold(String(q[0])), heard(f), !KnownNames.isFemale(f), !t.contains(where: { $0.isColon || isKin($0.key) }) {
                t[0].text = String(q[0]); t[0].key = f; t[0].genitive = true; t.insert(contentsOf: [TextReader.word("çocukları"), Token(kind: .colon)], at: 1)
            }
        }
        // "… iki oğlu oldu, biri Mustafa biri Kemal"
        if t.indices.filter({ key(t, $0) == "biri" && isName(t, $0 + 1) }).count > 1 { for j in t.indices where key(t, j) == "biri" { t[j] = Token(kind: .comma, text: ",") } }
        while i < t.count {
            if t[i].isWord, ["nin", "nun", "in", "un"].contains(t[i].key), t[i - 1].isWord, !t[i - 1].genitive {
                var j = i + 1; while j < t.count, t[j].isNumber || t[j].isWord && TurkishWords.rank.contains(t[j].key) || { if case .stop = t[j].kind { return true }; return false }() { j += 1 }
                if Words.turkishKid.contains(key(t, j)) || Words.kids[key(t, j)] != nil || TurkishWords.relation([key(t, j)], bare: false)?.speaker == .his || TurkishWords.fromSpouse.contains(key(t, j)) || key(t, j) == "ailesi" { t[i - 1].genitive = true; t.remove(at: i); continue }
            }
            i += 1
        }
        return t
    }
    /// Whole lists in brackets: «سلمان عنده (بدر، فهد)», «عيال هلال ٣ (سالم وحمد)», "Mehmet → (Eda, Seda)". Brackets behind a name stay what they are. A line may hold several such lists.
    private func opened(_ t0: [Token]) -> [[Token]] {
        guard t0.contains(where: { if case .group = $0.kind { return true }; return false }) else { return [t0] }
        var t = t0, i = 0, done: [[Token]] = []
        func open(_ r: Range<Int>, _ g: [Token]) {
            t.replaceSubrange(r, with: g); i = r.lowerBound + g.count
            if i < t.count, isName(t, i), t[(i + 1)...].contains(where: { if case .group = $0.kind { return true }; return false }) { done.append(Array(t[..<i])); t.removeSubrange(..<i); i = 0 }
        }
        while i < t.count {
            guard case .group(let g) = t[i].kind, let f = g.first(where: \.isWord), !Words.sonJoin.contains(f.key), !Words.daughterJoin.contains(f.key), !Words.mother.contains(f.key), f.key != "من", !g.contains(where: { $0.isWord && isKin($0.key) }) else { i += 1; continue }
            let names = chunks(g).reduce(0) { n, c in switch c { case .person: return n + 1; case .spaced(let u): return n + u.count; default: return n - 100 } }
            var a = i; while a > 0, t[a - 1].isNumber || Words.fill[key(t, a - 1)] != nil { a -= 1 }
            let p = a == 0 ? nil : t[a - 1], alone = !t.enumerated().contains { $0 != i && ($1.isWord || $1.isNumber) }
            // one name may be his by-name or his family: «عيال سلمان (بومحمد)»
            let sure = names > 1 || names == 1 && known(f.key) && !["ابو", "ام", "ابي"].contains(f.key) && !f.key.hasPrefix("ال")
            if names > 0, let p = p, p.isColon || p.isArrow || p.isWord && isKin(p.key) && a > 0 && !(a == 1 && Words.kids[p.key]?.form == .construct) { open(i..<(i + 1), g); continue }
            if sure, alone { open(i..<(i + 1), g); continue }
            if sure, bracketLists, i > 0, i + 1 == t.count, t[..<i].allSatisfy({ $0.isWord && !isKin($0.key) }) { open(i..<(i + 1), [Token(kind: .colon)] + g); continue }
            let construct = Words.kids[key(t, 0)]?.form == .construct && a > 1, plain = a < i && a > 0 && t[..<a].allSatisfy { $0.isWord && !isKin($0.key) || Words.sonJoin.contains($0.key) } && t[a..<i].contains(where: \.isNumber)
            if construct && (sure || names == 1 && a < i) || plain && names > 0, !t[..<i].contains(where: \.isColon) { open(a..<(i + 1), [Token(kind: .colon)] + g); continue }
            i += 1
        }
        return done + (t.isEmpty ? [] : [t])
    }
    /// «الأول بدر», «اكبرهم محمد», «ابنه الاكبر علي», «الكبير: محمد», "en büyüğü Ali": the word that counts is no part of the name. «محمد الكبير» keeps his.
    private mutating func ordered(_ t0: [Token]) -> [Token] {
        var t = t0
        func bareKey(_ i: Int, _ s: Set<String>) -> (hit: Bool, and: Bool) { let k = key(t, i); return s.contains(k) ? (true, false) : (k.first == "و" && s.contains(String(k.dropFirst())), true) }
        let many = t.indices.filter { bareKey($0, SpokenWords.nth).hit && isName(t, $0 + 1) }.count > 1
        // «جدنا الكبير سعد», «يوسف الجد الأكبر», «محمد جد العائلة»
        if SpokenWords.founder.contains(key(t, 0)), SpokenWords.rank.contains(key(t, 1)), isName(t, 2) || t.count > 3 && t[2].isColon { t.remove(at: 1) }
        if t.count > 2, isName(t, 0), let g = t.firstIndex(where: { ["الجد", "جد", "جدنا"].contains($0.key) }), g > 0, t[..<g].allSatisfy({ $0.isWord && !isKin($0.key) || Words.sonJoin.contains($0.key) || $0.isDash || $0.isSeparator }), t[(g + 1)...].allSatisfy({ SpokenWords.ofFamily.contains($0.key) }) || t[g].key == "جدنا" && t.count == g + 1 { t.removeSubrange(g...); while let l = t.last, l.isSeparator { t.removeLast() } }
        // «احمد يوسف الابن», «يوسف احمد الحفيد»: he and his father
        if t.count > 1, let l = t.last, ["الابن", "الحفيد", "الحفيده", "البنت"].contains(l.key), t.dropLast().allSatisfy({ $0.isWord && !isKin($0.key) }) { t.removeLast(); if case let e = unit(t, 0), e < t.count, unit(t, e) == t.count { t.insert(TextReader.word(l.key == "البنت" || l.key == "الحفيده" ? "بنت" : "بن"), at: e) } }
        // «اول واحد راشد»
        if ["اول", "ثاني", "ثالث", "رابع", "خامس", "سادس", "سابع", "ثامن", "تاسع", "عاشر", "اخر"].contains(key(t, 0)), ["واحد", "واحده", "ولد", "بنت"].contains(key(t, 1)), isName(t, 2) || t.count > 3 && t[2].isColon { let girl = key(t, 1) == "بنت"; t.removeFirst(t[2].isColon ? 3 : 2); if girl { t.insert(TextReader.word("البنت"), at: 0) } }
        if key(t, 0) == "الشايب", t.count > 1, isName(t, 1), known(key(t, 1)) { t.removeFirst() }
        var i = 0
        while i < t.count {
            // «أكبر عياله محمد», «اكبر عيال سعد محمد» and on the next line «ثم علي»
            if SpokenWords.most.contains(key(t, i)), let k = Words.kids[key(t, i + 1)], isName(t, i + 2) {
                t.remove(at: i); if i > 0 || t.contains(where: \.isColon) { continue }
                if k.form != .construct { t.insert(Token(kind: .colon), at: 1); firstborn = (line, [t[0]]) } else if case let e = unit(t, 1), isName(t, e) { t.insert(Token(kind: .colon), at: e); firstborn = (line, Array(t[..<e])) }
                return t
            }
            if i == 0, SpokenWords.then.contains(key(t, 0)), isName(t, 1) { t.remove(at: 0); if let e = firstborn, line <= e.line + 1, !t.contains(where: { $0.isColon || isKin($0.key) }) { firstborn = (line, e.head); return e.head + [Token(kind: .colon)] + t }; continue }
            if i > 0, bareKey(i, SpokenWords.then).hit, isName(t, i + 1), t[i - 1].isWord || t[i - 1].isSeparator { t[i] = Token(kind: .comma, text: ","); i += 1; continue }
            // "En büyük çocuk Rüstem", "Ortanca Hamza"
            if i == 0 || t[i - 1].isSeparator || t[i - 1].isColon, ["en", "ortanca", "ilk", "son", "buyuk", "kucuk"].contains(key(t, i)) {
                var e = i, sure = key(t, i) == "ortanca"; if key(t, e) == "en" { e += 1; sure = true }; if ["ortanca", "ilk", "son", "buyuk", "kucuk", "yasli", "yaslimiz", "yaslisi", "genc", "genci"].contains(key(t, e)) { e += 1 } else { e = i }
                while ["cocuk", "oglan", "kiz", "erkek", "ogul"].contains(key(t, e)) { e += 1; sure = true }
                if e > i, sure, isName(t, e) { t.removeSubrange(i..<e); continue }
            }
            let r = bareKey(i, SpokenWords.rank); guard r.hit else { i += 1; continue }
            var a = i, e = i + 1; while bareKey(e, SpokenWords.rank).hit, !bareKey(e, SpokenWords.rank).and { e += 1 }
            if a > 0, ["en", "the"].contains(key(t, a - 1)) { a -= 1 }
            let p = a == 0 ? nil : t[a - 1], son = p.map { $0.isWord && isKin($0.key) } ?? false
            guard p == nil || p!.isSeparator || p!.isColon || p!.isNumber || r.and || son || many && SpokenWords.nth.contains(key(t, i)) else { i += 1; continue }
            if e < t.count, t[e].isColon || t[e].isDash, t[(e + 1)...].contains(where: \.isWord) {
                if son { t.removeSubrange(a..<e) } else if p == nil || p!.isSeparator { t.removeSubrange(a...e) } else { i = e }
                continue
            }
            guard isName(t, e) || son && e < t.count else { i = e; continue }
            // "En büyükleri Abdurrahman'dı"
            if e < t.count, let c = t[e].text.lastIndex(of: "'"), ["di", "du", "ti", "tu", "dir", "dur", "tir", "tur"].contains(Letters.fold(String(t[e].text[t[e].text.index(after: c)...]))) { t[e].text = String(t[e].text[..<c]); t[e].key = Letters.fold(t[e].text); t[e].genitive = false }
            t.replaceSubrange(a..<e, with: p?.isWord ?? false && !son ? [Token(kind: .comma, text: ",")] : [])
        }
        return t
    }
    /// «جدي ناصر كان عنده سعد», «سعد عنده فهد بس», «هذولا عيال جاسم», "sadece Ali".
    private mutating func smallWords(_ t0: [Token]) -> [Token] {
        var t = t0
        while let f = t.first, f.isWord, SpokenWords.these.contains(f.key) || SpokenWords.front.contains(f.key) && isName(t, 1), t.count > 1 { t.removeFirst(); if let g = t.first, g.isColon || ["هم", "are", "is"].contains(g.key) { t.removeFirst() } }


        t = sonsAfter(t)
        var i = 0, several = false
        while i < t.count {
            let k = key(t, i)
            // «علي لسا ما تزوج»
            if ["لسا", "لسه", "لسى", "للحين", "للان"].contains(k), i > 0, i + 1 < t.count, case .remark = t[i + 1].kind { t.remove(at: i); continue }
            // "Ali - 3 çocuk - İstanbul", "Dedem Halis, 5 çocuk babası"
            if t[i].isNumber, i > 0, key(t, i + 1) == "cocuk" || ArabicLine.isKidNoun(key(t, i + 1)), case let more = ["babasi", "annesi", "sahibi"].contains(key(t, i + 2)), case let e = more ? i + 3 : i + 2, more || t[i - 1].isDash && e + 1 < t.count && t[e].isSeparator, t[e...].allSatisfy({ if case .remark = $0.kind { return true }; return $0.isSeparator }), t[..<i].contains(where: \.isWord) { t.replaceSubrange(i..<e, with: [Token(kind: .remark(dead: false), text: text(t[i..<e]))]); i += 1; continue }
            // «فلاح ولده صقر وصقر ولده نايف»
            if ["ولده", "ابنه"].contains(k), i > 0, isName(t, i - 1), isName(t, i + 1), !t.contains(where: \.isColon), t.indices.filter({ $0 > 0 && ["ولده", "ابنه"].contains(key(t, $0)) && isName(t, $0 - 1) }).count > 1 || several { several = true; t[i] = TextReader.word("عنده") }
            // «عبدالله عنده زوجتين»
            if i > 0, isKin(k), t[(i + 1)...].count < 3, let l = t.last, ["زوجتين", "زوجتان", "زوجات", "حرمتين", "حريم", "نسوان", "مرتين"].contains(l.key), t[(i + 1)...].dropLast().allSatisfy({ $0.isNumber || ArabicLine.numberWords.contains($0.key) }) { t = Array(t[..<i]) + [Token(kind: .remark(dead: false), text: text(t[i...]))]; break }
            if i > 0, t[i - 1].isSeparator, SpokenWords.front.contains(k), isName(t, i + 1) { t.remove(at: i); continue }
            if SpokenWords.before.contains(k), i > 0, isKin(key(t, i + 1)) || ["متزوج", "تزوج", "انجب", "خلف", "جاب", "ما", "له"].contains(key(t, i + 1)) { t.remove(at: i); continue }
            if SpokenWords.behind.contains(k), i > 0, i + 1 == t.count || !t[i + 1].isWord || isKin(key(t, i + 1)), t[i - 1].isWord || t[i - 1].isNumber || i + 1 == t.count { t.remove(at: i); continue }
            // «ما عنده غير بنت» is «ما عنده إلا بنت»
            if ["غير", "سوي", "سواه"].contains(k), i > 0, isKin(key(t, i - 1)) || ["ماعنده", "ماعندها", "ماله"].contains(key(t, i - 1)) { t[i] = TextReader.word("إلا") }
            // «نورة وديمة» are two, «وديمة» on a line of her own is one name
            if k == "وديمه", i > 0, t[i - 1].isWord, !isKin(key(t, i - 1)), !Words.sonJoin.contains(key(t, i - 1)) { t.replaceSubrange(i...i, with: [Token(kind: .comma, text: ","), TextReader.word("ديمة")]) }
            i += 1
        }
        return t
    }
    /// Relatives as labels: «الأب: طلال», «اخوانه: عيسى», «انا محمد وابوي خالد», "Fatma (eşi)". `Kin` knows them by their Turkish words. Each gets a line of its own.
    private mutating func roles(_ t0: [Token]) -> [[Token]] {
        var t = t0
        if t.count > 1, let l = t.last, let r = { () -> Token? in if case .group(let g) = l.kind, g.count == 1 { return g[0] }; return l.isWord && t.count > 2 && t[t.count - 2].isDash ? l : nil }(), r.isWord, TurkishWords.spouse.contains(r.key) || SpokenWords.wives.contains(r.key) || ["babasi", "kardesi", "wife", "اخوه"].contains(r.key) {
            let name = Array(t[..<(t.count - (l.isWord ? 2 : 1))])
            if name.contains(where: \.isWord), name.allSatisfy({ $0.isWord || !($0.isSeparator || $0.isColon || $0.isArrow) }), !name.contains(where: { isKin($0.key) }) { t = [r] + (["babasi", "kardesi", "اخوه"].contains(r.key) ? [Token(kind: .colon)] : []) + name }
        }
        guard let i = t.firstIndex(where: \.isWord), Letters.hasArabic(t[i].text), !Words.isNamed.contains(key(t, i + 1)) || SpokenWords.me.contains(t[i].key) else { return [t] }
        var cuts: [(at: Int, keys: [String], next: Int)] = [], n = i, speaks = self.speaks
        // where a word for a relative begins, what `Kin` calls him, and where his name begins
        func role(_ n: Int) -> (keys: [String], next: Int)? {
            let k = key(t, n); guard !k.isEmpty else { return nil }
            let start = n == i || !t[n - 1].isWord || speaks && isKin(t[n - 1].key) && !["عيال", "ابناء", "اولاد", "بنات"].contains(t[n - 1].key), and = k.first == "و" && !Words.kin.contains(k); if !start, !and { return nil }
            let q = and && SpokenWords.bare[k] == nil && SpokenWords.mine[k] == nil ? String(k.dropFirst()) : k
            func colon(_ j: Int) -> Bool { j < t.count && (t[j].isColon || t[j].isDash) }
            // «عندي ٣ اعمام: خالد وفهد»
            if ["عندي", "لي"].contains(q), n == i { var j = n + 1; while j < t.count, t[j].isNumber || ArabicLine.numberWords.contains(key(t, j)) { j += 1 }; if let r = SpokenWords.several[key(t, j)] { j += 1; while j < t.count, t[j].isNumber || ArabicLine.numberWords.contains(key(t, j)) { j += 1 }; if colon(j) || isName(t, j) { return ([r], j) } } }
            if SpokenWords.me.contains(q) { var j = n + 1; while SpokenWords.myName.contains(key(t, j)) || Words.isNamed.contains(key(t, j)) || colon(j) { j += 1 }; return isName(t, j) && !["عندي", "وعندي"].contains(key(t, j)) && SpokenWords.mine[key(t, j)] == nil && (n == i || speaks || colon(n + 1)) && (j > n + 1 || known(key(t, j)) || Letters.titles.contains(key(t, j))) ? (["ben"], j) : nil }
            if ["ابو", "ابا", "والد"].contains(q), let r = ["جدي": "dedemin", "ابوي": "babamin", "ابي": "babamin", "جدنا": "dedemin"][key(t, n + 1)], isName(t, n + 2) || colon(n + 2) { return ([r, "babasi"], n + 2) }
            var j = n + 1; while SpokenWords.rank.contains(key(t, j)) { j += 1 }
            if let r = SpokenWords.mine[q], colon(j) || and && n == i && k != "وجدي" && q != "ابي" && known(key(t, j)) || speaks && j < t.count && (q != "ابي" || heard(key(t, j)) || Words.isNamed.contains(key(t, j))) { if Words.isNamed.contains(key(t, j)) { j += 1 }; return ([r], j) }
            if speaks, let r = ["عيالي": "cocuklarim", "اولادي": "cocuklarim", "ابنائي": "cocuklarim", "بناتي": "kizlarim"][q], colon(j) || isName(t, j) { return ([r], j) }
            // «سعد / أبوه فهد / جده محمد»
            if n == i, lastListed != nil, ["ابوه", "والده", "ابوها", "والدها", "جده", "جدها", "اخوه", "اخوها", "اخوانه", "عمه", "عمها", "اعمامه"].contains(q), let r = SpokenWords.his[q], isName(t, j), known(key(t, j)), !t[j...].contains(where: { $0.isColon || isKin($0.key) && !Words.sonJoin.contains($0.key) }) { return ([r], j) }
            guard colon(j), t[(j + 1)...].contains(where: { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }) else { return nil }
            if let r = SpokenWords.his[q] { return ([r], j) }
            if let r = SpokenWords.bare[q], sheeted || kin[.his] != nil || lastListed != nil && k != "الجد" && !Words.mother.contains(k) || r == "baba" { return ([r], j) }
            return nil
        }
        while n < t.count { if let r = role(n) { cuts.append((n, r.keys, r.next)); speaks = speaks || SpokenWords.mine[t[n].key.first == "و" ? String(t[n].key.dropFirst()) : t[n].key] != nil; n = max(r.next, n + 1) } else { n += 1 } }
        guard let first = cuts.first, first.at == i || speaks || cuts.count > 1 else { return [t] }
        func trim(_ x: ArraySlice<Token>) -> [Token] { var x = x; while let l = x.last, l.isSeparator || l.key == "و" { x.removeLast() }; return Array(x) }
        var o: [[Token]] = []
        let head = trim(t[..<first.at]); if head.contains(where: \.isWord) { o.append(head) }
        for (c, x) in cuts.enumerated() {
            var names = trim(t[x.next..<(c + 1 < cuts.count ? cuts[c + 1].at : t.count)])
            // «ابوي سعود وعياله انا فهد ومحمد»: محمد is my brother
            if x.keys == ["ben"], x.at > 0, isKin(key(t, x.at - 1)) || t[x.at - 1].isColon && isKin(key(t, x.at - 2)), let j = names.indices.dropFirst().first(where: { names[$0].isSeparator || conjunction(names[$0]) }), names[j...].allSatisfy({ $0.isWord && !isKin($0.key) || $0.isSeparator }) {
                o.append([TextReader.word(t[x.at].text, "ben")] + named(x.keys, names[..<j])); o.append([TextReader.word("", "kardeslerim"), Token(kind: .colon)] + Array(names[j...].drop(while: \.isSeparator))); continue
            }
            let said = x.keys.enumerated().map { TextReader.word($0 == 0 ? t[x.at].text : t[x.at + 1].text, $1) }
            // «واخوي سعد بن خالد عنده خالد وبدر», «ابوي: سعود وعياله فهد ومحمد»: who he is, and then his children
            if case .group(let g)? = names.last?.kind, let f = g.first, isKin(f.key) { names = names.dropLast() + g }
            if names.contains(where: { isKin($0.key) }) { names = Array(names.drop { $0.isColon || $0.isDash }) }
            if let k = names.firstIndex(where: { isKin($0.key) && !Words.sonJoin.contains($0.key) }), k > 0, names[..<k].contains(where: \.isWord), !names[..<k].contains(where: { $0.isSeparator || $0.isColon }) {
                // «جدتي حصة عيالها: محمد وعلي»: sons of the grandfather
                if let w = ["babaannem": "dedemin", "annem": "babamin"][x.keys[0]], case let r = Array(names[(k + 1)...].drop { $0.isColon }), r.contains(where: \.isWord) { o.append(said + named(x.keys, names[..<k])); o.append([TextReader.word("", w), TextReader.word(names[k].text, "cocuklari"), Token(kind: .colon)] + r); continue }
                o.append(said + named(x.keys, names[..<k])); if names[(k + 1)...].contains(where: \.isWord) { o.append(names) }; continue }
            o.append(said + named(x.keys, names[...]))
        }
        return o
    }
    /// «اخوي سعد بن خالد» of somebody whose father خالد is known: his name alone.
    private func named(_ keys: [String], _ t: ArraySlice<Token>) -> [Token] {
        let his = ["babasi": "FF", "dedesi": "FFF", "abisi": "F", "kardesi": "F", "kardesleri": "F", "ablasi": "F", "amcasi": "FF", "amcalari": "FF"]
        guard keys.count == 1, let p = ["abim": "F", "ablam": "F", "kardeslerim": "F", "amcam": "FF", "amcalarim": "FF", "babam": "FF"][keys[0]] ?? his[keys[0]], let j = t.firstIndex(where: { Words.sonJoin.contains($0.key) || Words.daughterJoin.contains($0.key) }), let f = kin[his[keys[0]] != nil ? .his : .mine]?.at[p]?.only, key(Array(t), j - t.startIndex + 1) == Letters.words(reading.entries[f].name).first else { return Array(t) }
        return Array(t[..<j])
    }
    /// «عائلة سعد بن فهد», «عائلة الجد يوسف», "Hasan ailesi" above his children name the father. «عائلة الفارس» is a surname.
    private mutating func family(_ t0: [Token]) -> [Token] {
        var t = t0; if t.count > 2, ["شجره", "مشجره"].contains(key(t, 0)) { t.removeFirst() }
        let label = below.map { l -> Bool in let w = Letters.words(String(Mark(l).rest.prefix(60))); return w.first.map { k in (Words.kids[k] ?? (k.first == "و" ? Words.kids[String(k.dropFirst())] : nil)).map { $0.form != .construct || w.count == 1 } ?? (k == "cocuklari") } ?? false } ?? false
        if t.count > 1, ["عايله", "اسره"].contains(key(t, 0)), t.dropFirst().allSatisfy({ !$0.isSeparator && !$0.isColon }) {
            var i = 1, sure = false; while ["الجد", "جدنا", "المرحوم", "الوالد"].contains(key(t, i)) || i < t.count && !t[i].isWord { sure = sure || t[i].isWord; i += 1 }
            guard isName(t, i), !key(t, i).hasPrefix("ال") || known(key(t, i)), heard(Letters.key(text(t[i..<min(unit(t, i), t.count)]))) else { return t0 }
            let first = below.flatMap { Letters.words(Mark($0).rest).first }
            guard sure || label || t.contains(where: { Words.sonJoin.contains($0.key) }) || first != nil && first != key(t, i) && !["عيال", "ابناء", "اولاد", "ذريه"].contains(first!) else { return t0 }
            // «عائلة يوسف وزوجته مريم»
            if let j = t.indices.first(where: { $0 > i && ["والجده", "وزوجته", "وحرمه", "والوالده", "وام"].contains(t[$0].key) }), j + 1 < t.count, t[(j + 1)...].allSatisfy(\.isWord) { let w = text(t[(j + 1)...]); skip(w, .wife); spouse = w; t.removeSubrange(j...) }
            return [TextReader.word("عيال")] + t[i...]
        }
        if t.count > 1, t.last?.key == "ailesi", label || t[t.count - 2].genitive, t.dropLast().allSatisfy(\.isWord), t[t.count - 2].genitive || heard(Letters.key(text(t[..<(t.count - 1)]))) { t[t.count - 2].genitive = true; t[t.count - 1] = TextReader.word("çocukları"); t.append(Token(kind: .colon)); return t }
        return t0
    }
    /// «سعد ٣ عيال: ناصر، فهد» → «سعد عنده ٣ عيال: …»
    private func counting(_ t0: [Token]) -> [Token] {
        guard let i = t0.indices.dropFirst().first(where: { t0[$0].isNumber || ArabicLine.numberWords.contains(t0[$0].key) }), ArabicLine.isKidNoun(key(t0, i + 1)), isName(t0, i - 1), t0[i - 1].key != "ب", !t0[..<i].contains(where: { x in ArabicLine.begot.contains(x.key) && x.key != t0[0].key || x.key.hasSuffix("رزق") || x.key.hasSuffix("رزقه") }), !t0[..<i].contains(where: { isKin($0.key) || $0.isSeparator || $0.isColon }) else { return t0 }
        var t = t0; t.insert(TextReader.word("عنده"), at: i); return t
    }

    // MARK: wives
    /// Whose wife a line named last, and the wives of one man on lines of their own.
    struct Wed { var entry = -1, rank = 0, name: String?, line = 0 }
    /// "1. eşi Safiye: Hasan, Hüseyin", "2. eşinden çocukları: Zeynep", «الزوجة الثانية سارة: خالد», «من سارة: فهد»: children of the man above. True if the line is done.
    mutating func wifeLine(_ t: [Token], _ m: Mark, _ s: String) -> Bool {
        guard m.style == .none || m.style == .number, !t.isEmpty, !stack.isEmpty || wed.entry >= 0 else { return false }
        var i = 0, rank = m.path.last ?? 0, said = false, from = false
        func order(_ k: String) -> Int? { ["birinci", "ikinci", "ucuncu", "dorduncu"].firstIndex(of: k).map { $0 + 1 } ?? (k == "ilk" ? 1 : k == "diger" || k == "obur" || k == "son" ? 2 : nil) ?? ["الاولي", "الثانيه", "الثالثه", "الرابعه"].firstIndex(of: k).map { $0 + 1 } ?? (k == "الاخيره" || k == "الجديده" ? 2 : nil) }
        while i < t.count {
            let k = key(t, i), w = k.first == "و" ? String(k.dropFirst()) : k
            if t[i].isNumber, !said { rank = Int(t[i].text) ?? 0 } else if case .stop = t[i].kind, !said {} else if let r = order(w) { rank = r } else if w == "من", !from, i == 0 { from = true }
            else if !said, ["زوجه", "حرم", "عقيله", "مره", "زوجات"].contains(w), isName(t, i + 1), order(key(t, i + 1)) == nil { return false }          // «زوجة مشاري: شهد»
            else if !said, SpokenWords.wives.contains(k) || SpokenWords.wives.contains(w) || TurkishWords.spouse.contains(k) || k == "es" || k == "esi" { said = true } else if !said, TurkishWords.fromSpouse.contains(k) { said = true; from = true } else { break }
            i += 1
        }
        while ["olan", "dogan"].contains(key(t, i)) { i += 1 }
        // "Safiye'den çocukları: …"
        var name: String?
        if !said, !from, i == 0, t[0].isWord, case let q = t[0].text.split(separator: "'"), q.count == 2, ["den", "dan", "ten", "tan"].contains(Letters.fold(String(q[1]))), KnownNames.isFemale(Letters.key(String(q[0]))) { name = String(q[0]); i = 1; from = true }
        guard said || from else { return false }
        let colon = t.firstIndex(where: \.isColon), kids = t.indices.first { $0 >= i && isKin(key(t, $0)) }
        if name == nil, i < t.count, isName(t, i), said || KnownNames.isFemale(key(t, i)) || key(t, i) == "ام" {
            var e = unit(t, i); while e < t.count, t[e].isWord, !isKin(key(t, e)) || Words.daughterJoin.contains(key(t, e)) && isName(t, e + 1), !(key(t, e).first == "و" && isKin(String(key(t, e).dropFirst()))) { e += 1 }
            name = text(t[i..<min(e, t.count)]).components(separatedBy: "'")[0]; i = min(e, t.count)
        } else if name == nil, i < t.count, isName(t, i) { return false }
        // «زوجاته: نورة وريم»
        if name == nil, said, !from, let c = colon, c == i, kids == nil, case let w = chunks(Array(t[(c + 1)...])).compactMap({ x -> Mention? in if case .person(let p) = x { return p }; return nil }), w.count > 1,
           t[..<c].contains(where: { SpokenWords.severalWives.contains($0.key) }) || rank == 0 && w.allSatisfy({ KnownNames.isFemale($0.key) }) { for p in w { skip(p.name, .wife) }; return true }
        // "1. eşi: Safiye" only names her; her children may follow
        if name == nil, said, !from, let c = colon, c == i, kids == nil, case .person(let p)? = chunks(Array(t[(c + 1)...])).only { wed = Wed(entry: wed.entry, rank: rank, name: p.name, line: line); return false }
        if name == nil, let c = colon, c == i, let k = kids, k > c, case .person(let p)? = chunks(Array(t[(c + 1)..<k])).last { name = p.name }
        var a = kids.map { $0 + 1 } ?? i; if key(t, a - 1).isEmpty == false, isKin(key(t, a)) { a += 1 }
        while a < t.count, t[a].isColon || t[a].isSeparator || t[a].isNumber { a += 1 }
        let names = Array(t[min(a, t.count)...]), deeper = below.map { Mark($0).style != .none || Mark($0).indent > m.indent } ?? false
        let says = names.contains { $0.isWord }; guard says || colon != nil || kids != nil || deeper else { if let n = name { wed = Wed(entry: wed.entry, rank: rank, name: n, line: line) }; return false }
        // the man: the one of the wife before, or the last of the lines above
        if wed.entry >= 0, let x = stack.firstIndex(where: { $0.entry == wed.entry }) { stack.removeSubrange((x + 1)...); stack[x].open = false }
        else if wed.entry >= 0, rank > 1 { stack = []; push(Mark(""), wed.entry) }
        guard let man = stack.last?.entry, man >= 0 else { return false }
        wed = Wed(entry: man, rank: rank, name: nil, line: line)
        if let n = name { skip(n, .wife); spouse = n }
        var k = m; k.style = .none; k.path = []
        tell([TextReader.word(Letters.hasArabic(s) ? "أولاده" : "çocukları"), Token(kind: .colon)] + names, k, s); return true
    }
    /// «الزوجة: نورة» and on the next line «الأولاد: …»: she is their mother.
    mutating func rememberWife(_ t: [Token]) {
        guard let n = wed.name, spouse == nil, let k = kidsWord(t), k.at == 0, k.kids.form != .construct else { return }
        if line <= wed.line + 2 { spouse = n; if let x = stack.firstIndex(where: { $0.entry == wed.entry }), stack.count > 1, wed.rank > 1 { stack.removeSubrange((x + 1)...) }; if let e = stack.last?.entry, e >= 0 { wed.entry = e } }; wed.name = nil
    }
    /// «حمد عنده من نورة: سعد وسالم ومن سارة: فهد», «عبدالله تزوج مرتين الاولى امينة وجابت له عيسى والثانية …»: a line for each mother.
    private mutating func byMothers(_ t: [Token]) -> [[Token]]? {
        guard t.contains(where: { $0.isWord && Letters.hasArabic($0.text) }) else { return nil }
        func plainKey(_ i: Int) -> String { let k = key(t, i); return k.first == "و" ? String(k.dropFirst()) : k }
        // her name begins here
        func woman(_ i: Int) -> Int? { var j = i, wife = false; while SpokenWords.wives.contains(plainKey(j)) || SpokenWords.wifeOrdinal.contains(plainKey(j)) { wife = true; j += 1 }; guard isName(t, j) || key(t, j) == "ام" else { return nil }; return wife || KnownNames.isFemale(key(t, j)) || key(t, j) == "ام" ? j : nil }
        func full(_ i: Int) -> Int { var e = unit(t, i); while Words.daughterJoin.contains(key(t, e)), isName(t, e + 1) { e = unit(t, e + 1) }; return min(e, t.count) }
        let marks = t.indices.filter { $0 > 0 && plainKey($0) == "من" && woman($0 + 1) != nil }
        if let f = marks.first {
            // «سعد عنده فهد وناصر من نورة، وبدر من ريم»: the names stand in front of the mothers
            if !t[full(woman(marks.last! + 1)!)...].contains(where: \.isWord), let k = t[..<f].firstIndex(where: { isKin($0.key) && !Words.sonJoin.contains($0.key) }), k > 0 {
                var from = k + 1, o: [[Token]] = []
                for a in marks { var r = Array(t[from..<a]); while let x = r.first, x.isColon || x.isSeparator || x.key == "و" { r.removeFirst() }; let w = woman(a + 1)!, e = full(w); if r.contains(where: \.isWord) { if let x = r.first, x.isWord, conjunction(x) { r[0].text.removeFirst(); r[0].key.removeFirst() }; o.append(Array(t[...k]) + [TextReader.word("من"), TextReader.word("زوجته")] + Array(t[w..<e]) + [Token(kind: .colon)] + r) }; from = e }
                if !o.isEmpty { return o }
            }
            guard marks.count > 1 else { return nil }
            var head = Array(t[..<f]); while let l = head.last, l.isSeparator || l.isColon { head.removeLast() }
            guard head.contains(where: \.isWord), !head.contains(where: { $0.isSeparator || $0.isColon }) else { return nil }
            return marks.enumerated().map { n, a in
                let w = woman(a + 1)!, e = full(w); var r = Array(t[e..<(n + 1 < marks.count ? marks[n + 1] : t.count)]); while let x = r.first, x.isColon || x.isSeparator { r.removeFirst() }; while let x = r.last, x.isSeparator || x.key == "و" { r.removeLast() }
                return head + [TextReader.word("من"), TextReader.word("زوجته")] + t[w..<e] + [Token(kind: .colon)] + r
            }
        }
        guard let v = t.indices.dropFirst().first(where: { ["تزوج", "متزوج"].contains(plainKey($0)) || { if case .remark = t[$0].kind { return Letters.fold(t[$0].text) == "متزوج" }; return false }($0) }), !t[..<v].contains(where: { !$0.isWord || isKin($0.key) }) else { return nil }
        // where each wife begins, and what she has borne
        var parts: [(woman: Range<Int>, kids: Range<Int>?)] = [], i = v + 1
        while i < t.count {
            guard ["تزوج", "من"].contains(plainKey(i)) || SpokenWords.wifeOrdinal.contains(plainKey(i)) || i == v + 1 else { i += 1; continue }
            var j = i; while SpokenWords.times.contains(plainKey(j)) || ["تزوج", "من"].contains(plainKey(j)) || SpokenWords.wifeOrdinal.contains(plainKey(j)) || SpokenWords.wives.contains(plainKey(j)) || j < t.count && (t[j].isSeparator || t[j].isColon) { j += 1 }
            guard isName(t, j) else { i = max(j, i + 1); continue }
            let e = full(j); var b = e; while b < t.count, t[b].isSeparator { b += 1 }
            if SpokenWords.bore.contains(key(t, b)) || isKin(key(t, b)) {
                b += 1; while ["له", "منها", "لها"].contains(key(t, b)) || b < t.count && t[b].isColon { b += 1 }
                let stop = t.indices.first { $0 > b && (SpokenWords.wifeOrdinal.contains(plainKey($0)) || plainKey($0) == "تزوج" || plainKey($0) == "من" && woman($0 + 1) != nil) } ?? t.count
                parts.append((j..<e, b..<max(b, stop))); i = max(b, stop)
            } else { parts.append((j..<e, nil)); i = e }
        }
        guard parts.count > 1, parts.contains(where: { $0.kids != nil }) else { return nil }
        var o: [[Token]] = []
        for p in parts {
            guard let k = p.kids, t[k].contains(where: \.isWord) else { skip(text(t[p.woman]), .wife); continue }
            var r = Array(t[k]); while let x = r.last, x.isSeparator || x.key == "و" { r.removeLast() }
            o.append(Array(t[..<v]) + [TextReader.word("عنده"), TextReader.word("من"), TextReader.word("زوجته")] + Array(t[p.woman]) + [Token(kind: .colon)] + r)
        }
        return o
    }
    /// «سعد بن فهد متزوج نورة بنت خالد», «سعد زوجته نورة»: her father is no forefather of his. With children on the same line `ArabicLine` and `married` know it.
    private mutating func weddings(_ t: [Token], _ s: String) -> [Token] {
        // "Hüseyin hanımı Fatma"
        if let j = t.indices.dropFirst().first(where: { ["esi", "hanimi", "karisi"].contains(key(t, $0)) }), t[..<j].allSatisfy({ $0.isWord && !$0.genitive && !isKin($0.key) && !TurkishWords.opens($0.key) }), t[(j + 1)...].allSatisfy({ $0.isWord && !isKin($0.key) && !TurkishWords.opens($0.key) }), isName(t, j + 1) {
            spouse = text(t[(j + 1)...]); skip(text(t[j...]), .wife); told = line; return Array(t[..<j])
        }
        guard let j = t.indices.dropFirst().first(where: { let x = t[$0]; if case .remark = x.kind { return ["متزوج", "متزوجه", "ومتزوج", "ومتزوجه", "توه متزوج"].contains(Letters.fold(x.text)) }; return ["تزوج", "وتزوج", "تزوجت", "وتزوجت", "زوجها", "وزوجها"].contains(x.key) || SpokenWords.wives.contains(x.key) }),
              t[..<j].contains(where: \.isWord), !t[..<j].contains(where: { $0.isColon || $0.isSeparator || $0.isWord && isKin($0.key) && !Words.sonJoin.contains($0.key) && !Words.daughterJoin.contains($0.key) }) else { return t }
        var a = j + 1; while ["من", "ب"].contains(key(t, a)) || SpokenWords.wifeOrdinal.contains(key(t, a)) { a += 1 }
        var e = a; while e < t.count, t[e].isWord, !isKin(key(t, e)) || Words.daughterJoin.contains(key(t, e)) || Words.sonJoin.contains(key(t, e)) && isName(t, e + 1) { e += 1 }
        let sign = Letters.fold(t[j].text), her = sign.contains("متزوجه") || sign.contains("تزوجت") || sign.hasSuffix("زوجها"), names = t[a..<e]
        // «نورة زوجها ناصر وعيالها: بدر، سعد»
        if her, e > a, e < t.count, isKin(key(t, e)) { return Array(t[..<j]) + [Token(kind: .remark(dead: false), text: text(t[j..<e]))] + Array(t[e...]) }
        guard e > a, !t[e...].contains(where: { $0.isColon || isKin($0.key) }) else { return t }
        let wives = names.dropFirst().contains { $0.key.first == "و" && $0.key.count > 2 && !KnownNames.waw.contains($0.key) }
        if her || !(known(names.first!.key) || names.contains { Words.daughterJoin.contains($0.key) } || SpokenWords.wives.contains(t[j].key)) || names.first!.key == "بنت" {
            // «نورة متزوجة من سالم بن علي», «سعد متزوج بنت عمه»
            return Array(t[..<j]) + [Token(kind: .remark(dead: false), text: text(t[j..<e]))] + Array(t[e...])
        }
        skip(text(names), .wife); told = line; if !wives { spouse = text(names) }
        return Array(t[..<j] + t[e...])
    }

    // MARK: sons on lines of their own
    /// Lines «الابن محمد», "Oğlu Ali", "Ali (oğlu)", "Can (torunu)" of a text; `lift`: they stand at the margin of their father.
    /// `head`: the entry whose sons they are; -2: nobody has named him; -3: one of several men (`Level.either`). `other`: the last line "Ali'nin oğlu Can".
    struct Sons { var head = -1, lift = false, flat = true, wife = 0, line = 0, other = -1, marked = -1, nested = false }
    static let sonWords = SpokenWords.set("الابن الولد البنت الابنة oğlu kızı çocuğu son daughter child"), sonLabels = SpokenWords.set("ابن ولد بنت çocuk"), grandWords = SpokenWords.set("torunu حفيده حفيدته grandson granddaughter")
    static func isSonLine(_ w: [String], tail: Bool, label: Bool = false) -> Bool {
        if tail { return w.count > 1 && w.last.map { sonWords.contains($0) || grandWords.contains($0) || ["ابنه", "بنته", "ولده", "ابنته"].contains($0) } ?? false }
        let q = w.count > 1 && w[0] == "son" && !sonWords.contains(w[1]) && !TurkishWords.rank.contains(w[1])          // the English word
        let r = q ? w[...] : w.drop { SpokenWords.rank.contains($0) || TurkishWords.rank.contains($0) }; return r.count > 1 && r.first.map { sonWords.contains($0) || grandWords.contains($0) || label && sonLabels.contains($0) } ?? false
    }
    /// Such a line says whose child he is only by its place below the father: he goes one step deeper, a grandson two.
    mutating func sonLine(_ t0: [Token], _ m: inout Mark) -> [Token] {
        var t = t0, grand = false
        for i in t.indices.dropLast().reversed() where i > 1 && t[i - 1].isWord && t[i - 2].isSeparator && TurkishWords.rank.contains(t[i - 1].key) && TextReader.sonWords.contains(key(t, i)) { t.remove(at: i - 1) }
        // "oğlu Rüstem, oğlu Hamza olan Halis"
        if let o = t.firstIndex(where: { $0.key == "olan" }), o > 1, o + 1 < t.count, t[(o + 1)...].allSatisfy(\.isWord), case let b = Array(t[..<o].drop { TurkishWords.rank.contains($0.key) }), let f = b.first, TextReader.sonWords.contains(f.key), Letters.hasArabic(f.text) == false { return Array(t[(o + 1)...]) + [TextReader.word("çocukları"), Token(kind: .colon)] + b }
        func says(_ k: String) -> Bool { TextReader.sonWords.contains(k) || TextReader.grandWords.contains(k) || ["ابنه", "بنته", "ولده", "ابنته"].contains(k) }
        if t.count > 2, let l = t.last, l.isWord, says(l.key), t[t.count - 2].isDash, !t[..<(t.count - 2)].contains(where: { $0.isSeparator || $0.isColon }) { t.replaceSubrange((t.count - 2)..., with: [Token(kind: .group([l]), text: l.text, blank: true)]) }
        if t.count > 1, case .group(let g)? = t.last?.kind, let f = g.only, says(f.key), t.dropLast().allSatisfy({ !$0.isSeparator && !$0.isColon && !isKin($0.key) || Words.sonJoin.contains($0.key) }) {
            grand = TextReader.grandWords.contains(f.key); if stack.isEmpty, !grand { return t }
        } else {
            guard var i = t.firstIndex(where: \.isWord), i == 0 else { return t }
            while SpokenWords.rank.contains(key(t, i)) || TurkishWords.rank.contains(key(t, i)), !(key(t, i) == "son" && !TextReader.sonWords.contains(key(t, i + 1)) && !TurkishWords.rank.contains(key(t, i + 1))) { i += 1 }
            let k = key(t, i); guard TextReader.sonWords.contains(k) || TextReader.sonLabels.contains(k) || TextReader.grandWords.contains(k), !t.contains(where: \.genitive) else { return t }
            var j = i + 1; if j + 1 < t.count, t[j].isNumber, t[j + 1].isColon { j += 1 }          // "Çocuk 1: Emre"
            while SpokenWords.rank.contains(key(t, j)), isName(t, j + 1) || j + 1 < t.count && t[j + 1].isColon { j += 1 }
            let sign = j < t.count && (t[j].isColon || t[j].isDash); if sign { j += 1 } else if TextReader.sonLabels.contains(k) { return t }
            let names = Array(t[min(j, t.count)...]); grand = TextReader.grandWords.contains(k)
            guard let n = names.first, n.isWord, !isKin(n.key), !names.contains(where: \.isColon), Words.fill[n.key] == nil, Letters.hasArabic(n.text) == Letters.hasArabic(t[i].text) else { return t }
            if grand, k.first == "ح" { return t }
            let girl = ["البنت", "الابنه", "بنت", "kizi", "daughter", "granddaughter"].contains(k), word = Letters.hasArabic(n.text) ? girl ? "البنت" : "الابن" : girl ? "kızı" : "oğlu"
            let several = names.contains(where: \.isSeparator) || names.contains(where: { conjunction($0) }), bare = ["cocuk", "cocugu", "child", "torunu", "grandson", "granddaughter"].contains(k)
            t = several && sign ? [TextReader.word(Letters.hasArabic(n.text) ? girl ? "البنات" : "الذكور" : bare ? "çocuklar" : k == "son" ? "sons" : k == "daughter" ? "daughters" : girl ? "kızlar" : "oğullar"), Token(kind: .colon)] + names : (bare ? [] : [TextReader.word(word)]) + names
        }
        // «الابن الأكبر: محمد / الابن الثاني: مفرح / البنت: وضحى»: the second one counts, so the others do as well
        if let f = t0.first, f.isWord, TextReader.sonWords.contains(f.key), Letters.hasArabic(f.text), !grand {
            if m.style == .none, t0.contains(where: \.isColon) {
                if sons.marked > 0, let x = stack.lastIndex(where: { $0.style == .number && $0.entry >= 0 && reading.entries[$0.entry].line == sons.marked }) {
                    // «الابن الثاني: مفرح / عياله: سعد / البنت: وضحى»: his daughter or his sister?
                    if sons.marked < line - 1, !SpokenWords.rank.contains(key(t0, 1)), let f = reading.entries[stack[x].entry].father {
                        reading.either.append(.init(children: [], fathers: [f, stack[x].entry], open: true)); stack.removeSubrange(x...); push(m, -1, open: true); stack[stack.count - 1].either = reading.either.count - 1; sons.head = -3
                    } else { m.style = .number; m.path = [stack[x].last + 1] }
                } else if SpokenWords.rank.contains(key(t0, 1)), below.flatMap({ ListMarks.ordinal(Mark($0).rest) })?.number == 2 { m.style = .number; m.path = [1] }
            }
            if m.style == .number { sons.marked = line }
        }
        guard m.style == .none else { return t }
        if let b = kin[.his], b.sheet, let e = b.at[""]?.only ?? b.at["F"]?.only, !stack.contains(where: { $0.entry == e }) { stack = []; push(Mark(""), e) }
        if !sons.flat { if sons.lift { m.indent += 1 }; return t }
        guard sons.lift else { return t }
        // «1. Hüseyin / 2. Ali / Oğlu: Kemal»: a label below a marked list, see `label`
        if let l = stack.last, l.style != .none, !l.open, !grand, let f = t.first, TextReader.sonWords.contains(f.key) { sons.head = l.entry; return [TextReader.word(Letters.hasArabic(f.text) ? f.key == "البنت" ? "البنات" : "الذكور" : f.key == "kizi" ? "kızlar" : f.key == "daughter" ? "daughters" : f.key == "son" ? "sons" : "oğullar"), Token(kind: .colon)] + t.dropFirst() }
        defer { sons.line = line }
        // sons whose father the text does not name stay at one level
        if stack.isEmpty || sons.head == -2 && stack.last.map({ $0.entry >= 0 && reading.entries[$0.entry].line == sons.line }) ?? false {
            sons.head = -2; if grand, !stack.isEmpty { m.indent += 2 } else { stack = []; m.indent += 1 }
            return t
        }
        // "Ali'nin oğlu Can" and then "oğlu Veli": a son of Can, of Ali or of the man above them
        if sons.other == line - 1, let l = stack.last, l.entry >= 0, !l.open, let f = reading.entries[l.entry].father {
            var old = reading.entries[f].father.map { [$0] } ?? []; if sons.head >= 0, sons.head != f, !old.contains(sons.head) { old.insert(sons.head, at: 0) }; sons.head = -3
            reading.either.append(.init(children: [], fathers: old + [f, l.entry], open: true)); stack = []; push(m, -1, open: true); stack[0].either = reading.either.count - 1
        }
        if let x = stack.firstIndex(where: { sons.head == -3 ? $0.either != nil && $0.open : $0.entry == sons.head }), sons.head >= 0 || sons.head == -3 {
            if stack.count - 1 > x, wed.name != nil, wed.line > sons.wife { stack[x].mother = nil; wed.name = nil }
            // "Hasan / Torunu Ali": no son has been named, or several of them, one after the other
            let brothers = grand && sons.head >= 0 && !sons.nested ? reading.entries.suffix(200).filter { $0.father == sons.head }.count : 1
            if grand, sons.head >= 0, stack.count < x + 2 || brothers > 1 { stack.removeSubrange((x + 1)...); return [TextReader.word("torunları"), Token(kind: .colon)] + t }
            stack.removeSubrange((min(x + (grand ? 2 : 1), stack.count))...); sons.nested = grand || sons.nested
        } else if let l = stack.last, !l.open || l.entry >= 0 { sons.head = l.entry; sons.wife = line; if let n = wed.name, line <= wed.line + 2 { stack[stack.count - 1].mother = n; wed.name = nil } }
        if grand, let l = stack.last, l.entry == sons.head { return [TextReader.word("torunları"), Token(kind: .colon)] + t }
        m.indent = (stack.last?.indent ?? m.indent) + 1
        return t
    }

    // MARK: said later
    /// "Ali 2010 yılında vefat etti", «محمد توفي سنة ١٤٠٠», «سالم زوجته نورة» below the list that names him: about the man who is there, no new one.
    mutating func again(_ t: [Token], _ m: Mark) -> Bool {
        guard m.style == .none, !t.contains(where: { $0.isColon || $0.isArrow || $0.isWord && isKin($0.key) && !Words.sonJoin.contains($0.key) && !Words.daughterJoin.contains($0.key) }), told == line || t.dropFirst().contains(where: { ["ابو", "ام"].contains($0.key) }) || t.contains(where: { switch $0.kind { case .died, .born, .dead, .remark: return true; default: return false } }) else { return false }
        let c = chunks(t)
        // "İdris 1950 doğumlu, Yunus 1955 doğumlu" below "Oğulları İdris ve Yunus"
        if c.count > 1 {
            var l: [(p: Mention, e: Int)] = []
            for x in c {
                guard case .person(let p) = x, p.up.isEmpty, p.birth != nil || p.death != nil || p.dead || !p.note.isEmpty, let e = reading.entries.filter({ !$0.isReference && Letters.key($0.name) == p.key }).only, let f = e.father, e.birth == nil, l.first.map({ reading.entries[$0.e].father == f }) ?? true else { return false }
                l.append((p, e.id))
            }
            for x in l { note(x.p, x.e); if !x.p.note.isEmpty { reading.entries[x.e].note = Letters.noted(reading.entries[x.e].note, x.p.note) } }; return true
        }
        guard case .person(let p)? = c.first else { return false }
        // the man of a heading is not listed himself
        var same = reading.entries.filter { !$0.isReference && Letters.key($0.name) == p.key }, head = false
        if same.isEmpty, p.up.isEmpty { same = reading.entries.filter { Letters.key($0.name) == p.key }; head = same.only.map { reading.headings.contains($0.id) } ?? false; if !head { return false } }
        guard same.count == 1, head || same[0].father.map({ f in p.up.first.map { $0.key == Letters.key(reading.entries[f].name) } ?? true }) ?? false else { return false }
        var look = self; if let g = look.father(look.enter(m)).id, head || g != same[0].id && !(told == line && g == same[0].father) { return false }
        let e = same[0].id; note(p, e)
        if !p.note.isEmpty, !reading.entries[e].note.contains(p.note) { reading.entries[e].note = Letters.noted(reading.entries[e].note, p.note) }
        // «سالم رحمه الله» and below it «عياله: …»
        if wife != nil || below.map({ Letters.words(String(Mark($0).rest.prefix(60))) })?.first.map({ w in Words.kids[w].map { $0.form != .construct } ?? Words.turkishKid.contains(w) }) ?? false { _ = enter(m); push(m, e); stack[stack.count - 1].mother = wife }
        return true
    }
}
