import Foundation

/// Spoken Arabic, brought to the few forms `TextReader` understands: «سالم خلّف بدر وجاسم» → «سالم أنجب بدر وجاسم», «عيال راشد من نورة حسب العمر: …» → «عيال راشد: …» with نورة as the mother.
/// It looks at the words of one line only. Who is meant is found out by the reader.
struct ArabicLine {
    private(set) var t: [Token]
    /// Mother of the children the line speaks of.
    private(set) var mother: String?
    /// «ولدين وبنت محمد وعلي ونورة»: two sons and a daughter, in this order.
    private(set) var order: [Sex] = []
    /// «عيالي»: the children of whoever writes.
    private(set) var mine = false
    /// Is somebody of this name in the text so far or in the tree? Is it a first name at all?
    private let said: (String) -> Bool, known: (String) -> Bool, isSon: (String, String) -> Bool

    /// `first`: nothing stands above this line that it could go on with. `names`: the next line is a name. `isSon`: is this known to be a son of that one?
    init(_ tokens: [Token], first: Bool, names: Bool, said: @escaping (String) -> Bool, known: @escaping (String) -> Bool, isSon: @escaping (String, String) -> Bool) {
        t = tokens; self.said = said; self.known = { said($0) || known($0) }; self.isSon = isSon
        guard t.contains(where: { $0.isWord && Letters.hasArabic($0.text) }) else { return }
        kunyas(); only(); ordinals(); verbs(first); fathers(); writer(); heading(names); mothers(); counts()
    }

    // MARK: words
    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    /// The writer's own children.
    private static let own = set("عيالي أولادي أبنائي ابناءي بناتي يهالي بزراني ورعاني عيالنا أولادنا أبناؤنا أبنائنا بناتنا وعيالي وأولادي وأبنائي وبناتي"), have = set("عندي وعندي لدي ولدي"), me = set("أنا وأنا انا وانا احنا حنا نحن ونحن و")
    /// «سالم جاب بدر وجاسم». خلف and رزق are names of men as well and need more signs.
    static let begot = set("خلّف وخلّف خلفت وخلفت جاب ياب وجاب وياب جابت يابت وجابت ويابت رزق ورزق رزقه ورزقه جاه وجاه ترك وترك والد أنجب وأنجب أعقب وأعقب"), names = set("خلف وخلف رزق ورزق")
    private static let both = set("كلا كل")
    /// Words between «عيال فلان» and his children: they say something about the list, not who he is.
    private static let about = set("حسب بحسب بالترتيب الترتيب ترتيب مرتبين بالعمر العمر الأكبر فالأكبر الكبير للصغير الصغير للكبير الكبار الصغار الأحياء الأموات المتوفين المتوفون الموجودين الحاليين كاملين كلهم جميعهم جميعا جميع فقط بس طبعا يعني الله أطال حفظه حفظهم كما كالتالي كالآتي التالي التالية الآتي مثل بالكامل الاثنين الثلاثة الأربعة الخمسة الستة السبعة الثمانية التسعة العشرة")
    private static let joint = set("هم وهم هما وهما هن وهن هو وهو هي وهي اسمهم أسماؤهم أسمائهم اسماهم واسماهم وأسماؤهم أساميهم اسمائهم وأسمائهم عددهم وعددهم عددهن وعددهن")
    static let wives = set("زوجته زوجة وزوجته مرته ومرته حرمه وحرمه حرمته وحرمته زوجه الزوجة وأرملته")
    private static let ordinal = set("الأولى الأولي الثانية الثالثة الرابعة الأخيرة القديمة الجديدة أيضا ثم")
    /// «عيال ولده علي»
    private static let relative = set("ولده ولدها ابنه ابنها بنته بنتها ابنته ابنتها أخوه أخيه أخته ولدي ابني بنتي ابنتي")
    private static let boys = set("ولد ولدين ولدان ابن ابنين ابنان أبناء أولاد ذكور صبي صبيان"), girls = set("بنت بنتين بنتان بنات ابنتين ابنتان إناث"), children = set("عيال أطفال طفلين يهال بزران ورعان أنفار")
    private static let pair = set("طفلين ولدين ولدان ابنين ابنان بنتين بنتان ابنتين ابنتان"), single = set("ولد ابن بنت"), only = set("واحد واحدة وحدة وحده وحيد وحيدة فقط بس")
    private static let numerals: [String: Int] = { var d: [String: Int] = [:]; for (i, s) in ["واحد واحدة", "اثنين اثنان ثنين اثنتين ثنتين", "ثلاثة ثلاث", "أربعة أربع", "خمسة خمس", "ستة ست", "سبعة سبع", "ثمانية ثمان ثماني", "تسعة تسع", "عشرة عشر"].enumerated() { for w in set(s) { d[w] = i + 1 } }; return d }()
    private static let kunya = set("أبو ابي بو")
    static let numberWords = Set(numerals.keys)
    static func isKidNoun(_ k: String) -> Bool { boys.contains(k) || girls.contains(k) || children.contains(k) }

