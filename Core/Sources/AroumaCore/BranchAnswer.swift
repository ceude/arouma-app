import Foundation

/// What a relative really sends back: our list with corrections inside, only the missing names, or a few sentences below the list.
/// The numbers are those of the list that was sent, so every numbered line is put below its father before the names are read.
struct BranchAnswer {
    struct Line {
        /// As it was written, and what is left of it without remarks.
        var raw: String, text: String
        var path: [Int] = [], indent = 0
        /// We chose the father, because nothing says who he is.
        var doubtful = false
        /// Not written by him: a father from the list that was sent.
        var ours = false
    }
    /// The list in the order of its numbers, then everything that stood without a number.
    private(set) var lines: [Line] = []
    /// Lines that say something we cannot use.
    private(set) var unread: [String] = []
    /// «ومنيرة توفت الله يرحمها», «الصحيح رياض مو ريان»
    private(set) var dead: Set<Person.ID> = [], renamed: [Person.ID: String] = [:]

    // MARK: words around the names
    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    private static let remark = set("ناقص ناقصة ناقصين ناقصكم وناقص وناقصة وناقصكم جديد جديدة مضاف مضافة إضافة أضف أضيفوا اضيفوا ضيفوا ضيف نسيته نسيناه نسيتوه نسيت ونسيت نسينا ونسينا نسيتوا ونسيتوا نسيتو ونسيتو نسيتم ونسيتم سقط أيضا وأيضا كذلك وكذلك كمان وكمان بعد وبعد برضه برضو هنا eksik yeni unutulmuş unuttum unuttuk unutmuşsunuz eklendi ekleyin ekle ekledim ayrıca burada missing new forgot forgotten added add also here")
    private static let middle = set("أيضا كمان بعد برضه برضو ayrıca also")
    private static let polite = set("شكرا مشكور مشكورين جزاكم جزاك الله خير خيرا السلام عليكم وعليكم ورحمة وبركاته تم تمام ما شاء مبارك هلا مرحبا أهلا وسهلا حياكم بارك فيكم فيك تحياتي يعطيكم يعطيك العافية لكم لك صباح مساء النور الخير أخوكم أختكم عمكم خالكم كل عام وأنتم بخير مع السلامة والسلام سلام التعديل تعديل المراجعة راجعته راجعناه عدلته عدلناه هذا الفرع بعد يا حياك أهلين teşekkür teşekkürler ederim ederiz selam selamlar merhaba tamam tamamdır sağol sağolun aleyküm selamün eline elinize sağlık thanks thank you done ok okay hello hi dear regards")
    /// «السلام عليكم أبو راشد», «أخوكم فيصل»: who is greeted or signs is no new name.
    private static let greeting = set("السلام سلام وعليكم هلا مرحبا أهلا أهلين حياكم حياك شكرا مشكور مشكورين صباح مساء أخوكم أختكم عمكم خالكم selam selamlar merhaba teşekkürler teşekkür sağol sağolun hello hi thanks dear regards")
    /// Words of a sentence; no name goes on behind them.
    private static let talk = set("مو مش موب ليس وليس هذا هذه هذي اللي الذي التي لكن بس لأن عشان كان كانت سكن يسكن ساكن سافر راح جاء عند في إلى عن حسب أظن يمكن ربما لازم أرجو الرجاء ممكن تأكد تأكدوا صحيح خطأ غلط أنا إحنا نحن أنتم تزوج متزوج متزوجة مع قبل أن إذا كله كلها bu şu ama değil için gibi bence lütfen yanlış doğru hatalı yok evli this that but wrong please is was are with married lives")
    private static let right = set("الصحيح الصح الأصح صحيحه صحيحها تصحيح doğrusu düzeltme correct correction"), not = set("مو مش موب ليس وليس مب not"), filler = set("هو هي اسمه اسمها واسمه واسمها كان انه adı ismi name his her should be")
    private static func words(_ s: String) -> [String] { Letters.words(Letters.plain(s)) }
    /// Our own words around the list, and the example, are not names.
    private static func isOurs(_ l: String) -> Bool {
        let j = words(l).joined(separator: " ")
        return j.contains("رمز الفرع") || j.contains("dal kodu") || j.contains("branch code") || j.contains("صحح ما تراه") || j.contains("yanlis olani") || j.contains("correct what is wrong") || (j.contains("من شجره") && j.contains("فرع")) || j.contains("agacindan") || (j.contains("branch of") && j.contains("tree"))
    }

    private let sent: [Person], reader: TextReader, code: String
    private let place: [String: Person], number: [Person.ID: [Int]]

    init(_ text: String, sent: [Person], family: Family, code: String) {
        self.sent = sent; self.code = code; reader = TextReader(family: family, spaced: .oneName)
        let n = BranchText.numbered(sent); place = Dictionary(n.map { ($0.number, $0.person) }, uniquingKeysWith: { a, _ in a })
        number = Dictionary(n.map { ($0.person.id, $0.number.split(separator: ".").map { Int($0)! }) }, uniquingKeysWith: { a, _ in a })
        var all: [Line] = []
        for l in text.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isNewline).prefix(TextReader.maxLines) where !BranchAnswer.isOurs(String(l)) {
            var s = Letters.plain(String(l))
            switch WhatsApp.strip(s) { case .none: break; case .system: continue; case .message(_, let r): s = r }
            if !code.isEmpty { s = s.replacingOccurrences(of: code, with: "", options: .caseInsensitive) }
            if WhatsApp.isPlaceholder(s) || s.count > TextReader.maxLength || !Letters.hasLetter(s) { continue }
            var m = TextReader.Mark(s), t = tidy(m.rest); let n = TextReader.Mark(t); if m.path.isEmpty, n.path.count > 1 { m = n; t = n.rest }          // «نسيت: 1.2.3 وليد»
            all.append(Line(raw: Letters.clean(s), text: t, path: m.style == .number && !m.path.contains(0) ? m.path : [], indent: s.prefix { $0.isWhitespace }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }))
        }
        // without our numbers it is a text like any other
        let list = all.contains { $0.path.count > 1 || $0.path == [1] && Letters.key($0.text).hasPrefix(Letters.key(sent[0].name)) }
        for i in all.indices { if all[i].path.isEmpty || !list { if sentence(all[i]) { all[i].text = "" } else { all[i].text = heading(all[i].text) } } else { all[i].text = numbered(all[i]) } }
        all.removeAll { $0.text.isEmpty }
        if list { sort(all) } else { lines = all }
    }

    // MARK: one line
    private func isRemark(_ s: String) -> Bool { BranchAnswer.words(s).allSatisfy(BranchAnswer.remark.contains) }
    /// The line without «← ناقص», «(جديد)», «عنده بعد …»; «(الصحيح رياض)» replaces the name, «(عياله خالد وماجد)» is read.
    private func tidy(_ s: String) -> String {
        var t = s
        for a in ["<--", "<-", "-->", "->", "<=", "=>", "<<", ">>", "←", "→", "⬅", "➡", "👈", "👉"] where t.contains(a) { let p = t.components(separatedBy: a), q = p.filter { !isRemark($0) }; if q.count < p.count { t = q.joined(separator: a) } }
        var o = "", rest = t[...]
        while let a = rest.firstIndex(where: { "([{".contains($0) }) {
            let b = rest[a...].firstIndex { ")]}".contains($0) } ?? rest.endIndex, inside = String(rest[rest.index(after: a)..<b]), w = BranchAnswer.words(inside)
            o += rest[..<a]
            if isRemark(inside) { o += " " } else if let k = Words.kids[w[0]], k.form != .construct { o += " " + inside + " " }
            else if BranchAnswer.right.contains(w[0]), let n = name(inside, after: BranchAnswer.right.union(BranchAnswer.filler)) { o = n }
            else if !w.contains(where: BranchAnswer.talk.contains) { o += rest[a..<b] + (b < rest.endIndex ? ")" : "") }
            rest = b < rest.endIndex ? rest[rest.index(after: b)...] : ""
        }
        var w = (o + rest).split(separator: " ").map(String.init)
        func key(_ i: Int) -> String { BranchAnswer.words(w[i]).joined(separator: " ") }
        while w.count > 1, BranchAnswer.remark.contains(key(0)) || key(0).isEmpty && w[0].count < 3 { w.removeFirst() }
        while w.count > 1, BranchAnswer.remark.contains(key(w.count - 1)) || !w.last!.contains(where: { $0.isLetter || $0.isNumber || ":،,)؟".contains($0) }) { w.removeLast() }
        if w.count > 2 { w = w.indices.filter { $0 == 0 || !BranchAnswer.middle.contains(key($0)) }.map { w[$0] } }
        // «توفت الله يرحمها», «توفى»: spellings the reader of names does not know
        let blessed = w.indices.contains { key($0).hasPrefix("يرحم") || key($0).hasPrefix("رحم") }
        for i in w.indices.dropFirst() where ["توفي", "توفت", "توفيت", "توفا", "توفه", "مات", "ماتت", "توفيا"].contains(key(i)) {
            let date = i + 1 < w.count && (w[i + 1].contains(where: \.isNumber) || Words.dateFill.contains(key(i + 1)))
            w[i] = date ? "توفي" : blessed ? "" : key(i).hasSuffix("ت") && key(i) != "مات" ? "رحمها الله" : "رحمه الله"
        }
        return w.filter { !$0.isEmpty }.joined(separator: " ")
    }
    /// The words of a short name without the given ones around it.
    private func name(_ s: String, after: Set<String>) -> String? {
        let w = s.split(whereSeparator: { " ,،.:؛!".contains($0) }).map(String.init).filter { !after.contains(Letters.fold($0)) }
        return (1...3).contains(w.count) && w.allSatisfy { Letters.hasLetter($0) && !BranchAnswer.talk.contains(Letters.fold($0)) } ? w.joined(separator: " ") : nil
    }
    private func only(_ s: String) -> Person.ID? { let k = Letters.key(s), m = sent.filter { Letters.key($0.name) == k }; return m.count == 1 ? m[0].id : nil }

    /// «فيصل سافر إلى جدة»: the name, without the story.
    private func numbered(_ l: Line) -> String {
        if let c = correction(l.text), let q = place[l.path.map(String.init).joined(separator: ".")], c.old == nil || Letters.key(c.old!) == Letters.key(q.name) { return c.new }
        let w = l.text.split(separator: " ").map(String.init), k = w.map { BranchAnswer.words($0).joined(separator: " ") }
        guard !k.contains(where: { Words.kids[$0] != nil || Words.sonJoin.contains($0) }) else { return l.text }
        if let i = k.indices.dropFirst().first(where: { BranchAnswer.talk.contains(k[$0]) }) { return w[..<i].joined(separator: " ") }
        if let q = place[l.path.map(String.init).joined(separator: ".")] {
            let n = BranchAnswer.words(q.name).count, more = k.dropFirst(n)
            if Array(k.prefix(n)) == BranchAnswer.words(q.name), more.count > 1, reader.tokenizer.tokens(w.dropFirst(n).joined(separator: " ")).allSatisfy({ $0.isWord && !reader.known($0.key) }) { return q.name }
        }
        return l.text
    }
    /// «الصحيح رياض مو ريان», «ريان الصحيح رياض», "Riyad değil Rıza", "Rıza, Riyad değil". `old` nil: only the new name is said.
    private func correction(_ s: String) -> (old: String?, new: String)? {
        let w = s.split(separator: " ").map(String.init), k = w.map { BranchAnswer.words($0).joined(separator: " ") }, skip = BranchAnswer.right.union(BranchAnswer.filler)
        func part(_ r: Range<Int>) -> String? { name(w[r].joined(separator: " "), after: skip) }
        if let i = k.firstIndex(where: BranchAnswer.not.contains), i > 0, i + 1 < w.count, let a = part(0..<i), let b = part(i + 1..<w.count) { return (b, a) }
        if let i = k.firstIndex(of: "degil") {
            if i + 1 < w.count { if let a = part(0..<i), let b = part(i + 1..<w.count) { return (a, b) } } else if let c = w.firstIndex(where: { $0.hasSuffix(",") || $0.hasSuffix("،") }), c + 1 < i, let a = part(0..<c + 1), let b = part(c + 1..<i) { return (b, a) }
        }
        if let i = k.firstIndex(of: "yerine"), i > 0, i + 1 < w.count, let a = part(0..<i), let b = part(i + 1..<w.count) { return (a, b) }
        if let i = k.firstIndex(of: "بدل"), i > 0, i + 1 < w.count, let a = part(0..<i), let b = part(i + 1..<w.count) { return (b, a) }
        if let i = k.firstIndex(where: BranchAnswer.right.contains), i + 1 < w.count, let b = part(i + 1..<w.count) { return (i > 0 ? part(0..<i) : nil, b) }
        return nil
    }
    /// A line without a number that is no name: greetings, a correction, a death. True: it is dealt with.
    private mutating func sentence(_ l: Line) -> Bool {
        let w = BranchAnswer.words(l.raw)
        if w.allSatisfy({ BranchAnswer.polite.contains($0) || BranchAnswer.remark.contains($0) || Int($0) != nil }) { return true }
        let left = w.filter { !BranchAnswer.polite.contains($0) }
        if BranchAnswer.greeting.contains(w[0]), left.count < 4, !left.contains(where: { BranchAnswer.talk.contains($0) || BranchAnswer.remark.contains($0) || Words.kids[$0] != nil || Words.sonJoin.contains($0) || Words.daughterJoin.contains($0) }), !l.text.contains(where: { ":،,-".contains($0) }) { return true }
        if let c = correction(l.text) { if let o = c.old, let id = only(o) { renamed[id] = c.new } else { unread.append(l.raw) }; return true }
        let t = reader.tokenizer.tokens(l.text), names = t.filter(\.isWord)
        if t.contains(where: { if case .dead = $0.kind { return true }; if case .died = $0.kind { return true }; return false }), !names.isEmpty, !names.contains(where: { Words.kids[$0.key] != nil }), !t.contains(where: { if case .comma = $0.kind { return true }; return $0.isColon }) {
            for n in [names.map(\.text).joined(separator: " "), String(names.map(\.text).joined(separator: " ").dropFirst(names[0].key.first == "و" ? 1 : 0))] { if let id = person(n) { dead.insert(id); return true } }
        }
        let kids = names.contains { Words.kids[$0.key] != nil }
        if names.contains(where: { BranchAnswer.talk.contains($0.key) || BranchAnswer.polite.contains($0.key) && !kids && !reader.known($0.key) }) { unread.append(l.raw); return true }
        return false
    }
    /// «عبدالله عنده خالد» → «أبناء عبدالله: خالد», «وبنت فيصل اسمها دانة» → «بنت فيصل: دانة»
    private func heading(_ s: String) -> String {
        var w = s.split(separator: " ").map(String.init), k = w.map { BranchAnswer.words($0).joined(separator: " ") }
        func child(_ x: String) -> Bool { Words.kids[x]?.form == .construct || Words.sonJoin.contains(x) || Words.daughterJoin.contains(x) }
        if s.contains(":") || w.count < 3 { return s }
        if k[0].first == "و", child(String(k[0].dropFirst())) { w[0].removeFirst(); k[0].removeFirst() }
        if child(k[0]) { if let i = k.firstIndex(where: { ["اسمه", "اسمها", "واسمه", "واسمها", "اسمهم", "اسماوهم"].contains($0) }), i > 1, i + 1 < w.count { return w[..<i].joined(separator: " ") + ": " + w[(i + 1)...].joined(separator: " ") }; return w.joined(separator: " ") }
        if let i = k.indices.dropFirst().first(where: { Words.kids[k[$0]]?.form == .possessive && Letters.hasArabic(w[$0]) }), i < 4, i + 1 < w.count, person(w[..<i].joined(separator: " ")) != nil { return (Words.kids[k[i]]!.sex == .female ? "بنات " : "أبناء ") + w[..<i].joined(separator: " ") + ": " + w[(i + 1)...].joined(separator: " ") }
        return s
    }
    /// Somebody of the branch, named with or without his father.
    private func person(_ s: String) -> Person.ID? {
        let u = BranchAnswer.lineage(s); guard let f = u.first else { return nil }
        let at = Dictionary(sent.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), m = sent.filter { p in Letters.key(p.name) == Letters.key(f) && (u.count < 2 || p.father.flatMap { at[$0] }.map { Letters.key($0.name) == Letters.key(u[1]) } ?? true) }
        return m.count == 1 ? m[0].id : nil
    }
    /// «وليد بن فيصل بن سعد» → وليد, فيصل, سعد
    private static func lineage(_ s: String) -> [String] {
        s.split(separator: " ").reduce(into: [[String]]()) { o, x in let k = Letters.fold(String(x)); if Words.sonJoin.contains(k) || Words.daughterJoin.contains(k) { if !o.isEmpty { o.append([]) } } else if o.isEmpty { o.append([String(x)]) } else { o[o.count - 1].append(String(x)) } }.filter { !$0.isEmpty }.map { $0.joined(separator: " ") }
    }

    // MARK: the numbers
    private mutating func sort(_ all: [Line]) {
        var list = all.filter { !$0.path.isEmpty }, free: [Line] = [], last: (path: [Int], indent: Int, daughter: Bool, son: Bool)?, open = false
        let wrote = Dictionary(list.map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a })
        func text(_ p: [Int]) -> String? { wrote[p]?.text ?? place[p.map(String.init).joined(separator: ".")]?.name }
        /// The next free number below a father.
        func new(below f: [Int]) -> [Int] { f + [max(list.filter { $0.path.count == f.count + 1 && $0.path.starts(with: f) }.map { $0.path.last! }.max() ?? 0, number.values.filter { $0.count == f.count + 1 && $0.starts(with: f) }.map { $0.last! }.max() ?? 0) + 1] }
        for (i, l) in all.enumerated() {
            if !l.path.isEmpty, !(open && l.path.count == 1) {
                let k = Letters.key(reader.tokenizer.tokens(l.text).filter(\.isWord).first?.text ?? ""), old = place[l.path.map(String.init).joined(separator: ".")]
                last = (l.path, l.indent, BranchAnswer.words(l.raw).contains(where: Words.girlMark.contains) || old.map { $0.sex == .female && Letters.key(l.text).hasPrefix(Letters.key($0.name)) } ?? false || KnownNames.isFemale(k), true); open = false; continue
            }
            if open, !l.path.isEmpty { list.removeAll { $0.path == l.path && $0.raw == l.raw } }
            let t = reader.tokenizer.tokens(l.text), w = t.filter(\.isWord), kids = w.contains { Words.kids[$0.key] != nil || Words.turkishKid.contains($0.key) }, colon = t.contains { $0.isColon }
            if open || kids || colon || w.isEmpty { if kids || colon { open = t.last?.isColon ?? false || kids && !colon && w.count < 4 && Words.kids[w[0].key]?.form == .construct }; free.append(l); continue }
            // «وليد بن فيصل»
            let u = BranchAnswer.lineage(w.map(\.text).joined(separator: " "))
            if u.count > 1, !t.contains(where: { if case .comma = $0.kind { return true }; return false }) {
                let fathers = Set(list.map(\.path)).union(number.values.filter { wrote[$0] == nil }).filter { p in text(p).map { x in Letters.key(BranchAnswer.lineage(x)[0]) == Letters.key(u[1]) } ?? false && (u.count < 3 || p.count < 2 || text(Array(p.dropLast())).map { Letters.key($0) == Letters.key(u[2]) } ?? true) }
                guard fathers.count == 1, let f = fathers.first else { if person(u[0]) == nil || !fathers.isEmpty { unread.append(l.raw) }; last = nil; continue }
                last = (f + [0], 0, false, false)
                if list.contains(where: { $0.path.count == f.count + 1 && $0.path.starts(with: f) && Letters.key($0.text).hasPrefix(Letters.key(u[0])) }) { continue }
                var x = l; x.path = new(below: f); x.text = u[0] + (w.contains { Words.daughterJoin.contains($0.key) } ? " (بنت)" : "") + (t.contains { if case .dead = $0.kind { return true }; return false } ? "، رحمه الله" : ""); list.append(x); continue
            }
            // bare names: below their father, as our message asks for, or simply at the end
            let names = t.split { x in if case .comma = x.kind { return true }; return x.isDash || x.isWord && Words.conj.contains(x.key) }.map { $0.filter(\.isWord) }.filter { !$0.isEmpty }
            guard let a = last, names.allSatisfy({ n in n.count < 4 && (n.count == 1 || n.contains { reader.known($0.key) }) }) else { unread.append(l.raw); continue }
            let next = all[(i + 1)...].first { !$0.path.isEmpty }?.path
            let below = !a.daughter && a.son && (l.indent > a.indent + 1 || next.map { $0 == a.path.dropLast() + [a.path.last! + 1] || Array($0.dropLast()) == a.path } ?? (a.path == [1])), f = below || a.path.count == 1 ? a.path : Array(a.path.dropLast())
            for n in names {
                let s = n.map(\.text).joined(separator: " ")
                if !below, sent.contains(where: { Letters.key($0.name) == Letters.key(s) }) { unread.append(l.raw); continue }          // the name of somebody who is there: a signature, a remark
                var x = l; x.path = new(below: f); x.text = names.count == 1 ? l.text : s; x.doubtful = !below; list.append(x)
            }
        }
        // the fathers he did not repeat stand in the list he got
        var have = Set(list.map(\.path)), i = 0
        if !have.contains([1]) { list.insert(ours([1])!, at: 0); have.insert([1]) }
        while i < list.count { let p = Array(list[i].path.dropLast()); if !p.isEmpty, !have.contains(p), let o = ours(p) { list.append(o); have.insert(p) }; i += 1 }
        let kids = Dictionary(grouping: list.indices.filter { list[$0].path.count > 1 }) { Array(list[$0].path.dropLast()) }
        var stack = [list.firstIndex { $0.path == [1] }!], done = Set<Int>(), opened = Set<[Int]>()
        while let x = stack.popLast() { done.insert(x); var l = list[x]; l.text = l.path.map(String.init).joined(separator: ".") + " " + l.text; lines.append(l); if opened.insert(list[x].path).inserted { stack += (kids[list[x].path] ?? []).reversed() } }
        // 1.5.1 without a 1.5 here or there
        unread += list.indices.filter { !done.contains($0) }.map { list[$0].raw }
        if !free.isEmpty { lines.append(Line(raw: "", text: "", ours: true)); lines += free }
    }
    private func ours(_ p: [Int]) -> Line? { place[p.map(String.init).joined(separator: ".")].map { Line(raw: "", text: $0.name + ($0.sex == .female ? " (بنت)" : ""), path: p, ours: true) } }

    // MARK: what is left
    /// Does a line hold words that nobody has used?
    func leaves(_ l: Line, names: Set<String>) -> Bool {
        func known(_ w: String) -> Bool { w.count < 2 || names.contains(w) || BranchAnswer.harmless.contains(w) }
        return BranchAnswer.words(l.raw).contains { x in
            let w = String(x.drop { $0.isNumber }); if known(w) { return false }                 // «1.2.6وائل»
            if w.first == "و", known(String(w.dropFirst())) { return false }
            return !(w.hasPrefix("لل") && known("ال" + w.dropFirst(2)))
        }
    }
    /// Words that say no more than what was read anyway.
    private static let harmless: Set<String> = {
        var o = remark.union(polite).union(right).union(not).union(filler)
        for s in [Words.sonJoin, Words.daughterJoin, Words.conj, Words.girlMark, Words.boyMark, Words.turkishKid, Words.diedWords, Words.bornWords, Words.dateFill, Words.era] { o.formUnion(s) }
        for p in [Words.deadOne, Words.deadBefore, Words.deadTwo, Words.deadAll] { for w in p { o.formUnion(w) } }
        o.formUnion(Words.kids.keys); o.formUnion(Words.fill.keys); o.formUnion(Hijri.monthNumbers.keys)
        return o.union(set("بدل yerine değil توفى توفت توفا مات ماتت etti etmiş oldu olmuş رحمه رحمها يرحمه يرحمها"))
    }()
}