    private func w(_ i: Int) -> String { t.indices.contains(i) && t[i].isWord ? t[i].key : "" }
    private func kid(_ i: Int) -> Words.Kids? { let k = w(i); return k.isEmpty ? nil : Words.kids[k] ?? (k.first == "و" ? Words.kids[String(k.dropFirst())] : nil) }
    private static func word(_ s: String) -> Token { Token(kind: .word, text: s, key: Letters.fold(s), blank: true) }
    /// A word that can begin a name.
    private func isName(_ i: Int) -> Bool {
        let k = w(i); return !k.isEmpty && Words.fill[k] == nil && kid(i) == nil && !Words.sonJoin.contains(k) && !ArabicLine.about.contains(k) && !ArabicLine.joint.contains(k) && !ArabicLine.both.contains(k) && !Words.conj.contains(k) && !Words.prose.contains(k) && k != "الا"
    }
    /// «و» in front of a name.
    private func isAnd(_ i: Int) -> Bool { let k = w(i); return Words.conj.contains(k) || k.first == "و" && k.count > 2 && !KnownNames.waw.contains(k) && known(String(k.dropFirst())) }
    /// Behind one name: titles, «عبد الله», «سيف الدين».
    private func unit(_ i: Int) -> Int {
        var j = i; while Letters.titles.contains(w(j)), isName(j + 1) { j += 1 }
        while ["عبد", "ابو", "ابي", "ام", "ذو"].contains(w(j)), !w(j + 1).isEmpty { j += 1 }
        return ["الدين", "الله", "الاسلام"].contains(w(j + 1)) ? j + 2 : j + 1
    }
    /// Behind a man with his fathers and what is said about him: «سالم بن راشد رحمه الله».
    private func man(_ i: Int) -> Int {
        var j = i; while j < t.count, !t[j].isWord, !t[j].isSeparator, !t[j].isColon { j += 1 }
        guard isName(j) else { return i }
        j = unit(j)
        func extras() { while j < t.count, !t[j].isWord, !t[j].isSeparator, !t[j].isColon, !t[j].isNumber { j += 1 } }
        extras()
        while Words.sonJoin.contains(w(j)) || Words.daughterJoin.contains(w(j)), isName(j + 1), !(ArabicLine.single.contains(w(j)) && w(j) != "ابن" && isAnd(j + 1)) { j = unit(j + 1); extras() }
        if w(j).hasPrefix("ال"), w(j).count > 4, !known(w(j)), isName(j) { j += 1; extras() }          // his family name
        return j
    }

    /// The name that begins here, as it is compared.
    private func nameKey(_ i: Int) -> String { let e = min(unit(i), t.count); return i < e ? Letters.key(t[i..<e].map(\.text).joined(separator: " ")) : "" }

    // MARK: rules
    /// «ما عنده إلا بنت» → «عنده بنت»
    private mutating func only() {
        guard let i = t.indices.dropFirst().first(where: { w($0) == "الا" }) else { return }
        let has = w(i - 1); guard ["عنده", "عندها", "له", "لها", "ماعنده", "ماعندها", "ماله", "مالها"].contains(has) else { return }
        t.remove(at: i); if has.hasPrefix("ما") { t[i - 1] = ArabicLine.word(String(has.dropFirst(2))) } else if ["ما", "ليس", "مو"].contains(w(i - 2)) { t.remove(at: i - 2) }
    }
    /// «سالم بومحمد» → «سالم بو محمد»
    private mutating func kunyas() {
        for i in t.indices.dropFirst().reversed() where w(i).hasPrefix("بو") && w(i).count > 4 && !known(w(i)) && known(String(w(i).dropFirst(2))) && !w(i - 1).isEmpty && kid(i - 1) == nil {
            t[i].text = String(t[i].text.drop { $0 != "و" }.dropFirst()); t[i].key = String(t[i].key.dropFirst(2)); t.insert(Token(kind: .word, text: "بو", key: "ابو", blank: true), at: i)
        }
    }
    /// «الاول سالم والثاني فهد»: words that count part the names.
    private mutating func ordinals() {
        func isOrdinal(_ k: String) -> Bool { let r = k.first == "و" ? String(k.dropFirst()) : k; return ListMarks.first.contains(r) || ListMarks.nth.contains { $0.contains(r) } }
        let a = t.indices.filter { isOrdinal(w($0)) && isName($0 + 1) }; if a.count > 1 { for i in a { t[i] = Token(kind: .comma) } }
    }
    /// «سالم خلّف بدر وجاسم», «وأنجب سالم محمد وعلي», «راشد رزق بـ سالم وفهد»
    private mutating func verbs(_ first: Bool) {
        // «خلف خلّف سالم وفهد»
        let twice = ArabicLine.names.contains(w(0)) && ArabicLine.begot.contains(w(man(0)))
        guard let v = twice ? man(0) : t.indices.first(where: { ArabicLine.begot.contains(w($0)) || w($0) == "ابو" }), w(v + 1) != "الله" || w(v).contains("رزق"), !t[..<v].contains(where: { $0.isSeparator || $0.isColon }) else { return }
        // «خلف منها: إبراهيم»
        let hers = ["منها", "منهن"].contains(w(v + 1)) && v + 2 < t.count && (t[v + 2].isColon || isName(v + 2)); if hers { t.remove(at: v + 1) }
        let key = w(v), firm = hers || t[v].text.contains("\u{0651}"); var n = v + 1
        // رزق بـ …
        if key.hasSuffix("رزق") || key.hasSuffix("رزقه") {
            var b = v + 1; if w(b) == "الله" { b += 1 }
            let k = w(b), rest = String(k.dropFirst())
            if k == "ب" { t.removeSubrange((v + 1)...b); if v + 1 < t.count, t[v + 1].isDash { t.remove(at: v + 1) } }
            else if k.first == "ب", !known(k), known(rest) || ArabicLine.boys.union(ArabicLine.girls).contains(rest) { t[b].text = String(t[b].text.drop { $0 != "ب" }.dropFirst()); t[b].key = rest; t.removeSubrange((v + 1)..<b) }
            else if b > v + 1 { t.removeSubrange((v + 1)..<b) } else { return }
        }
        let of = ArabicLine.both.contains(w(n)) || w(n) == "من" || kid(n) != nil || ArabicLine.boys.union(ArabicLine.girls).contains(w(n)) || ArabicLine.numerals[w(n)] != nil || n < t.count && t[n].isNumber
        let colon = n < t.count && t[n].isColon, several = t[n...].filter(\.isWord).count > 1 && t[n...].contains { $0.isSeparator } || (n + 1 < t.count && t.indices[(n + 1)...].contains(where: isAnd))
        func put(_ s: String) { t[v] = ArabicLine.word(s); while ArabicLine.both.contains(w(v + 1)) || w(v + 1) == "من" && !w(v + 2).isEmpty && kid(v + 2) == nil && ArabicLine.both.contains(key) { t.remove(at: v + 1) } }
        let left = t[..<v].contains(where: \.isWord)
        if left {
            guard isName(t.firstIndex(where: \.isWord)!), man(0) == v, colon || of || isName(n) && !Words.sonJoin.contains(w(n + 1)) || isName(n) && firm else { return }
            let me = nameKey(t.firstIndex(where: \.isWord)!), him = said(me) || me.first == "و" && said(String(me.dropFirst()))
            switch key {
            case "ابو": guard him, several, !t.contains(where: \.isSeparator), known(w(n)), v == 1, !t.indices[n...].contains(where: { kid($0) != nil }) else { return }          // «سالم ابو بدر» alone is his by-name
            case "خلف" where !twice: guard firm || of || !said("خلف") && (him || several || colon) else { return }
            case "وخلف", "ورزق": return
            default: break
            }
            put("أنجب"); while ArabicLine.both.contains(w(v + 1)) || (w(v + 1) == "من" && isName(v + 2) && w(v) == "انجب" && of) { t.remove(at: v + 1) }
            return
        }
        if key == "ابو" || key == "والد" { return }
        // the verb comes first: «وأنجب سالم محمد وعلي»
        let name = ArabicLine.names.contains(key) && !firm && !key.hasSuffix("رزق")
        if colon { if !name || key.first == "و" && !said("خلف") { put("وأنجب") }; return }
        let e = man(n); n = e
        let plain = e < t.count && t[e].isWord && (ArabicLine.both.contains(w(e)) || w(e) == "من" || kid(e) != nil), him = said(nameKey(v + 1))
        if e > v + 1, plain || e < t.count && t[e].isColon || isName(e) && !isAnd(e) && (him || first && !name) {
            let who = Array(t[(v + 1)..<e]); t.replaceSubrange(v..<e, with: who + [ArabicLine.word("أنجب")]); let a = v + who.count
            while ArabicLine.both.contains(w(a + 1)) || w(a + 1) == "من" && (isName(a + 2) || t.indices.contains(a + 2) && t[a + 2].isColon) { t.remove(at: a + 1) }
        } else if !name { put("وأنجب"); while ArabicLine.both.contains(w(v + 1)) || w(v + 1) == "من" && isName(v + 2) { t.remove(at: v + 1) } }
    }
    /// «ناصر والده راشد»
    private mutating func fathers() {
        guard let i = t.indices.dropFirst().dropLast().first(where: { ["والده", "ابوه", "والدها", "ابوها"].contains(w($0)) }), isName(0), man(0) == i, isName(i + 1), !t.contains(where: \.isColon) else { return }
        t[i] = ArabicLine.word(w(i).hasSuffix("ها") ? "بنت" : "بن")
    }
    /// «عيالي محمد وعلي», «وأنا عندي ولدين …»
    private mutating func writer() {
        guard let k = t.indices.first(where: { ArabicLine.own.contains(w($0)) || ArabicLine.have.contains(w($0)) }) else { return }
        let has = ArabicLine.have.contains(w(k)), girls = w(k).contains("بنات")
        if has, !(known(w(k + 1)) || k + 1 < t.count && t[k + 1].isNumber || ArabicLine.boys.union(ArabicLine.girls).contains(w(k + 1)) || ArabicLine.children.contains(w(k + 1))) || w(k) == "ولدي" { return }          // «ولدي سعد» is a son
        let rest = t[..<k].filter { $0.isWord && !ArabicLine.me.contains($0.key) && !Words.prose.contains($0.key) && !Words.lead.contains($0.key) }
        if has, let f = rest.first, !known(f.key) { return }
        // «وأنا سالم عيالي محمد وعلي» names him, «عمي سالم هذي عيالي» does not
        if let l = rest.last, known(l.key), t[k - 1].key == l.key { t[k] = ArabicLine.word(girls ? "بناته" : "عياله"); t.removeAll { ArabicLine.me.contains($0.key) && $0.isWord }; return }
        t[k] = ArabicLine.word(girls ? "البنات" : "الأبناء"); mine = true; t.removeSubrange(..<k)
    }
    /// «عيال راشد من نورة: …», «عيال راشد حسب العمر: …», «عيال راشد هم سالم وفهد»
    private mutating func heading(_ names: Bool) {
        // «الأحفاد من سالم: …»
        if let k = kid(0), k.form != .possessive, w(1) == "من", isName(2), known(w(2)), !KnownNames.isFemale(w(2)) { t.replaceSubrange(0...1, with: [ArabicLine.word(k.sex == .female ? "بنات" : "عيال")]) }
        guard let k = kid(0), k.form == .construct else { return }
        var i = 1; while kid(i)?.form == .construct { i += 1 }
        if ArabicLine.relative.contains(w(i)), isName(i + 1) { t.remove(at: i) }
        let colon = t.firstIndex(where: \.isColon)
        // «عيال بوسالم راشد: …»: his by-name and his name
        if ArabicLine.kunya.contains(w(i)), !w(i + 1).isEmpty, !["بكر", "طالب"].contains(w(i + 1)), known(w(i + 2)), colon.map({ man(i + 2) == $0 }) ?? false { t.removeSubrange(i...(i + 1)) }
        else if w(i).hasPrefix("بو"), !known(w(i)), known(String(w(i).dropFirst(2))), known(w(i + 1)), colon.map({ man(i + 1) == $0 }) ?? false { t.remove(at: i) }
        let e = man(i), end = t.firstIndex(where: \.isColon); guard e > i, e < t.count, e != end else { return }
        var a = e, sex = k.sex
        // the mother: «من نورة», «من زوجته الثانية سارة», «ونورة», «والمرحومة نورة»
        var m = a; let from = w(m) == "من"; if from { m += 1 }
        if case .comma = t[m < t.count ? m : a].kind, m + 1 < t.count, case .dead(_, before: true) = t[m + 1].kind { m += 1 }
        var wife = false
        while m < t.count, ArabicLine.wives.contains(w(m)) || (from || wife) && ArabicLine.ordinal.contains(w(m)) || { if case .dead(_, before: true) = t[m].kind { return true }; return false }() { wife = wife || ArabicLine.wives.contains(w(m)); m += 1 }
        let and = !from && !wife && m == a && w(a).first == "و" && KnownNames.isFemale(String(w(a).dropFirst()))
        if m < t.count, m > a || and {
            let stop = end ?? t.count, until = wife || from && w(m) == "ام" || end != nil ? unit(m) : m + 1
            if and { mother = String(t[a].text.drop { $0 != "و" }.dropFirst()); a += 1 }
            else if wife || KnownNames.isFemale(w(m)) || w(m) == "ام" || from && end != nil && isName(m) && !w(m).hasPrefix("ال") {
                if isName(m) || w(m) == "ام" { var u = min(until, stop); while Words.daughterJoin.contains(w(u)), isName(u + 1), u + 1 < stop { u = unit(u + 1) }; mother = Letters.clean(t[m..<u].map(\.text).joined(separator: " ")); a = u } else { a = m }
            } else if from { a = m }
        }
        // «عيال راشد الذكور»
        while let l = Words.kids[w(a)], l.form == .label { sex = l.sex ?? sex; a += 1 }
        // «عيال راشد ٣ أولاد وبنتين», «عيال سالم وعددهم ٢ محمد وعلي»
        if ArabicLine.joint.contains(w(a)) { a += 1 }
        if let c = count(a, heading: true) { a = c; if ArabicLine.joint.contains(w(a)) { a += 1 } }
        while ArabicLine.about.contains(w(a)) || a > e && w(a) == "من" { a += 1; while let x = end, a < x { a += 1 } }
        if let x = end, a < x, a > e || !(t[a].isWord && isName(a)), !t[a..<x].contains(where: { $0.isWord && known($0.key) }) { a = x }
        // «عيال محمد سالم راشد» above a list of names: his father and grandfather, or his sons?
        if end == nil, a == e, !t[e...].contains(where: { !$0.isWord }), !t.indices[e...].contains(where: isAnd) {
            // «عيال ماجد ناصر» and no names below: ناصر is the son who was named after his grandfather
            if names, isSon(nameKey(i), nameKey(e)) { var x = e; while x < t.count { t.insert(ArabicLine.word("بن"), at: x); x = unit(x + 1) }; return }
            if names { return }
        }
        guard a > e || end == nil else { return }
        defer { if end == nil { commas(e) } }
        if sex == .male, k.sex == nil { t[0] = ArabicLine.word("بنون") } else if sex == .female { t[0] = ArabicLine.word("بنات") }
        // without a colon the names begin here
        t.replaceSubrange(e..<a, with: end == nil && t[a...].contains(where: \.isWord) ? [Token(kind: .colon, blank: true)] : [])
    }
    /// «عيال راشد سالم فهد ناصر»: every known name is one child. «محمد علي» is two of them if nothing else is written.
    private mutating func commas(_ from: Int) {
        let a = t[from...].firstIndex(where: \.isWord) ?? t.count; guard a < t.count, t[a...].allSatisfy(\.isWord) else { return }
        var ends: [Int] = [], i = a; let and = t.indices[a...].contains(where: isAnd)
        while i < t.count { if !known(nameKey(i)), !isAnd(i) { return }; let e = unit(i); if e < t.count, !isAnd(e), !(and && KnownNames.isDouble(nameKey(i), nameKey(e))) { ends.append(e) }; i = e }
        for e in ends.reversed() where e < t.count { t.insert(Token(kind: .comma), at: e) }
    }
    /// «راشد متزوج نورة وعياله …», «راشد وزوجته نورة عيالهم: …», «وله من نورة: …»
    private mutating func mothers() {
        let c = t.firstIndex(where: \.isColon), kids = t.indices.first { $0 > 0 && kid($0).map { $0.form != .construct } ?? false }
        if let i = t.indices.first(where: { if case .remark = t[$0].kind { return ["متزوج", "ومتزوج"].contains(Letters.fold(t[$0].text)) }; return false }), let k = kids, k > i { t[i] = ArabicLine.word("متزوج"); return }
        if mother == nil, let i = t.indices.dropFirst().first(where: { ArabicLine.wives.contains(w($0)) }), let e = [kids, c].compactMap({ $0 }).filter({ $0 > i }).min(), man(0) == i, !t[..<e].contains(where: \.isSeparator) {
            var a = i + 1; while ArabicLine.ordinal.contains(w(a)) || ArabicLine.wives.contains(w(a)) { a += 1 }
            if a < e { mother = Letters.clean(t[a..<e].map(\.text).joined(separator: " ")) }; t.removeSubrange(i..<e); return
        }
        guard mother == nil, let k = t.indices.first(where: { kid($0).map { $0.form != .construct } ?? false }) ?? t.firstIndex(where: { $0.isWord && $0.key == "من" }), !t[..<k].contains(where: { $0.isSeparator || $0.isColon }) else { return }
        let none = kid(k) == nil; if none, k == 0 || !t.contains(where: \.isColon) || man(0) != k { return }          // «سالم من نورة: محمد وعلي»
        var i = none ? k : k + 1; guard w(i) == "من" else { return }
        i += 1; var wife = false; while ArabicLine.wives.contains(w(i)) || ArabicLine.ordinal.contains(w(i)) { wife = true; i += 1 }
        guard wife || KnownNames.isFemale(w(i)) || w(i) == "ام" else { return }
        var e = i; if isName(i) || w(i) == "ام" { e = unit(i); while Words.daughterJoin.contains(w(e)), isName(e + 1) { e = unit(e + 1) } }
        if e > i { mother = Letters.clean(t[i..<e].map(\.text).joined(separator: " ")) }
        t.removeSubrange((none ? k : k + 1)..<e)
    }
    /// «سالم عنده ولدين وبنت محمد وعلي ونورة», «ناصر له بنت وحدة هيا»
    private mutating func counts() {
        guard let k = t.indices.first(where: { kid($0)?.form == .possessive }) else { return }
        var n = self; guard var e = n.count(k + 1, heading: false) else { return }
        if ArabicLine.joint.contains(w(e)) || Words.isNamed.contains(w(e)) { e += 1 }
        if e + 1 < t.count, case .comma = t[e].kind { e += 1 }          // «عنده ثلاث عيال، فهد ووليد»
        guard e == t.count || t[e].isColon || t[e].isDash || isName(e) || known(w(e)) else { return }          // «ولد اسمه زايد وبنت اسمها ميرة» is read as a list with labels
        order = n.order; let girls = t[(k + 1)..<e].contains { ArabicLine.girls.contains($0.key) || ArabicLine.girls.contains(String($0.key.dropFirst())) }, mixed = t[(k + 1)..<e].contains { x in [ArabicLine.boys, ArabicLine.children].contains { $0.contains(x.key) || $0.contains(String(x.key.dropFirst())) } }
        t.removeSubrange((k + 1)..<e)
        if girls, !mixed { t[k] = ArabicLine.word("بناته") }
        // «… ولدين محمد وعلي وثلاث بنات نورة وحصة ومها»
        var i = k + 2
        while i < t.count {
            if w(i).first == "و", !t[i - 1].isColon, !Words.isNamed.contains(w(i + 1)), !isAnd(i) {
                var one = self; one.t[i].key.removeFirst()
                if var x = one.count(i, heading: false), !one.order.isEmpty || ArabicLine.numerals[one.w(i)] != nil {
                    if Words.isNamed.contains(w(x)) { x += 1 }
                    if isName(x) || x < t.count && t[x].isColon { let s = Set(one.order); t.replaceSubrange(i..<x, with: [ArabicLine.word(s == [.female] ? "البنات" : s == [.male] ? "الذكور" : "الأبناء")]); order = [] }
                }
            }
            i += 1
        }
    }
    /// The end of «٣ أولاد وبنتين», «بنت وحدة», «اثنين». `heading`: «عيال راشد ولد ناصر» is no number, so a single word is none there.
    private mutating func count(_ s: Int, heading: Bool) -> Int? {
        var i = s, sexes: [Sex]? = []
        while i < t.count {
            var j = i, n: Int?, and = false
            func at(_ j: Int) -> String { let k = w(j); return and && j == i && k.first == "و" ? String(k.dropFirst()) : k }
            if i > s { if w(i) == "و" { j += 1; i += 1 } else if w(i).first == "و" { and = true } else { break } }
            if t.indices.contains(j), t[j].isNumber { n = Int(t[j].text); j += 1 } else if let v = ArabicLine.numerals[at(j)] { n = v; j += 1 }
            let k = at(j), boys = ArabicLine.boys.contains(k), girls = ArabicLine.girls.contains(k)
            if boys || girls || ArabicLine.children.contains(k) {
                if ArabicLine.single.contains(k), n == nil, heading || Words.isNamed.contains(w(j + 1)) && i == s { return i > s ? i : nil }
                n = n ?? (ArabicLine.pair.contains(k) ? 2 : ArabicLine.single.contains(k) ? 1 : nil); j += 1
                if ArabicLine.single.contains(k) || girls, ArabicLine.only.contains(w(j)), !(w(j) == "وحيد" && !isName(j + 1)) { j += 1; while ArabicLine.only.contains(w(j)) { j += 1 } } else if n == nil, let v = ArabicLine.numerals[w(j)] { n = v; j += 1 } else if n == nil, j < t.count, t[j].isNumber { n = Int(t[j].text); j += 1 }
                if let c = n, c < 40, boys || girls { sexes?.append(contentsOf: Array(repeating: girls ? .female : .male, count: c)) } else { sexes = nil }
            } else if n != nil, i == s { sexes = nil } else { break }
            if j == i { break }
            i = j
        }
        guard i > s else { return nil }
        order = sexes ?? []; return i
    }
}
