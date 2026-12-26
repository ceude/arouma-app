import Foundation

/// Reads names from what people really have: a WhatsApp chat, a note, a typed list.
///
/// It only finds out who is named as whose child in the text. Which person of the tree is meant is found by `Solver`.
struct TextReader {
    static let maxLines = 20_000, maxLength = 4_000

    static func read(_ text: String, family: Family, spaced: SpacedNames = .ask) -> ImportReading {
        // a page of the civil register, or a table out of a sheet, is no list of lines
        if let r = RegisterText.read(text, family: family) { return r }
        if let t = PastedTable.find(text) { return TableReader.read(t, family: family, spaced: spaced) }
        var r = TextReader(family: family, spaced: spaced)
        r.run(text)
        return r.reading
    }

    var reading = ImportReading()
    let family: Family, spaced: SpacedNames
    let tokenizer: Tokenizer
    private let familyKeys: Set<String>, titleWords: Set<String>
    var line = 0
    /// Tables name every father without his own father; equal names then share one entry.
    var internSingles = false

    init(family: Family, spaced: SpacedNames) {
        self.family = family; self.spaced = spaced
        let keys = Set(family.allPeople.map { Letters.key($0.name) }); familyKeys = keys
        titleWords = Set(Letters.words(Lineage.arabicFamily(family.title)) + Letters.words(Lineage.surname(family.title) ?? "")).subtracting(["ال", "ailesi", "family"])
        tokenizer = Tokenizer(language: family.language, known: { keys.contains($0) || KnownNames.isKnown($0) })
    }
    func known(_ key: String) -> Bool { familyKeys.contains(key) || KnownNames.isKnown(key) }

    // MARK: a named person
    struct Mention {
        var name = "", sex: Sex?, dead = false, birth: LifeDate?, death: LifeDate?, note = "", mother: String?
        /// «أم خالد» behind the name: kept in the note, too.
        var called: String?
        /// Fathers, nearest first.
        var up: [Mention] = []
        var key: String { Letters.key(name) }
        mutating func add(note n: String) { note = Letters.noted(note, n) }
        mutating func take(_ k: Token.Kind) {
            switch k {
            case .dead: dead = true
            case .born(let d): birth = d
            case .died(let d): death = d; dead = true
            // two years without a word: born and died
            case .date(let d): if dead { death = d } else if let b = birth, b.calendar == d.calendar, b.year < d.year { death = d; dead = true } else { birth = d }
            case .remark(let d): if d { dead = true }
            default: break
            }
        }
    }
    enum Chunk { case person(Mention), spaced([String]), sibling(Mention), nothing, wife, mother(String), prose }

    // MARK: 1. lines
    private mutating func run(_ text: String) {
        let lines = TextReader.withApostrophes(TextReader.withoutBrackets(Letters.plain(Grammar.beforeNoun(text.precomposedStringWithCanonicalMapping)))).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        allOnes = !lines.prefix(TextReader.maxLines).contains { l in let m = Mark(String(l.prefix(24))); return m.path.count == 1 && m.path[0] > 1 }
        var heads = lines.prefix(TextReader.maxLines).map { $0.count > TextReader.maxLength ? WhatsApp.Head.none : WhatsApp.strip(String($0)) }
        listen(lines, &heads)
        marks = ListMarks(zip(lines, heads).map { l, h in switch h { case .none: return String(l); case .system: return ""; case .message(_, let r): return r } })
        // where the last words of the message begin
        func tail(places: Bool) -> Int {
            var end = min(lines.count, TextReader.maxLines), dated = false
            while end > 0, lines[end - 1].count < 200, case let l = lines[end - 1] {
                if l.allSatisfy(\.isWhitespace) || places && SpokenRemarks.isPlaceLine(l, known) || [.talk].contains(ArabicRemarks.closing(String(l), end: true, titleWords: titleWords, known: known)) { if !l.allSatisfy(\.isWhitespace) { dated = false } } else if places, !dated, SpokenRemarks.isDateLine(l) { dated = true } else { break }
                end -= 1
            }
            if dated { while end < lines.count, !SpokenRemarks.isDateLine(lines[end]) { end += 1 }; end += 1 }          // a year below a name
            return end
        }
        // «الرياض» or «الكويت 2025» as the last words; but not where every man has his town below him
        var end = tail(places: true), places = true; if lines[..<min(end, lines.count)].contains(where: { SpokenRemarks.isPlaceLine($0, known) }) { places = false; end = tail(places: false) }
        end -= 1
        lookAhead(lines)
        for (i, raw) in lines.enumerated() {
            line = i + 1
            if i >= TextReader.maxLines || raw.count > TextReader.maxLength || reading.entries.count >= Family.maxPeople { skip(String(raw.prefix(80)), .tooMuch); if i >= TextReader.maxLines { break }; continue }
            let s: String
            switch heads[i] {
            case .none: s = String(raw)
            case .system: continue
            case .message(let who, let rest): 
                s = TextReader.withoutYes(rest)
                // «ايه», and «ايه وعلي» after «وعلي؟»: nothing new, the list goes on
                if s != rest, s.isEmpty || lastListed.map({ let k = Letters.key(reading.entries[$0].name); return [k, "و" + k].contains(Letters.key(s)) }) ?? false { if s.isEmpty { skip(rest, .notNames) }; if trail?.line == line - 1 { trail!.line = line }; continue }
                if who != sender { if !goesOn(s), ArabicRemarks.closing(s, end: false, titleWords: titleWords, known: known) != .talk { stack = []; closeKin() }; sender = who }
            }
            if WhatsApp.isPlaceholder(s) { continue }
            below = lines[(i + 1)...].prefix(3).first { !$0.allSatisfy(\.isWhitespace) }.map(String.init)
            current = s
            next = ListMarks.next(lines, heads, after: i)
            // the message of the app itself: «*الفهيد*», an empty line, «*مشاري*: سالم، خالد»
            if reading.entries.isEmpty, i + 1 < lines.count, lines[i + 1].allSatisfy(\.isWhitespace), let n = boldTitle(s) { reading.familyName = reading.familyName ?? n; reading.skipped.append(SkippedLine(line: line, text: n, reason: .notNames)); continue }
            unsure = false; if places && i > end && (SpokenRemarks.isPlaceLine(raw, known) || SpokenRemarks.isDateLine(raw)) || SpokenWords.isTalk(s) || reading.entries.isEmpty && Letters.words(s) == ["سلام"] { reading.skipped.append(SkippedLine(line: line, text: Letters.clean(s), reason: .notNames)); continue }
            if sender != nil, case let w = Letters.words(s), w.count == 1, SpokenWords.chat.contains(w[0]), !known(w[0]) { skip(s, .notNames); continue }
            switch ArabicRemarks.closing(s, end: i >= end, titleWords: titleWords, known: known) {
            case .talk: skip(s, .notNames); continue
            case .surname(let n): surnames.add(n); skip(s, .notNames); continue
            case .unsure: unsure = true
            case .no: break
            }
            read(line: TextReader.withoutCommaBeforeFather(s))
            gap = s.allSatisfy(\.isWhitespace)
        }
        finishKin(); toldGrandchildren(); finish()
    }
    /// Not a first name, and not a name with his children below: that stays with the list.
    private func boldTitle(_ s: String) -> String? {
        let t = s.trimmingCharacters(in: .whitespaces), i = t.dropFirst().dropLast(), w = Letters.words(t)
        guard t.count > 2, t.first == "*", t.last == "*", !i.contains(where: { $0 == "*" || $0 == ":" }), let b = below?.trimmingCharacters(in: .whitespaces), b.first == "*", b.contains("*:"), (1...4).contains(w.count) else { return nil }
        guard !w.contains(where: { known($0) || Words.kids[$0] != nil || Words.turkishKid.contains($0) || Words.title.contains($0) }), !Letters.hasArabic(t) || w[0].hasPrefix("ال") else { return nil }
        return Letters.clean(String(i))
    }
    /// "Adam, son of Nasir" and «آدم، ابن ناصر» say the same as without the comma.
    static func withoutCommaBeforeFather(_ s: String) -> String {
        guard s.contains(where: { $0 == "," || $0 == "،" }) else { return s }
        return s.replacingOccurrences(of: "\\s*[,،]\\s*(?=(?:(?:the )?(?:son|daughter) of|s/o|d/o|bin|bint|ibn|ابن|بن|بنت|ابنة)\\s+\\p{L})", with: " ", options: [.regularExpression, .caseInsensitive])
    }
    mutating func skip(_ t: String, _ r: SkippedLine.Reason) { reading.skipped.append(SkippedLine(line: line, text: Letters.clean(t), reason: r == .notNames && holdsNames(t) ? .unclear : r)) }

    /// Blanks, bullets and numbers at the start of a line.
    struct Mark {
        enum Style: Equatable { case none, bullet(Character), number, letter }
        /// "1 Şaban 1938": the first son, not a day. The months of the Hijri year have no years like 1938.
        private static func isMonthName(_ k: String, _ rest: String) -> Bool {
            guard Hijri.monthNumbers[k]?.1 == .hijri, KnownNames.isKnown(k) else { return false }
            let y = rest.split { !$0.isNumber }.first { $0.count > 2 }.flatMap { Int($0) }; return y.map { $0 > 1600 } ?? true
        }
        private static let roman = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
        var indent = 0, style = Style.none, path: [Int] = [], rest = ""
        init(_ s: String) {
            var c = Array(s)[...]
            func blanks() { while let f = c.first { if f == "\t" { indent += 4 } else if "|`+\\".contains(f), c.dropFirst().first.map({ "_-─ |".contains($0) }) ?? false { indent += 1; c.removeFirst(); while let g = c.first, "_-─".contains(g) { indent += 1; c.removeFirst() }; continue } else if f == " " || "│├└─┌┐╰╭┃━".contains(f) { indent += 1 } else { break }; c.removeFirst() } }
            // letters that belong to the frame of the message, not to the name
            while let l = c.last, l.isWhitespace { c.removeLast() }
            blanks()
            while let k = c.first?.unicodeScalars.first, c.first!.unicodeScalars.contains(where: { $0.value == 0x20E3 }), k.isASCII, let i = c.indices.first { c.replaceSubrange(i...i, with: [Character(k), "."]) ; break }          // 1️⃣
            if c.first == "🔟" { c.replaceSubrange(c.startIndex...c.startIndex, with: ["1", "0", "."]) }
            guard let f = c.first else { return }
            if f.isASCII, f.isNumber || (f == "(" && c.dropFirst().first?.isNumber == true && c.dropFirst().first?.isASCII == true) {
                var k = c; let wrapped = f == "("; if wrapped { k.removeFirst() }
                var parts: [Int] = [], digits = ""
                func close() { if let v = Int(digits), digits.count <= 3 { parts.append(v) } else if !digits.isEmpty { parts.append(-1) }; digits = "" }
                var end = k
                while let x = k.first {
                    if x.isASCII, x.isNumber { digits.append(x); k.removeFirst(); if k.first.map({ !($0.isASCII && $0.isNumber) }) ?? true { close(); end = k } }
                    else if ".-/_".contains(x), k.dropFirst().first.map({ $0.isASCII && $0.isNumber }) ?? false { k.removeFirst() } else { break }
                }
                k = end
                // "1a) Ali", "1.b) Veli"
                if !parts.isEmpty {
                    var q = k, more: [Int] = []; let abc = Array("abcdefgh")
                    while true {
                        if let d = q.first, ".-".contains(d) { q.removeFirst() }
                        if let l = q.first, l.isASCII, l.isNumber { let n = q.prefix { $0.isASCII && $0.isNumber }; more.append(Int(String(n.prefix(3))) ?? 0); q = q.dropFirst(n.count) } else if let l = q.first, let v = abc.firstIndex(where: { String($0) == l.lowercased() }), let x = q.dropFirst().first, x == ")" || x.isASCII && x.isNumber || x == "." && q.dropFirst(2).first?.isNumber ?? false { more.append(v + 1); q.removeFirst() } else { break }
                    }
                    if !more.isEmpty, q.first == ")" { parts += more; k = q }
                }
                var sign = false
                while let x = k.first, ".-)ـ–—:/،,°".contains(x) || x.unicodeScalars.contains(where: { $0.value == 0x20E3 }) { k.removeFirst(); sign = true }
                let gap = k.first == " " || k.first == "\t"
                if !parts.isEmpty, !parts.contains(-1), parts.count <= 12, sign || wrapped || gap || (k.first?.isLetter ?? false) {
                    while k.first == " " || k.first == "\t" { k.removeFirst() }
                    // «3 أبناء» and "12 Recep 1375" are not numbered names
                    let next = Letters.fold(String(k.prefix { $0.isLetter }))
                    if sign || wrapped || parts.count > 1 || !(Words.fill[next] != nil || Words.kids[next] != nil || Words.turkishKid.contains(next) || Words.siblings.contains(next) || Hijri.monthNumbers[next] != nil && !Mark.isMonthName(next, String(k)) || Words.era.contains(next)) { style = .number; path = parts; c = k }
                }
            } else if "-–—•·*▪◦●○►▶→✓√+>~■□◆◇★☆✦➤➢❖⁃‣.ـ,،=".contains(f) || (f.unicodeScalars.first!.properties.isEmoji && !f.isNumber) {
                var k = c, n = 0
                while k.first == f { k.removeFirst(); n += 1 }
                // "- - Can" is as deep as "-- Can"
                let own = ListMarks.kind(f); if "-•*▪◦●○+>".contains(own) { while k.count > 2, k[k.startIndex] == " ", ListMarks.kind(k[k.startIndex + 1]) == own { k.removeFirst(2); n += 1 } }
                if f != "*" || n > 1 || k.first == " " {
                    if !(f == "." && n > 3) { indent += (n - 1) * 2 }
                    style = .bullet(f); while let x = k.first, x == " " || x == "\t" || "-–•.".contains(x) || (x.unicodeScalars.first!.properties.isEmoji && !x.isNumber && !x.isASCII) { k.removeFirst() }; c = k
                }
            } else if "IVX".contains(f), case let r = c.prefix(while: { "IVX".contains($0) }), let n = Mark.roman.firstIndex(of: String(r)), let x = c.dropFirst(r.count).first, ".)-".contains(x), let y = c.dropFirst(r.count + 1).first, y == " " || y.isLetter && x != "." {
                style = .number; path = [n + 1]; c = c.dropFirst(r.count + 1); while c.first == " " { c.removeFirst() }          // "II. Ali"
            } else if f.isLetter, c.count > 2 {
                // «أ- ناصر», "a) Nasuh"
                var k = c.dropFirst(); if k.first == "ـ", let n = k.dropFirst().first, "-.)".contains(n) { k.removeFirst() }          // «هـ- بدر»
                if let x = k.first, x == ")" || x == "-" || (x == "." && "أابجدهوزabcdefgh".contains(f) && k.dropFirst().first == " "), !"dDöÖtT".contains(f) || x != "." { style = .letter; c = k.dropFirst(); while c.first == " " { c.removeFirst() } }
            }
            rest = String(c)
        }
    }

    // MARK: 2. the outline
    struct Level {
        var indent: Int, style: Mark.Style, last: Int, path: [Int]
        /// The person this line stands for; -1: several, so nobody can be said to be the father of the lines below.
        var entry: Int
        /// The line ended with a colon: names follow, even at the same margin.
        var open = false
        /// "Hüseyin: 3 çocuk": so many names at the same margin belong to him.
        var limit = Int.max
        var label = false, sex: Sex?, grand = false, mother: String?
        var kids: (indent: Int, style: Mark.Style)?, plainKids = 0, namedKids = 0
        /// Place in `reading.either`, if the father is one of two men.
        var either: Int?
        /// The same for the last one of his marked children.
        var mark: Int?
        /// «أحفاد خالد»: whose grandchildren follow (`ImportEntry.grandfather`).
        var elder: Int?
        /// He stands on a line of his own above «الأولاد: …»; the names below a line nobody could read wait with it.
        var alone = false, waits = false
        /// The one child of a line «Oğlu: Ali»: only lines further in are his.
        var child = false
        /// «عيال حميد», "Hamit'in çocukları:": the names below are his children for sure.
        var announced = false, colon = false
    }
    private var marks = ListMarks([]), doubtful = false
    var stack: [Level] = [], paths: [[Int]: Int] = [:], allOnes = false

    /// Finds the level a line belongs to, drops deeper ones, and gives back where its father stands in the stack (-1: no father known).
    mutating func enter(_ m: Mark, heading: Bool = false, explicit: Bool = false) -> Int {
        leaveChild(m); var m = m
        // a margin between two others, one blank too deep: the nearer one is meant
        if m.path.count < 2, !stack.contains(where: { $0.indent == m.indent }), let a = stack.lastIndex(where: { $0.indent < m.indent }), a > 0, a + 1 < stack.count, m.indent - stack[a].indent < stack[a + 1].indent - m.indent, stack[a].style == m.style { m.indent = stack[a].indent }
        // "Mehmet / 1a) Ali / 1b) Veli": nobody has the number 1
        if m.path.count > 1, paths[Array(m.path.dropLast())] == nil, !stack.contains(where: { !$0.path.isEmpty && $0.path.count < m.path.count }) { while let t = stack.last, t.path.count >= m.path.count { stack.removeLast() }; m.path = [m.path.last!] }
        if m.path.count > 1 {
            while let t = stack.last, t.path.isEmpty ? !t.open : t.path.count >= m.path.count { stack.removeLast() }
            if let t = stack.last, t.path == Array(m.path.dropLast()) { return stack.count - 1 }
            if let e = paths[Array(m.path.dropLast())] { stack.append(Level(indent: m.indent, style: .number, last: 0, path: Array(m.path.dropLast()), entry: e)) }
            return stack.count - 1
        }
        var i = stack.count - 1
        while i >= 0 {
            let l = stack[i]
            if m.indent > l.indent { break }
            if m.indent == l.indent {
                if explicit, l.style == .none, m.style == .none { i -= 1; continue }                 // «أبناء خالد» ends whatever stood open at this margin
                if l.style == m.style {
                    if l.open && l.plainKids < l.limit && (l.kids == nil || (l.kids!.indent == m.indent && l.kids!.style == m.style)) && !heading { break }
                    if m.style == .number, !allOnes, l.last + 1 != m.path[0] {
                        if m.path[0] == 1, i == stack.count - 1 { break }                                                  // counting starts again: one step deeper
                        if stack[..<i].contains(where: { $0.indent == m.indent && $0.style == .number && $0.last + 1 == m.path[0] }) { i -= 1; continue }
                    }
                    // «فهد / عياله: / - سعد / وليد»: whoever leaves the label leaves the man above it as well
                    if l.label, i > 0, stack[i - 1].entry == l.entry, stack[i - 1].indent == l.indent, stack[i - 1].style == l.style { i -= 1 }
                    i -= 1; break
                }
                let same = stack[..<i].last { $0.indent == m.indent && $0.style == m.style }
                if same == nil { break }        // a new kind of mark: one step deeper
                // «1- سالم / 2- فهد / عيال سالم: / 1- محمد»: the first line below a heading is his, unless it counts on
                if !heading, l.open, l.kids == nil, l.style == .none || l.announced, i == stack.count - 1, m.style != .number || same!.last + 1 != m.path[0] { break }
            }
            i -= 1
        }
        // so many children were announced, and they have been named
        while i >= 0, stack[i].plainKids >= stack[i].limit, m.indent <= stack[i].indent { i -= 1 }
        stack.removeSubrange((i + 1)...)
        if i >= 0, stack[i].kids == nil { stack[i].kids = (m.indent, m.style) }
        if i >= 0, m.style != .none, let x = stack[i].mark { reading.either[x].goesOn = true }
        return i
    }
    private mutating func leaveChild(_ m: Mark) { if let i = stack.firstIndex(where: { $0.child && m.indent <= $0.indent }) { stack.removeSubrange(i...) } }
    mutating func push(_ m: Mark, _ entry: Int, open: Bool = false, label: Bool = false, sex: Sex? = nil, grand: Bool = false, elder: Int? = nil) {
        stack.append(Level(indent: m.indent, style: m.style, last: m.path.last ?? 0, path: m.path, entry: entry, open: open, label: label, sex: sex, grand: grand, mother: open ? wife : nil, elder: elder))
        if wife != nil, entry >= 0 { husband = entry }
        if let g = elder, g >= 0 { grandOf = g }
        if !m.path.isEmpty, entry >= 0 { paths[m.path] = entry; reading.numbers[entry] = m.path.map(String.init).joined(separator: ".") }
    }
    /// Father, sex and mother that a place in the stack gives to a child.
    func father(_ i: Int) -> (id: Int?, sex: Sex?, mother: String?) { guard i >= 0, stack[i].entry >= 0, !stack[i].grand else { return (nil, i >= 0 ? stack[i].sex : nil, nil) }; return (stack[i].entry, stack[i].sex, stack[i].mother) }

    // MARK: 3. entries
    /// Lineages written before. In a text one is only the same man as long as nobody else of his name was listed since.
    private var chains: [String: (entry: Int, count: Int)] = [:]
    /// Entries by name.
    private var byKey: [String: [Int]] = [:]
    var named: [String: Int] = [:]          // father and name: entry
    var counts: [String: Int] = [:]         // listed people with this name
    /// Under «الجيل الثالث» every father is one of the second generation.
    var generation: Int?, ofGeneration: [Int: [Int]] = [:]
    private var list = 0
    mutating func store(_ m: Mention, father: Int?, reference: Bool) -> Int {
        let id = reading.entries.count
        reading.entries.append(ImportEntry(id: id, name: m.name, isReference: reference, sex: m.sex, passedAway: m.dead || m.death != nil, birth: m.birth, death: m.death, note: m.note, mother: m.mother, father: father, line: line))
        if let f = father, named["\(f)|\(m.key)"] == nil { named["\(f)|\(m.key)"] = id }
        if !reference { counts[m.key, default: 0] += 1 }
        byKey[m.key, default: []].append(id)
        return id
    }
    /// Entry of a man who is only mentioned. The same full lineage always gives the same entry.
    mutating func reference(_ m: Mention, _ up: ArraySlice<Mention>) -> Int {
        let line = [m] + up, path = line.map(\.key).joined(separator: "<"), single = up.isEmpty && !internSingles, count = internSingles ? 0 : counts[m.key] ?? 0
        // Only the same whole lineage is the same man: the راشد in «علي بن راشد» need not be the one in «سعد بن راشد».
        if !single, let c = chains[path], c.count == count {
            var a: Int? = c.entry; for x in line { guard let k = a else { break }; if x.dead { reading.entries[k].passedAway = true }; a = reading.entries[k].father }
            return c.entry
        }
        var father: Int?
        for x in line.reversed() { father = store(x, father: father, reference: true) }
        if !single { chains[path] = (father!, count) }
        return father!
    }
    /// A listed person below `parent` (nil: father unknown unless the name brings him along).
    @discardableResult mutating func add(_ m0: Mention, below parent: Int?, sex: Sex? = nil, mother: String? = nil) -> Int {
        var m = m0; m.sex = m.sex ?? sex; m.mother = m.mother ?? mother
        if let g = generation, parent == nil {
            let fit = (ofGeneration[g - 1] ?? []).filter { i in
                var a: Int? = i; for x in m.up { guard let k = a else { break }; if Letters.key(reading.entries[k].name) != x.key { return false }; a = reading.entries[k].father }; return true
            }
            let e = fit.count == 1 ? store(m, father: fit[0], reference: false) : m.up.first.map { f in store(m, father: reference(f, m.up.dropFirst()), reference: false) } ?? store(m, father: nil, reference: false)
            ofGeneration[g, default: []].append(e); return e
        }
        guard let f = m.up.first else {
            // "Ben Emre, babam Kemal" and then "Kemal'in çocukları: Emre, Murat"
            if let p = parent, let q = named["\(p)|\(m.key)"], ownKin.contains(q) { note(m, q); return q }
            return store(m, father: parent, reference: false)
        }
        if let p = parent {
            // «أبناء ناصر:» and then «سعد بن ناصر»: the father is the one of the heading
            let e = reading.entries[p]
            if Letters.key(e.name) == f.key {
                var a = e.father, same = true
                for x in m.up.dropFirst() { guard let i = a else { break }; if Letters.key(reading.entries[i].name) != x.key { same = false; break }; a = reading.entries[i].father }
                let open = stack.last.map { $0.entry == p && $0.open } ?? false
                if same, open || !m.up.dropFirst().isEmpty || counts[f.key, default: 0] < 2 { if f.dead { reading.entries[p].passedAway = true }
                    // «حميد بن خلفان» after حميد was listed among the sons of خلفان
                    if let q = named["\(p)|\(m.key)"], !reading.entries[q].isReference { note(m, q); if reading.entries[q].note.isEmpty { reading.entries[q].note = m.note }; return q }
                    return store(m, father: p, reference: false)
                }
            }
            // «ذرية ناصر:» and then «فهد بن راشد» with راشد already listed below him
            if let q = named["\(p)|\(f.key)"], m.up.count == 1 { return store(m, father: q, reference: false) }
        }
        let r = brotherOf.flatMap { agrees($0, m.up) ? $0 : nil } ?? reference(f, m.up.dropFirst()), e = store(m, father: r, reference: false)
        reading.restated.insert(e); return e
    }

    /// «• راشد بن سالم / - سالم / • محمد بن سالم»: the father of the one before with the same mark; both say the same سالم.
    private var brotherOf: Int?
    private func agrees(_ f: Int, _ up: [Mention]) -> Bool { var a: Int? = f; for x in up { guard let i = a, Letters.key(reading.entries[i].name) == x.key else { return false }; a = reading.entries[i].father }; return true }

    // MARK: 4. one line
    mutating func read(line s: String) {
        if let p = ownSentences(s) ?? myPeople(s) { p.forEach { read(line: $0) }; return }
        if generationLine(s) { return }
        var m: Mark; (m, doubtful) = marks.meant(Mark(s), s, line - 1) { o in stack.first { $0.style == o || $0.entry >= 0 }?.style == o }
        if labelLine(m, s) || belowBranch(m, s) || branchLine(m, s) { return }
        var t = toldInPassing(sonsOfWhom(misplaced(TextReader.plainWords(TextReader.withoutMyself(tokenizer.tokens(m.rest))))))
        // «الجد: سعد / الجدة: موضي»
        if eldest != nil, t.count > 2, t[1].isColon, ["الجده", "babaanne", "nine", "grandmother"].contains(t[0].key) { t[0] = TextReader.word(Letters.hasArabic(s) ? "زوجته" : family.language == .en ? "wife" : "eşi") }
        if laterWife(t, m) || wifeLine(t, m, s) || saidOfLast(t) { return }
        t = sonLine(t, &m)
        tell(t, m, s); if sons.head == -2, sons.line == line { brood += recent; recent = brood } else { brood = [] }
         if t.contains(where: \.genitive) || t.count > 2 && t.allSatisfy(\.isWord) && TextReader.sonWords.contains(t[t.count - 2].key), let l = t.last(where: \.isWord), !Words.turkishKid.contains(l.key), !t.contains(where: \.isColon) { sons.other = line }
    }
    mutating func tell(_ t0: [Token], _ m: Mark, _ s: String) {
        let t = Letters.hasArabic(s) ? t0 : withBareEndings(TextReader.withEndings(t0))
        // "Dede: Kazım", «الجد مبارك»: the oldest one, whatever word says so
        let first = reading.entries.isEmpty
        defer { if first, eldest == nil, reading.entries.filter({ !$0.isReference }).count == 1, !t.contains(where: \.isSeparator), let w = t.first(where: \.isWord), Words.founderLabel.contains(w.key) || Words.headOf.contains(w.key) && t.contains(where: { Words.headOfWhat.contains($0.key) }), next == .name { eldest = eldestHere } }
        defer { if first, bracketHead { eldest = eldestHere } }
        let parts = statements(t); follows = false; defer { follows = false }
        for (i, t) in parts.enumerated() where i > 0 { if i == 1 { tellOne(parts[0], m, s) }; var b = m; b.style = .none; b.path = []; follows = true; let old = sons.lift; if TextReader.isSonLine(t.prefix(3).filter(\.isWord).map(\.key), tail: false) { sons.lift = true }; let u = sonLine(t, &b); sons.lift = old; tellOne(u, b, t.map(\.text).joined(separator: " ")) }
        if parts.count == 1 { tellOne(t, m, s) }
    }
    private mutating func tellOne(_ t: [Token], _ m: Mark, _ s: String) {
        var t = t; let other = otherSon(&t); defer { if let o = other { settle(o) } }
        for t in everyday(t, m, s) { rememberWife(t); for t in spoken(TextReader.oneArrow(fatherInBrackets(t)), m, s) { read(t, m, s) } }
        sonsBetween()
        if let k = unsureSpouse { unsureSpouse = nil; childOrSpouse(k) }
        if let n = announced, let l = stack.last, l.open { stack[stack.count - 1].limit = n }; announced = nil
    }
    mutating func read(_ raw: [Token], _ m: Mark, _ s: String) {
        let first = reading.entries.count
        guard let own = pronoun(raw, m, s) else { return }
        guard let kin = kinLine(own, m, s) else { let new = reading.entries[first...].filter { !$0.isReference }; if !new.isEmpty { recent = new.map(\.id) }; return }          // "Kemal amcam, onun oğlu Ali"
        defer { rememberKin(from: first); let new = reading.entries[first...], own = new.filter { !$0.isReference }; if !new.isEmpty { recent = (own.isEmpty ? Array(new) : own).map(\.id) } }
        headOfSheet(kin, m); let heard = arabic(plainForm(kin)); var t = heard.t
        if heard.mine { writer(m) }
        if let j = wife(t) {
            let end = t[(j + 1)...].firstIndex { if case .comma = $0.kind { return true }; return $0.isColon } ?? t.count
            skip(s, .wife); t.removeSubrange(j..<end)
        }
        guard t.contains(where: { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }) else {
            if t.contains(where: { !$0.isSeparator && !$0.isNumber && !$0.isColon }), let e = lastListed {
                for x in t { if case .dead(.all, _) = x.kind, let f = reading.entries[e].father { for i in reading.entries.indices where reading.entries[i].father == f { reading.entries[i].passedAway = true } }; reading.entries[e].take(x.kind) }
            } else if t.contains(where: \.isNumber) { skip(s, .notNames) }
            return
        }
        if let f = t.first(where: \.isWord), ["اما", "واما"].contains(f.key), t.count > 1 { t.removeFirst(t.firstIndex(where: \.isWord)! + 1); about = true } else { about = false }
        t = married(withoutTalk(t)); wife = wife ?? heard.mother; order = heard.order; fromHer = heard.mother != nil
        if childless(t, m, s) || again(t, m) { return }
        let w = t.filter(\.isWord)
        if isTitle(w, t) || isProse(w, t) || s.contains("://") { skip(s, .notNames); return }
        if let c = t.firstIndex(where: \.isColon), c > 0 { withColon(Array(t[..<c]), Array(t[(c + 1)...]), m, s) } else { plain(t.first?.isColon == true ? Array(t.dropFirst()) : t, m, s) }
    }
    /// «ايه وعلي» → «وعلي». Only in a chat, and only written like this: آية is a girl's name.
    private static func withoutYes(_ s: String) -> String { let w = s.split(separator: " ", maxSplits: 1).map(String.init); return w.first.map { ["ايه", "إيه", "أيه", "ايوه", "أيوه", "ايوا", "نعم", "اي"].contains($0) } ?? false ? w.dropFirst().first ?? "" : s }
    /// «وعلي؟»: somebody else adds a name to the list.
    private func goesOn(_ s: String) -> Bool { guard let w = Letters.words(s).first, w.first == "و", w.count > 2, !KnownNames.waw.contains(w) else { return false }; return known(String(w.dropFirst())) }
    /// A last line that may be a surname or a man: «الدريبي».
    private var unsure = false
    private let surnames = ArabicRemarks.Surnames()
    /// Who sent the message, and what the next line is.
    private var sender: String?, next = ListMarks.Next.other, order: [Sex] = [], writers: [Int] = []
    /// (Only the results leave this function: a line that lives on would keep hold of all entries and have them copied.)
    private func arabic(_ t: [Token]) -> (t: [Token], mother: String?, order: [Sex], mine: Bool) {
        let said = counts, tree = familyKeys, entries = reading.entries, f = family
        let l = ArabicLine(t, first: entries.isEmpty, names: next == .name, said: { said[$0] != nil || tree.contains($0) }, known: KnownNames.isKnown, isSon: { a, b in
            entries.contains { Letters.key($0.name) == a && $0.father.map { Letters.key(entries[$0].name) == b } ?? false } || f.allPeople.contains { Letters.key($0.name) == a && f.father(of: $0.id).map { Letters.key($0.name) == b } ?? false }
        })
        return (l.t, l.mother, l.order, l.mine)
    }
    /// «عيالي محمد وعلي»: the children of whoever sent the message, never of the man the lines before were about.
    private mutating func writer(_ m: Mark) {
        stack = []; if let e = kin[.mine]?.at[""]?.first { push(m, e); stack[0].alone = true; return }
        guard let w = sender.map({ tokenizer.tokens($0).filter { $0.isWord && !Words.kin.contains($0.key) } }), case .person(let p) = chunk(w) else { return }
        var u = units(w).map { text([$0]) }; if u.count > 1, let l = u.last, isSurname(Letters.key(l), chain: true) { u.removeLast() }
        let e = p.up.isEmpty ? reference(Mention(name: u[0]), u.dropFirst().map { Mention(name: $0) }[...]) : reference(p, p.up[...])
        writers.append(e); push(m, e); stack[0].alone = true
    }
    /// The sender counts only if he is in the list or in the tree; otherwise his children wait for an answer.
    private mutating func checkWriters() {
        for w in writers {
            let k = Letters.key(reading.entries[w].name), up = reading.entries[w].father.map { Letters.key(reading.entries[$0].name) }
            let fits = familyKeys.contains(k) || reading.entries.contains { e in !writers.contains(e.id) && (!e.isReference || reading.headings.contains(e.id)) && Letters.key(e.name) == k && (up == nil || e.father == nil || Letters.key(reading.entries[e.father!].name) == up) }
            if fits { reading.headings.insert(w); continue }
            let own = reading.entries.indices.filter { reading.entries[$0].father == w }; for c in own { reading.entries[c].father = nil }; reading.entries[w].father = nil; brothers(own)
        }
    }
    /// "Nasuh ∞ Hatice", or "Hamdi & Emine" with their children on the lines below: where the wife begins.
    private func wife(_ t: [Token]) -> Int? {
        if let j = t.firstIndex(where: { if case .married = $0.kind { return true }; return false }) { return j }
        // "Mustafa'nın eşi Hatice, çocukları: …"
        if let j = t.indices.dropFirst().first(where: { t[$0].isWord && Words.wife.contains(t[$0].key) }), let c = t[j...].firstIndex(where: \.isSeparator), t[..<j].contains(where: \.isWord), t[c...].contains(where: { $0.isWord && Words.kids[$0.key] != nil }) { return j }
        guard nested, !t.contains(where: \.isColon) else { return nil }
        let c = t.indices.filter { if case .comma = t[$0].kind { return true }; return false }
        guard let j = c.only, t[j].text == "&", let a = t[..<j].first(where: \.isWord), let b = t[(j + 1)...].first(where: \.isWord), KnownNames.isFemale(b.key), !KnownNames.isFemale(a.key) else { return nil }
        return j
    }
    /// Brings spoken forms to the ones the rest understands: "Mehmet’in 3 oğlu 1 kızı var" → "Mehmet’in çocukları", «الجد سعيد» → «سعيد».
    private func plainForm(_ t0: [Token]) -> [Token] {
        var t = t0
        func word(_ i: Int) -> String { t.indices.contains(i) && t[i].isWord ? t[i].key : "" }
        // "Nasuh dedenin çocukları", "Raşit amca", "Osman'ın tek oğlu"
        var i = 1
        while i < t.count {
            if !word(i - 1).isEmpty, !Letters.hasArabic(t[i].text), Words.turkishKin.contains(word(i)) { t.remove(at: i); t[i - 1].genitive = true; continue }
            if !word(i - 1).isEmpty, Words.turkishKinPlain.contains(word(i)), t[i].text.first!.isLowercase, !Words.founder.contains(word(i - 1)), !Words.greatest.contains(word(i - 1)) { t.remove(at: i); continue }
            if t[i - 1].genitive, Words.turkishOrder.contains(word(i)), i + 1 < t.count, t[(i + 1)...].contains(where: { $0.isWord && Words.turkishKid.contains($0.key) }) { t.remove(at: i); continue }
            i += 1
        }
        // "Fatmanın çocukları": the apostrophe is often left out
        for i in t.indices.dropLast() where ["olanlar", "olan", "dogan", "doganlar", "olma", "dogma"].contains(word(i + 1)) {          // "Mehmet’ten olanlar: …"
            let p = t[i].text.split(separator: "'"); if p.count == 2, ["ten", "tan", "den", "dan"].contains(p[1].lowercased()) { t[i].text = String(p[0]); t[i].key = Letters.fold(t[i].text); t[i].genitive = true; t[i + 1] = Token(kind: .word, text: "çocukları", key: "cocuklari", blank: true) }
        }
        if let c = t.firstIndex(where: \.isColon), c > 2, Words.turkishKid.contains(word(c - 1)), t[c - 2].isNumber { t.replaceSubrange((c - 2)..<c, with: [Token(kind: .word, text: "çocukları", key: "cocuklari", blank: true)]) }          // "Ali 2 çocuk: …"
        for i in t.indices where t[i].isWord && !t[i].genitive && i + 1 < t.count && !Letters.hasArabic(t[i].text) {
            var j = i + 1; while j < t.count, t[j].isNumber || Words.fill[word(j)] != nil { j += 1 }
            guard Words.turkishKid.contains(word(j)), let s = bareName(t[i]) else { continue }
            t[i].text = s; t[i].key = Letters.fold(s); t[i].genitive = true
        }
        // "3 oğlu 1 kızı var", "had 3 sons and 2 daughters"
        func counted(from a: Int, _ kids: Set<String>, until end: Set<String>) -> (end: Int, boys: Bool, girls: Bool)? {
            var j = a, boys = false, girls = false, n = 0
            while j < t.count, !end.contains(word(j)) || end.isEmpty {
                let w = word(j)
                if kids.contains(w) { n += 1; if ["oglu", "ogullari", "oglan", "erkek", "sons", "son"].contains(w) { boys = true } else if ["kizi", "kizlari", "kiz", "daughters", "daughter"].contains(w) { girls = true } else { boys = true; girls = true } }
                else if !(t[j].isNumber || t[j].isSeparator || Words.conj.contains(w) || Words.fill[w] != nil) { break }
                j += 1
            }
            return n == 0 || (!end.isEmpty && !end.contains(word(j))) ? nil : (j, boys, girls)
        }
        func put(_ r: Range<Int>, _ c: (end: Int, boys: Bool, girls: Bool)) { let w = c.boys == c.girls ? "çocukları" : c.boys ? "oğulları" : "kızları"; t.replaceSubrange(r, with: [Token(kind: .word, text: w, key: Letters.fold(w), blank: true)]) }
        if let g = t.firstIndex(where: \.genitive), let c = counted(from: g + 1, Words.turkishKid, until: Words.turkishWere) { put((g + 1)..<(c.end + 1), c) }
        else if t.first?.isNumber == true, let c = counted(from: 0, Words.turkishKid, until: Words.turkishWere) { put(0..<(c.end + 1), c) }          // "3 oğlu olmuş: …"
        else if let h = t.firstIndex(where: { $0.isWord && ["had", "has"].contains($0.key) }), h > 0, let c = counted(from: h + 1, Words.englishKid, until: []), !(1..<h).contains(where: { t[$0].isSeparator }) { put(h..<c.end, c) }
        // "Sheikha is the daughter of Saeed", "Kaan, Osman'ın oğlu"
        if let k = t.indices.first(where: { ["son", "daughter"].contains(word($0)) && word($0 + 1) == "of" && !word($0 + 2).isEmpty }), k > 1 {
            var a = k; while a > 1, ["is", "was", "the", "a"].contains(word(a - 1)) { a -= 1 }
            if a < k { let w = word(k) == "son" ? "bin" : "bint"; t.replaceSubrange(a...(k + 1), with: [Token(kind: .word, text: w, key: w, blank: true)]) }
        }
        if t.count > 2, let l = t.last, ["oglu", "ogludur", "kizi", "kizidir"].contains(l.key), let g = t.firstIndex(where: \.genitive), g > 0, t[g...].dropLast().allSatisfy({ $0.isWord }), l.key.hasSuffix("dur") || l.key.hasSuffix("dir") || { if case .comma = t[g - 1].kind { return true }; return false }() {
            let w = l.key.hasPrefix("og") ? "bin" : "bint"; var name = Array(t[..<g]), father = Array(t[g...].dropLast())
            if let c = name.last, !c.isWord { name.removeLast() }
            father[0].genitive = false; t = name + [Token(kind: .word, text: w, key: w, blank: true)] + father
        }
        // "5 kardeştiler"
        if let i = t.indices.dropFirst().first(where: { Words.siblings.contains(word($0)) && t[$0 - 1].isNumber }) { t.removeSubrange((i - 1)...i) }
        // "Babamın adı Hüseyin", «جدي اسمه صالح», «الجد سعيد», "My grandfather Ibrahim"
        if ["my", "our"].contains(word(0)), Words.kids[word(1)] != nil { t.removeFirst() }
        var founder = false
        if let i = t.firstIndex(where: \.isWord), Words.headOf.contains(word(i)), Words.headOfWhat.contains(word(i + 1)), !word(i + 2).isEmpty { t.removeSubrange(i...(i + 1)); founder = true }
        while let i = t.firstIndex(where: \.isWord), Words.greatest.contains(word(i)), Words.founder.contains(word(i + 1)), !word(i + 2).isEmpty { t.remove(at: i) }
        while let i = t.firstIndex(where: \.isWord), !word(i + 1).isEmpty, !Words.sonJoin.contains(word(i + 1)), !Words.greatest.contains(word(i + 1)), Words.kids[word(i + 1)] == nil {
            let named = Words.isNamed.contains(word(i + 1))
            if named, Words.kinOf.contains(word(i)) || Words.kin.contains(word(i)), !word(i + 2).isEmpty { t.removeSubrange(i...(i + 1)); if ["is", "was"].contains(word(i)) { t.remove(at: i) }; founder = true }
            else if named, Words.greatest.contains(word(i)), word(i) != "the", !word(i + 2).isEmpty { t.removeSubrange(i...(i + 1)); founder = true }
            else if !named, Words.founder.contains(word(i)) || (Words.kin.contains(word(i)) && !["ابي", "father", "uncle"].contains(word(i))) { t.remove(at: i); founder = true }
            else { break }
        }
        // "Dedemiz Hamdi Trabzon’dan gelmiş."
        if founder, !t.contains(where: { if case .comma = $0.kind { return true }; return $0.isColon }), kidsWord(t) == nil, let j = t.indices.dropFirst().first(where: { t[$0].isWord && (t[$0].text.contains("'") || Words.story.contains(t[$0].key)) }) { t.removeSubrange(j...) }
        return t
    }
    /// Fatmanın → Fatma, Recebin → Recep, if that is a name we know or the text has used.
    func bareName(_ x: Token) -> String? {
        let k = Array(x.key), s = Array(x.text)
        guard k.count == s.count, k.count > 4, !known(x.key), counts[x.key] == nil else { return nil }
        for (n, vowel) in [(3, true), (2, false)] where ["in", "un"].contains(String(k.suffix(2))) {
            if vowel && k[k.count - 3] != "n" { continue }
            let a = k.dropLast(n), b = String(s.dropLast(n)); guard let l = a.last, "aeiou".contains(l) == vowel, a.count > 1 else { continue }
            func fits(_ q: String) -> Bool { known(q) || counts[q] != nil }
            if fits(String(a)) { return b }
            if let h = ["b": "p", "d": "t", "c": "ç", "g": "k"][String(l)], fits(String(a.dropLast()) + Letters.fold(h)) { return String(b.dropLast()) + h }
        }
        return nil
    }
    /// «هذي أسماء عيال جدي صالح» → «عيال صالح», «نسيت علي، عياله: …» → «علي، عياله: …»
    private func withoutTalk(_ t: [Token]) -> [Token] {
        guard !t.contains(where: { if case .stop = $0.kind { return "?؟".contains($0.text) }; return false }), let k = kidsWord(t) else { return t }
        var o = t; let end = k.end
        if k.kids.form == .construct {
            while end < o.count, o[end].isWord, Words.kin.contains(o[end].key), o[(end + 1)...].contains(where: \.isWord), !o[..<(end + 1)].contains(where: \.isColon) { o.remove(at: end) }
            if t[..<k.at].allSatisfy({ !$0.isWord || Words.prose.contains($0.key) || Words.lead.contains($0.key) }) { o.removeFirst(k.at) }
        } else {
            var n = 0; while n < k.at, o[n].isSeparator || o[n].key == "الله" || Words.prose.contains(o[n].key) || Words.lead.contains(o[n].key) || (n > 0 && Words.kin.contains(o[n].key)) { n += 1 }
            if n < k.at { o.removeFirst(n) }
        }
        return o
    }
    /// «ناصر تزوج من نورة وأنجبت له: …»: the children stand below ناصر and their mother is نورة.
    private mutating func married(_ t: [Token]) -> [Token] {
        wife = spouse; spouse = nil
        guard let a = t.firstIndex(where: { $0.isWord && Words.married.contains($0.key) }), let k = kidsWord(t), k.at > a, k.kids.form != .construct else { return t }
        let w = t[(a + 1)..<k.at].filter { $0.isWord && !["من", "ايضا", "ثم"].contains($0.key) }.prefix { !Words.bore.contains($0.key) }
        if !w.isEmpty { wife = w.map(\.text).joined(separator: " ") }
        // «وتزوج من سارة وأنجبت له: …» without a name goes on with the man of the line about his other wife
        if !t[..<a].contains(where: \.isWord), let h = husband, let i = stack.lastIndex(where: { $0.entry == h }) { stack.removeSubrange((i + 1)...) }
        return Array(t[..<a]) + Array(t[k.at...])
    }
    /// Mother of the names this line speaks of; the line starts with «وأما».
    /// `spouse`: found by «spoken», before the line is read.
    var spouse: String?, wife: String?, husband: Int?, about = false
    /// «أبناء خالد: لا يوجد», "Kemal'in çocuğu yok": says something about a man who is named elsewhere.
    private mutating func childless(_ t: [Token], _ m: Mark, _ s: String) -> Bool {
        guard let r = t.first(where: { if case .remark = $0.kind { return ArabicRemarks.saysChildless($0.text) || TurkishWords.isChildless(Letters.words($0.text)) }; return false }) else { return false }
        let c = chunks(strip(t.filter { x in if case .remark = x.kind { return false }; return !(x.isWord && (Words.kids[x.key] != nil || Words.lead.contains(x.key))) && !x.isColon && !x.isSeparator }))
        guard c.count == 1, case .person(let p) = c[0] else { return false }
        let same = reading.entries.filter { !$0.isReference && Letters.key($0.name) == p.key }
        let about = self.about || t.contains { $0.isColon || $0.genitive || ($0.isWord && Words.kids[$0.key] != nil) }
        var next = self; let place = next.enter(m)          // where the line would stand as a name of its own
        // «سالم: لم يخلف» in a list of brothers: another سالم is not meant
        if lone == line {
            let f = next.father(place).id, plain = place >= 0 && next.stack[place].plainKids > 0 && next.stack[place].namedKids == 0
            if same.isEmpty ? f == nil : same.count > 1 ? !plain || f.map({ named["\($0)|\(p.key)"] != nil }) ?? false : !plain && f != nil && f != same[0].father { return false }
            if same.count > 1 { skip(s, .notNames); return true }
        }
        guard about || (m.style == .none && !same.isEmpty && (next.father(place).id == nil || gap && m.indent == next.stack[place].indent)) else { return false }
        // "- Ali: çocuğu yok" in an outline is the only line that names him
        if same.isEmpty, next.father(place).id != nil || m.style != .none { var q = p; q.add(note: r.text); q.take(r.kind); let f = father(enter(m)); push(m, add(q, below: f.id, sex: f.sex, mother: f.mother)); return true }
        if same.count == 1, !["لا", "yok", "none"].contains(Letters.words(r.text)[0]) || Letters.words(r.text).count > 2 {
            let e = same[0].id; note(p, e); if t.contains(where: { if case .remark(let d) = $0.kind { return d }; return false }) { reading.entries[e].passedAway = true }
            for n in [r.text, p.note] where !n.isEmpty && !reading.entries[e].note.contains(n) { reading.entries[e].note = Letters.noted(reading.entries[e].note, n) }
        } else if same.isEmpty { skip(s, .notNames) }
        return true
    }
    /// The line before was empty.
    private var gap = false
    /// The line below is one step deeper (only looked up for «&»).
    var nested: Bool { below.map { let a = Mark(current), b = Mark($0); return b.indent > a.indent || a.style == .none && b.style != .none } ?? false }
    var current = ""
    /// The next line that is not empty.
    var below: String?
    /// See EverydayLines.swift: somebody speaks of himself, relatives stand as labels, the wives of one man.
    var speaks = false, sheeted = false, wed = Wed(), sons = Sons(), firstborn: (line: Int, head: [Token])?, remarking = false, told = 0, lone = 0, fromHer = false, brood: [Int] = [], held: Token?, marked: [(after: String, name: [Token])] = []
    /// See KinLines.swift.
    /// Signs that join couples all over the text: "Ali - Zehra / Veli - Naz". `unsureSpouse`: only one line looks like that.
    var pairSigns: Set<String> = [], lonePairs: Set<String> = [], unsureSpouse: String?
    var kin: [Relation.Speaker: Kin] = [:], closed: [Kin] = [], ownKin: Set<Int> = [], cousins: Int?, namesake: [String: (entry: Int, line: Int)] = [:], mentioned: [(path: String, key: String)] = [], bareRoles = false, plusCouples = false
    /// See TurkishLines.swift: names of the line before, number of children a line has announced.
    var recent: [Int] = [], announced: Int?, blankLists = false, bracketLists = false, bracketHead = false, owners: [String: Bool] = [:], leaves = 0, grandName: [Token] = [], branchHead: (n: Int, line: Int)?, card: Int?, grandOf: Int?
    var lastListed: Int? { reading.entries.last { !$0.isReference }?.id }

    private func isTitle(_ w: [Token], _ t: [Token]) -> Bool {
        guard let f = w.first else { return false }
        // «شجرة عائلة الهاجري 🌴»: a picture at the end parts no names
        if let e = t.lastIndex(where: { if case .comma = $0.kind { return $0.text.isEmpty }; return !$0.isSeparator || $0.isDash }), t[...e].dropLast(t[e].isSeparator ? 1 : 0).contains(where: { $0.isSeparator && !$0.isDash }) || t[(e + 1)...].contains(where: { $0.isSeparator && !$0.isDash }) { return false }
        if f.key == "ال", w.count <= 3 { return true }
        if Words.title.contains(f.key), !w.contains(where: { Words.kids[$0.key] != nil }) {
            // «شجرة عائلة الفارس»
            if Letters.hasArabic(f.text), let i = w.lastIndex(where: { ["عايله", "اسره", "قبيله", "ال", "شجره"].contains($0.key) }), i + 1 < w.count { let n = (w[i].key == "ال" ? "آل " : "") + w[i + 1].text; if w[i].key == "ال" || w[i + 1].key.hasPrefix("ال") { for _ in 0..<4 { surnames.add(n) } } }
            return true
        }
        return w.count > 1 && Words.titleEnd.contains(w.last!.key) && !t.contains(where: \.isColon)
    }
    private func isProse(_ w: [Token], _ t: [Token]) -> Bool {
        let hits = w.indices.filter { Words.prose.contains(w[$0].key) && !($0 + 1 < w.count && w[$0 + 1].key == "الله" && w[$0].key == "ضيف") }.count
        if hits == 0 { return false }
        // «هذه أسماء أبناء ناصر: راشد، خالد» has a list behind the colon
        if let c = t.firstIndex(where: \.isColon), t[..<c].contains(where: { Words.kids[$0.key] != nil }) { return false }
        return hits > 1 || w.count < 8 || t.contains { if case .stop = $0.kind { return "?؟!".contains($0.text) }; return false } || !t.contains(where: \.isSeparator)
    }

    /// The first word that says "children", with its meaning at this place.
    func kidsWord(_ t: [Token]) -> (at: Int, end: Int, kids: Words.Kids)? {
        for (i, x) in t.enumerated() where x.isWord {
            let next = i + 1 < t.count && t[i + 1].isWord ? t[i + 1] : nil
            if x.key == "ابنه", !x.text.hasSuffix("ة"), i > 0 || next != nil || t.count == 1 { return (i, i + 1, Words.Kids(form: .possessive, sex: .male)) }                                   // «ناصر ابنه راشد»
            if x.key == "ولده" || x.key == "بنته" || x.key == "ابنته", next != nil || i > 0 || t.count == 1 { return (i, i + 1, Words.Kids(form: .possessive, sex: x.key == "ولده" ? .male : .female)) }
            if i == 0, x.key == "ابن" || x.key == "بنت" || x.key == "ولد" || (x.key == "ابنه" && x.text.hasSuffix("ة")), next != nil, !t.contains(where: { Words.sonJoin.contains($0.key) && $0.key == "بن" }) || t.contains(where: \.isColon) { return (0, 1, Words.Kids(form: .construct, sex: x.key == "ابن" || x.key == "ولد" ? .male : .female)) }
            guard var k = Words.kids[x.key] ?? (i == 0 && x.key.first == "و" ? Words.kids[String(x.key.dropFirst())] : nil) else { continue }
            if k.form == .construct {
                // «أبناء المرحوم ناصر»
                if next == nil, i + 2 < t.count, case .dead(_, before: true) = t[i + 1].kind, t[i + 2].isWord { return (i, i + 1, k) }
                // «بنات» alone, or «وله ٣ أبناء»
                if next == nil { if i == 0 { k = Words.Kids(form: .label, sex: k.sex, grand: k.grand); return (i, i + 1, k) }; continue }
                // «أبناء الشيخ ناصر», «أولاد وبنات ناصر»
                var e = i + 1
                while e < t.count, t[e].isWord, let k2 = Words.kids[t[e].key] ?? Words.kids[String(t[e].key.dropFirst())], k2.form == .construct { e += 1; k.sex = nil }
                return (i, e, k)
            }
            if next?.key == "of" { return (i, i + 2, Words.Kids(form: .construct, sex: k.sex, grand: k.grand)) }
            if k.form == .label, i > 0 {
                if t[i - 1].genitive || ["his", "her", "their", "erkek", "kiz"].contains(t[i - 1].key) { return (i, i + 1, Words.Kids(form: .possessive, sex: k.sex, grand: k.grand)) }
                if ["kiz", "kizlar", "erkek", "erkekler", "kids", "sons"].contains(x.key) { continue }
                k = Words.Kids(form: .possessive, sex: k.sex, grand: k.grand)
            }
            if k.form == .label, ["kiz", "erkek"].contains(x.key) {
                if let n = next, ["cocuklari", "cocuklar", "evlatlari", "kardesler"].contains(n.key) { return (i, i + 2, k) }
                if next != nil { continue }
            }
            return (i, i + 1, k)
        }
        return nil
    }

    mutating func withColon(_ l: [Token], _ r: [Token], _ m: Mark, _ s: String) {
        let w = l.filter(\.isWord), rest = r.contains { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }
        // "2'nin çocukları: …": the second of the list
        if l.count == 3, l[0].isNumber, m.style == .none, ["in", "un", "nin", "nun"].contains(l[1].key), let k = kidsWord(l), k.at == 2, let e = reading.numbers.filter({ $0.value == l[0].text }).keys.max() {
            heading(Mention(name: reading.entries[e].name), r, m, k.kids, explicit: false, told: true, of: e); return
        }
        if w.allSatisfy({ ["soyadi", "soyad", "soyisim", "soyismi"].contains($0.key) }), !w.isEmpty { let n = r.filter(\.isWord).map(\.text).joined(separator: " "); if !n.isEmpty { reading.familyName = n }; return }
        if w.count > 1, w.contains(where: { Words.nameLabel.contains($0.key) }), w.allSatisfy({ Words.nameLabel.contains($0.key) || Words.greatest.contains($0.key) }) { if rest { let first = reading.entries.isEmpty; plain(r, m, s); if first, w.contains(where: { Words.founderLabel.contains($0.key) }) { eldest = eldestHere } }; return }
        if w.count == 1 || (w.count == 2 && l.first?.isWord == true && Words.nameLabel.union(Words.fatherLabel).contains(w[0].key)), let k = w.first?.key {
            if Words.nameLabel.contains(k) { if rest { let first = reading.entries.isEmpty; plain(r, m, s); if first, Words.founderLabel.contains(k) { eldest = eldestHere } }; return }
            if Words.fatherLabel.contains(k), let e = lastListed, reading.entries[e].father == nil, case .person(let p)? = chunks(r).first { let f = reference(p, p.up[...]); reading.entries[e].father = f; return }
        }
        // "Oğlu: Kemal" below "2. Ali"
        if rest, w.count == 1, let k = w.first?.key, k == Words.turkishSon || k == Words.turkishDaughter, lastListed != nil { label(Words.Kids(form: .possessive, sex: k == Words.turkishSon ? .male : .female), r, m, s); return }
        if let k = w.first?.key, Words.wife.contains(k) { skip(s, .wife); return }
        if let k = w.first?.key, Words.mother.contains(k), w.count <= 2 { if case .person(let p)? = chunks(r).first { motherLine(p.name, k) }; return }
        if w.contains(where: { Words.generation.contains($0.key) }), w.count <= 3, kidsWord(l) == nil {
            // «الجيل الثالث: …» says nothing about the fathers
            stack = []; generation = TableReader.generation(w.map(\.key)); if rest { plain(r, m, s) }; return
        }
        if let k = kidsWord(l) {
            let before = strip(Array(l[..<k.at])), after = strip(Array(l[k.end...]))
            switch k.kids.form {
            case .construct:
                let c = chunks(after); guard let p = man(c.last) else { skip(s, .noName); return }
                // «عيال سالم وفهد: …» does not say whose child each one is
                if c.count > 1, case let men = c.compactMap({ x -> Mention? in if case .person(let q) = x { return q }; return nil }), men.count == c.count {
                    _ = enter(m, heading: true, explicit: true); let f = men.map { reference($0, $0.up[...]) }; reading.headings.formUnion(f)
                    let made = r.contains(where: \.isWord) ? list(r, father: nil, sex: k.kids.sex, line: s) : []; reading.either.append(.init(children: made, fathers: f, open: true))
                    if made.isEmpty { push(m, -1, open: true, sex: k.kids.sex); stack[stack.count - 1].either = reading.either.count - 1 }
                    return
                }
                heading(p, r, m, k.kids, explicit: true)
            case .possessive, .label:
                // «فهد عنده سعد وناصر وبنت: نورة», "Ali'nin çocukları Can, Cem ve kızı: Ece": the list began in front of the colon
                var more = r
                if let n = l.lastIndex(where: \.isWord), n >= k.end, l[k.end..<n].contains(where: { $0.isWord && (known($0.key) || conjunction($0) && known(String($0.key.dropFirst()))) }), case let w = l[n].key.first == "و" ? String(l[n].key.dropFirst()) : l[n].key, Words.fill[w] != nil || Words.kids[w] != nil || Words.turkishKid.contains(w) || ArabicRemarks.isTwin(w) {
                    more = Array(l[k.end..<n]) + [Token(kind: .comma, text: ",")] + ((Words.kids[w]?.sex ?? Words.fill[w].flatMap { $0 }) == .female ? [TextReader.word("بنات"), Token(kind: .colon)] : []) + r
                }
                if before.contains(where: \.isWord), let p = man(chunks(before).last) { heading(p, more, m, k.kids, explicit: false, told: before.contains(where: \.genitive)) } else { label(k.kids, more, m, s) }
            }
            return
        }
        // "Nasuh oğlu:" "Nasuh’un kızı:"
        if w.count > 1, let e = l.last(where: \.isWord), [Words.turkishSon, Words.turkishDaughter, "son", "daughter"].contains(e.key), let at = l.lastIndex(where: \.isWord), case .person(let p)? = chunks(Array(l[..<at])).last {
            heading(p, r, m, Words.Kids(form: .possessive, sex: e.key == Words.turkishSon || e.key == "son" ? .male : .female), explicit: true); return
        }
        let c = chunks(l)
        // "Hüseyin: Ali'nin babası"
        if let e = r.lastIndex(where: \.isWord), r[e].key == "babasi", e > 0, r[e - 1].genitive, c.count == 1, case .person(let p)? = c.first { heading(p, Array(r[..<e]), m, Words.Kids(form: .possessive), explicit: false); return }
        // «سالم: متزوج», «سالم: -»: no children were written
        if !rest, r.contains(where: { !$0.isNumber && !$0.isColon }), c.count == 1, case .person(let p)? = c.first {
            if Words.dateFill.contains(p.key) || p.key == "tarih" { skip(s, .notNames); return }
            leaveChild(m); let i = stack.last(where: { $0.indent <= m.indent }).map { m.indent > $0.indent } ?? false
            if !i, let q = p.up.isEmpty ? listedAlready(p.key, [], m, told: false) : nil, case .person(let x)? = chunks(l + r).first { note(x, q); if reading.entries[q].note.isEmpty { reading.entries[q].note = x.note }; return }
            plain(l + r.filter { !$0.isDash }, m, s); return
        }
        guard c.count == 1, case .person(let p)? = c.first else {
            if case .spaced(let u)? = c.first, c.count == 1 { unread(u, nil) } else { skip(s, .notNames) }
            return
        }
        heading(p, r, m, Words.Kids(form: .possessive), explicit: false)
    }

    /// «عيال بومحمد»: the only man who was listed with this by-name.
    private func called(_ p: Mention) -> Int? {
        func plain(_ s: String) -> String { let k = Letters.fold(s).filter { $0 != " " }; return k.hasPrefix("ابو") ? String(k.dropFirst()) : k }
        let k = plain(p.name); guard p.up.isEmpty, k.hasPrefix("بو"), k.count > 4, counts[p.key] == nil, !familyKeys.contains(p.key) else { return nil }
        return reading.entries.filter { !$0.isReference && $0.note.split(separator: "،").contains { plain(String($0)) == k } }.only?.id
    }
    /// «عيال راشد محمد: …»: before a colon there is only one man, راشد son of محمد.
    private func man(_ c: Chunk?) -> Mention? {
        switch c { case .person(let p)?: return p; case .spaced(let u)? where Letters.hasArabic(u[0]): return Mention(name: u[0], up: u.dropFirst().map { Mention(name: $0) }); case .spaced(let u)?: return Mention(name: u.joined(separator: " ")); default: return nil }
    }
    /// A father and his children: on the same line (`r`), or on the lines that follow.
    /// `told`: the line says that it is about somebody's children ("Ali'nin çocukları"), not only «Ali: …».
    @discardableResult mutating func heading(_ p: Mention, _ r: [Token], _ m: Mark, _ k: Words.Kids, explicit: Bool, told: Bool = false, of known: Int? = nil) -> [Int] {
        // «سالم: متزوج» has no children on the lines below
        let inline = lone == line || r.contains { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }
        // «ذرية ناصر بن سعد» and on the next line «ناصر، أبناؤه: …»
        let titled = !explicit && p.up.isEmpty ? stack.last.flatMap { ($0.open || $0.entry == eldest) && $0.kids == nil && $0.entry >= 0 && Letters.key(reading.entries[$0.entry].name) == p.key ? $0.entry : nil } : nil
        // «1- سالم» and below it «عيال سالم: …»: 2- goes on after it. Who is meant is decided below: there may be another سالم.
        let his = m.style == .none && p.up.isEmpty && stack.last.map { !$0.open && $0.style != .none && $0.indent == m.indent && $0.entry >= 0 && Letters.key(reading.entries[$0.entry].name) == p.key } ?? false
        if !explicit, titled == nil, eldest.map({ Letters.key(reading.entries[$0].name) != p.key }) ?? true { eldestFirst(m) } else { eldest = nil }
        if inline { closeEmpty(m, p.key) }
        // «عيال حميد / سالم: / محمد / علي: / فهد»: «علي:» is written like «سالم:», both are sons of حميد
        // «خلفان:» in the first line and «مبارك:» below it: he is the father of them all
        if !explicit, !told, !inline, family.rootID == nil, stack.count == 1, stack[0].open, stack[0].kids == nil, !reading.entries.contains(where: { !$0.isReference }) { stack[0].announced = true }
        let same = !explicit && !told && !inline && !his ? stack.lastIndex { $0.announced && $0.open && (!gap || $0.kids == nil) && $0.indent == m.indent && $0.kids.map { $0.indent == m.indent && $0.style == m.style } ?? true } : nil
        if let i = same { stack.removeSubrange((i + 1)...); stack[i].kids = (m.indent, m.style) }
        let at = his || same != nil ? stack.count - 1 : enter(m, heading: explicit || !inline, explicit: explicit)
        var entry: Int
        // without a mark right below a marked name: inside that name only if the list is written like this, or goes on right after the line
        let under = !his && m.style == .none && at >= 0 && stack[at].style != .none && m.indent <= stack[at].indent, inside = under && !told && !explicit && !follows && (bareBelow || inline && marksGoOn(stack[at]))
        var again = known ?? (titled == nil && p.up.isEmpty && generation == nil && !inside && !wholeWay && (explicit || told || at < 0 || m.indent <= stack[at].indent) ? listedAlready(p.key, r, m, told: told || explicit) : nil)
        // «عيال سعيد / محمد وعنده حمد / حمد وعنده سعيد»: every line below the heading is one of his sons
        if let q = again, !explicit, !told, !under, at >= 0, stack[at].open, stack[at].entry >= 0, case let l = reading.meant[stack[at].entry] ?? stack[at].entry, case let f = reading.entries[q].father, f != l, f != reading.entries[l].father || stack[at].kids != nil { again = nil }
        if under, again == nil, inside { bareBelow = true }
        if again != nil, m.style == .number, let i = stack.lastIndex(where: { $0.entry >= 0 && $0.entry == reading.entries[again!].father }) { stack.removeSubrange((i + 1)...) }
        let f = his || under && !inside || again != nil ? (id: nil, sex: nil, mother: nil) : father(at)
        if let q = titled { entry = q; note(p, q) }
        else if p.up.isEmpty, let x = mentioned.first(where: { Letters.key($0.key) == p.key }), isCousin(p.key, x.path, .mine) { again = nil; entry = add(p, below: nil); namesake[p.key] = (entry, line); reading.others.insert(entry) }
        else if p.up.isEmpty, let q = namesake[p.key], q.line == line { again = nil; entry = q.entry; note(p, entry) }
        else if let q = again { entry = store(p, father: nil, reference: true); reading.meant[entry] = q }
        else if let q = called(p) { entry = q; note(p, q) }
        else if !explicit, let q = f.id, p.up.isEmpty, let same = named["\(q)|\(p.key)"] { entry = same; note(p, same) }
        else if !explicit, let q = f.id, p.up.first.map({ $0.key == Letters.key(reading.entries[q].name) }) ?? true, stack[at].plainKids == 0 || m.indent > stack[at].indent || m.style != .none || counts[p.key] == nil && !gap && !told && goesOn(stack[at], p, inline) || lone == line && !reading.entries.contains(where: { Letters.key($0.name) == p.key }) {
            let o = brotherOrSon(at); entry = add(p, below: o == nil ? q : nil, sex: f.sex, mother: f.mother); stack[at].namedKids += 1; if let o = o, reading.entries[entry].father == nil { leaveOpen([entry], q, o) }
        } else if cousins != nil, p.up.isEmpty, !told, at >= 0, stack[at].open, stack[at].entry == -1, !reading.entries.contains(where: { Letters.key($0.name) == p.key }) {
            // «عيال عمي» and «خالد وعياله: …» below it: whoever is called خالد further down is somebody else
            entry = add(p, below: nil); reading.others.insert(entry); peer([entry], m)
        } else { entry = p.up.isEmpty ? kinEntry(p.key) ?? (lone == line && !reading.entries.contains { Letters.key($0.name) == p.key } ? add(p, below: nil) : reference(p, [])) : reference(p, p.up[...]); if !explicit, f.id == nil, p.up.isEmpty { peer([entry], m) } }
        if explicit { list += 1; generation = nil }
        if namesake[p.key]?.entry != entry { reading.headings.insert(entry) }
        if outer.map({ named["\($0)|\(p.key)"] == nil }) ?? true { outer = entry }
        let elder = k.grand ? entry : nil; if k.grand { entry = -1 }
        push(m, entry, open: !inline, sex: inline ? nil : k.sex, elder: elder)
        if !inline { stack[stack.count - 1].announced = explicit || told; stack[stack.count - 1].colon = current.contains(":"); return [] }
        let counted = !order.isEmpty, made = list(r, father: entry < 0 ? nil : entry, sex: k.sex, mother: wife, line: ""); grandchildren(made, of: elder)
        // «عيال سالم: محمد» and علي on the next line
        if explicit, !counted, entry >= 0 { let last = r.last { !$0.isNumber }; var comma = false; if case .comma? = last?.kind { comma = true }; trail = (entry, m.indent, line, made.count == 1 || comma) }
        return made
    }
    /// "Ali'nin çocukları:" below the list in which Ali stands: that Ali, not one of the same name above him or in the tree. Nil: not listed there, or somebody else of his name was listed as well.
    private func listedAlready(_ k: String, _ r: [Token], _ m: Mark, told: Bool) -> Int? {
        guard counts[k] != nil, let all = byKey[k] else { return nil }
        var x = lastListed, found: Int?
        while let e = x, found == nil {
            if let f = reading.entries[e].father { if let q = named["\(f)|\(k)"] ?? reading.meant[f].flatMap({ named["\($0)|\(k)"] }), !reading.entries[q].isReference { found = q }; x = reading.meant[f] ?? f }
            else { if let n = reading.peers[e] { found = all.filter { reading.peers[$0] == n }.only }; x = nil }
        }
        guard let q = found, m.style != .number || told || reading.numbers[q] == m.path.map(String.init).joined(separator: ".") else { return nil }
        var up: Set<Int> = [q], a = reading.entries[q].father.map { reading.meant[$0] ?? $0 }; while let f = a { up.insert(f); a = reading.entries[f].father.map { reading.meant[$0] ?? $0 } }
        let others = Set(all.map { reading.meant[$0] ?? $0 }).filter { $0 != q && (!reading.entries[$0].isReference || reading.headings.contains($0)) }
        guard others.allSatisfy(up.contains) else { return nil }
        // the list of the older one once more
        let names = Set((r.contains(where: \.isWord) ? pieces(strip(r)) : below.map { [tokenizer.tokens(Mark($0).rest)] } ?? []).map { Letters.key($0.filter(\.isWord).map(\.text).joined(separator: " ")) })
        for o in others { let kids = names.filter { named["\(o)|\($0)"] != nil }.count; if kids > 1 || kids == 1 && !r.contains(where: \.isWord) { return nil } }
        return q
    }
    /// "Ali → Veli → Can": every line begins with the oldest man.
    var wholeWay = false
    /// The second sentence of a line and those behind it.
    private var follows = false
    /// Names without a mark stand below the marked ones: «1. Ali / Can / 2. Veli / Efe».
    private var bareBelow = false
    /// The next line goes on with the list this man stands in.
    private func marksGoOn(_ l: Level) -> Bool { guard let b = below.map({ Mark($0) }), b.indent == l.indent, b.style == l.style else { return false }; return l.style != .number || b.path == [l.last + 1] }
    /// «ناصر عنده سعيد» after «عيال سعيد / سيف»: one more son. Behind «سعيد: / سيف» a line «ناصر: …» may as well begin with somebody else.
    private func goesOn(_ l: Level, _ p: Mention, _ inline: Bool) -> Bool {
        let colon = current.contains(":"); if colon, !p.key.split(separator: " ").contains(where: { known(String($0)) }) { return false }
        return l.announced || l.label || l.colon && !colon && inline
    }
    /// «عيال حميد / سالم: / علي: حمد»: nothing was written behind سالم, so علي is the next son of حميد.
    private mutating func closeEmpty(_ m: Mark, _ key: String) {
        let n = stack.count - 1; guard n >= 0, stack[n].open, !stack[n].label, stack[n].kids == nil, stack[n].entry >= 0, stack[n].indent == m.indent, stack[n].style == m.style else { return }
        // «عيال حميد: سالم وعلي / سالم: / علي: حمد»
        let q = reading.meant[stack[n].entry] ?? stack[n].entry; if let f = reading.entries[q].father, named["\(f)|\(key)"] != nil { stack[n].open = false; return }
        guard n > 0, reading.entries[stack[n].entry].father != nil else { return }
        if let k = stack[n - 1].kids, k.indent == m.indent, k.style == m.style, father(n - 1).id != nil { stack[n].open = false }
    }
    /// «الجد: مبارك» in the first line: the names below him at the same margin are his children.
    var eldest: Int?
    private var eldestHere: Int? { stack.count == 1 && reading.entries.filter({ !$0.isReference }).count == 1 ? stack[0].entry : nil }
    private mutating func eldestFirst(_ m: Mark) { if let e = eldest, let t = stack.last, t.entry == e, t.indent == m.indent, t.style == m.style { stack[stack.count - 1].open = true }; eldest = nil }
    /// «• راشد / - علي»: علي may be a son of راشد or his brother. Gives back the father of both.
    private func brotherOrSon(_ at: Int) -> Int? { doubtful && at > 0 ? father(at - 1).id : nil }
    private mutating func leaveOpen(_ e: [Int], _ f: Int, _ outer: Int) {
        let e = e.filter { reading.entries[$0].father == nil }; if e.isEmpty { return }
        if reading.either.last?.fathers == [f, outer] { reading.either[reading.either.count - 1].children += e } else { reading.either.append(.init(children: e, fathers: [f, outer], open: true)) }
    }
    /// "Salih'in torunları Hakan ve Dilek", and further down "Nuri'nin oğlu Hakan": the list itself tells the father.
    private mutating func toldGrandchildren() {
        let l = reading.entries, key = l.contains { $0.grandfather != nil } ? l.map { Letters.key($0.name) } : []
        for e in key.indices where l[e].father == nil && !l[e].isReference {
            guard let g = l[e].grandfather, g >= 0 else { continue }
            func isSon(_ f: Int) -> Bool { l[f].father.map { key[$0] == key[g] } ?? (l[f].isReference && l.indices.contains { key[$0] == key[f] && l[$0].father.map { key[$0] == key[g] } ?? false }) }
            guard let x = l.indices.filter({ $0 != e && key[$0] == key[e] && !l[$0].isReference && l[$0].father.map(isSon) ?? false }).only else { continue }
            reading.entries[e].isReference = true; reading.entries[e].father = l[x].father; reading.entries[e].grandfather = nil
        }
    }
    private mutating func grandchildren(_ made: [Int], of elder: Int?) { if let g = elder { for e in made where reading.entries[e].father == nil { reading.entries[e].grandfather = g } } }
    mutating func peer(_ e: [Int], _ m: Mark) {
        guard m.style != .none, m.path.count < 2 else { return }
        if m.path == [1], !allOnes { list += 1 }
        for x in e { reading.peers[x] = list }
    }
    mutating func brothers(_ e: [Int]) { let e = e.filter { reading.entries[$0].father == nil }; if e.count > 1 { list += 1; for x in e { reading.peers[x] = list } } }
    mutating func note(_ p: Mention, _ e: Int) { if p.dead || p.death != nil { reading.entries[e].passedAway = true }; reading.entries[e].birth = reading.entries[e].birth ?? p.birth; reading.entries[e].death = reading.entries[e].death ?? p.death }

    /// «البنات: نورة، سارة», «وله راشد وخالد»: children of the person the lines before were about.
    mutating func label(_ k: Words.Kids, _ r: [Token], _ m: Mark, _ s: String) {
        leaveChild(m); defer { eldest = nil }
        // «أولاده من نورة: …» and then «أولاده من سارة: …» as well
        if let i = stack.lastIndex(where: { $0.label && $0.indent == m.indent && ($0.sex != k.sex || fromHer && $0.mother != nil && $0.mother != wife) }), m.indent <= stack.last!.indent { stack.removeSubrange((i + 1)...); let e = stack[i].entry; stack.removeLast(); subject(e, k, r, m, s); return }
        // «البنات: …» after «راشد، أولاده: …»: his daughters, or those of the man whose sons were listed before?
        if k.form == .label, stack.count == 1, !stack[0].open, !stack[0].alone, let e = stack.last?.entry, e >= 0, let o = outer, o != e, named["\(o)|\(Letters.key(reading.entries[e].name))"] != nil {
            reading.either.append(.init(children: r.contains(where: \.isWord) ? list(r, father: nil, sex: k.sex, line: s) : [], fathers: [e, o]))
            if !r.contains(where: \.isWord) { push(m, -1, open: true, label: true, sex: k.sex); stack[stack.count - 1].either = reading.either.count - 1 }
            return
        }
        // «وعنده بنتان» right below «راشد» and «خالد»: خالد, or the father of both?
        let n = stack.count - 1, girls = k.form == .label && k.sex == .female && Letters.hasArabic(s)
        if n > 0, k.form == .possessive || girls && !(father(n - 1).id.map { labelled[$0]?.contains(stack[n].entry) ?? false } ?? true), m.style == .none, stack[n].style == .none, !stack[n].open, !stack[n].alone, stack[n].indent == m.indent, stack[n].entry >= 0, let f = father(n - 1).id, stack[n - 1].open {
            labelled[f, default: []].insert(stack[n].entry)
            if stack[n - 1].plainKids > (girls ? 0 : 1), reading.entries[stack[n].entry].father == f {
                reading.either.append(.init(children: [], fathers: [stack[n].entry, f], girls: girls))
                if r.contains(where: \.isWord) { reading.either[reading.either.count - 1].children = list(r, father: nil, sex: k.sex, line: s) }
                else { push(m, -1, open: true, label: true, sex: k.sex); stack[stack.count - 1].either = reading.either.count - 1 }
                return
            }
        }
        // «- سالم / - فهد / الأولاد: محمد»: فهد just above, or the father of both? See `finish`.
        if n > 0, m.style == .none, stack[n].style != .none, !stack[n].open, !stack[n].alone, m.indent <= stack[n].indent, stack[n].entry >= 0, let f = father(n - 1).id, reading.entries[stack[n].entry].father == f, !k.grand {
            labelled[f, default: []].insert(stack[n].entry)
            if stack[n - 1].plainKids + stack[n - 1].namedKids > 1 {
                stack[n - 1].mark = reading.either.count
                reading.either.append(.init(children: [], fathers: [stack[n].entry, f], girls: k.form == .label && k.sex == .female, marked: true))
                if r.contains(where: \.isWord) { reading.either[reading.either.count - 1].children = list(r, father: nil, sex: k.sex, line: s) }
                else { push(m, -1, open: true, label: true, sex: k.sex); stack[stack.count - 1].either = reading.either.count - 1 }
                return
            }
        }
        guard let e = stack.last?.entry else {
            if r.contains(where: \.isWord) { let made = list(r, father: nil, sex: k.sex, line: s); brothers(made); grandchildren(made, of: k.grand ? -1 : nil) } else { push(m, -1, open: true, label: true, sex: k.sex, elder: k.grand ? -1 : nil) }; return
        }
        subject(e, k, r, m, s)
    }
    private mutating func subject(_ e: Int, _ k: Words.Kids, _ r: [Token], _ m: Mark, _ s: String) {
        if r.contains(where: { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }) {
            let made = list(r, father: e < 0 || k.grand ? nil : e, sex: k.sex, mother: wife ?? stack.last?.mother, line: s); grandchildren(made, of: k.grand ? e : nil)
            // "Oğlu: Ali" and further in "Çocukları: Can, Cem": Ali's
            if let c = made.only, e >= 0, !k.grand { stack.append(Level(indent: m.indent, style: m.style, last: 0, path: [], entry: c, child: true)) }
        }
        else { push(m, k.grand ? -1 : e, open: true, label: true, sex: k.sex, elder: k.grand ? e : nil) }
    }
    /// Children of a list who have a line «وله: …» of their own.
    private var labelled: [Int: Set<Int>] = [:]
    /// The father of the last list that was not about one of his own children.
    private var outer: Int?
    private mutating func motherLine(_ name: String, _ key: String) {
        if ["امهم", "امهن", "والدتهم", "anneleri"].contains(key), !stack.isEmpty { let i = stack.lastIndex(where: \.open) ?? stack.count - 1; stack[i].mother = name } else if let e = lastListed { reading.entries[e].mother = name }
    }

    mutating func plain(_ t: [Token], _ m: Mark, _ s: String) {
        if let f = t.first(where: \.isWord), Words.wife.contains(f.key) { skip(s, .wife); return }
        if t.contains(where: { Words.generation.contains($0.key) }), t.filter(\.isWord).count <= 3, !t.contains(where: \.isSeparator) { stack = []; generation = TableReader.generation(t.map(\.key)); if generation == nil { skip(s, .notNames) }; return }
        if t.contains(where: \.isArrow) { arrows(t, m, s); return }
        if let k = kidsWord(t) {
            let before = strip(Array(t[..<k.at])), after = strip(Array(t[k.end...]))
            switch k.kids.form {
            case .construct:
                if before.contains(where: \.isWord) {
                    // «سعد وفهد أبناء راشد بن ناصر»
                    guard case .person(let p)? = chunks(after).first, chunks(after).count == 1 else { skip(s, .notNames); return }
                    _ = enter(m); let e = reference(p, p.up[...]); push(m, e); list(before, father: e, sex: k.kids.sex, line: s); return
                }
                let c = chunks(after)
                if c.count == 1, case .person(let p) = c[0] { heading(p, [], m, k.kids, explicit: true); return }
                // «أبناء ناصر راشد وخالد وسعد»: the first name is the father
                if c.count > 1, case .spaced(let u) = c[0], u.count == 2 {
                    let cut = firstName(after); heading(Mention(name: u[0]), Array(after[cut...]), m, k.kids, explicit: true); return
                }
                if c.count > 1, case .person(let p) = c[0], after.contains(where: \.isSeparator) { let cut = after.firstIndex(where: \.isSeparator)!; heading(p, Array(after[(cut + 1)...]), m, k.kids, explicit: true); return }
                // «عيال محمد سالم راشد» above a list of names
                if case .spaced(let u)? = c.first, c.count == 1 {
                    switch spaced {
                    case .lineage: heading(man(c[0])!, [], m, k.kids, explicit: true)
                    case .oneName: heading(Mention(name: u.joined(separator: " ")), [], m, k.kids, explicit: true)
                    case .siblings: heading(Mention(name: u[0]), Array(after[firstName(after)...]).flatMap { [$0, Token(kind: .comma)] }, m, k.kids, explicit: true)
                    case .ask: unread(u, nil); _ = enter(m, heading: true, explicit: true); push(m, -1, open: true); stack[stack.count - 1].waits = true
                    }
                } else { skip(s, .notNames) }
                return
            case .possessive, .label:
                if before.contains(where: \.isWord) {
                    let c = chunks(before)
                    if c.count > 1, case .person(let p)? = c.last, let cut = before.lastIndex(where: \.isSeparator), !after.contains(where: \.isWord) { _ = enter(m); let e = reference(p, p.up[...]); push(m, e); list(Array(before[..<cut]), father: e, sex: k.kids.sex, line: s); return }
                    guard let p = Letters.hasArabic(s) ? { if case .person(let p)? = c.last { return p }; return nil }() : man(c.last), c.count == 1 else { skip(s, .notNames); return }
                    heading(p, after, m, k.kids, explicit: false, told: before.contains(where: \.genitive))
                } else { label(k.kids, after, m, s) }
                return
            }
        }
        // "Hüseyin (eşi: Fatma, çocukları: Kemal, Orhan)"
        if let g = t.firstIndex(where: { if case .group = $0.kind { return true }; return false }), g > 0, !t.contains(where: \.isSeparator), !t[(g + 1)...].contains(where: \.isWord), case .group(let inner) = t[g].kind, let x = inBrackets(inner), case let c = chunks(Array(t[..<g])), c.count == 1, case .person(let p) = c[0] {
            if let w = x.wife { skip(w, .wife); wife = w }
            heading(p, x.names, m, Words.Kids(form: .possessive, sex: x.sex), explicit: false); return
        }
        // «ناصر (راشد، خالد)» and «ناصر - راشد، خالد»
        if let g = t.firstIndex(where: { if case .group(let x) = $0.kind { return x.contains(where: \.isSeparator) && chunks(x).filter({ if case .person = $0 { return true } else { return false } }).count > 1 }; return false }), case .group(let inner) = t[g].kind, !t.contains(where: \.isSeparator), case .person(let p)? = chunks(Array(t[..<g])).first {
            heading(p, inner, m, Words.Kids(form: .possessive), explicit: false); return
        }
        if let d = t.firstIndex(where: \.isDash), t.filter(\.isDash).count == 1, d > 0, t[..<d].allSatisfy({ !$0.isSeparator }), t[(d + 1)...].contains(where: { if case .comma = $0.kind { return true }; return $0.isWord && conjunction($0) }), case let c = chunks(Array(t[..<d])), c.count == 1, case .person(let p) = c[0], t[(d + 1)...].contains(where: \.isWord) {
            heading(p, Array(t[(d + 1)...]), m, Words.Kids(form: .possessive), explicit: false); return
        }
        // names at this level of the outline
        let c = chunks(t)
        if c.isEmpty { return }
        if c.count == 1 {
            switch c[0] {
            case .wife: skip(s, .wife); return
            case .mother(let n): motherLine(n, t.first(where: \.isWord)?.key ?? ""); return
            case .prose, .nothing: if t.contains(where: \.isWord) { skip(s, .notNames) }; return
            case .sibling(let p): let f = lastListed.flatMap { reading.entries[$0].father }; add(p, below: f); return
            default: break
            }
        }
        // "Dedem Ali / Ali oğlu Veli": the father is written
        if c.count == 1, case .person(let p) = c[0], !p.up.isEmpty { eldest = nil }
        eldestFirst(m)
        if c.count == 1, case .person(let p) = c[0], let q = toldAgain(p, m) { note(p, q); if reading.entries[q].note.isEmpty { reading.entries[q].note = p.note }; push(m, q); stack[stack.count - 1].alone = true; return }
        brotherOf = m.style == .none ? nil : stack.last { $0.indent == m.indent && $0.style == m.style && $0.entry >= 0 }.flatMap { reading.entries[$0.entry].father }; defer { brotherOf = nil }
        let at = enter(m), under = m.style == .none && at >= 0 && stack[at].style != .none && m.indent <= stack[at].indent
        // «1- محمد / 2- سعيد / سعيد / 1- حمد»: the name once more, and a new list begins below it
        if under, !bareBelow, c.count == 1, case .person(let p) = c[0], p.up.isEmpty, !marksGoOn(stack[at]) || stack[at].style != .number, let b = below.map({ Mark($0) }), b.style != .none, let q = listedAlready(p.key, [], m, told: true) {
            note(p, q); if reading.entries[q].note.isEmpty { reading.entries[q].note = p.note }; reading.headings.insert(q); push(m, q, open: true); return
        }
        if under { bareBelow = true }
        let f = father(at)
        if at >= 0, stack[at].waits { for x in c { if case .person(let p) = x { reading.unread.append(ImportEntry(id: 1_000_000 + reading.unread.count, name: p.name, line: line)) } }; push(m, -1); return }
        // «فهد توفي 1420», "Ali 1935 doğumlu" after the list in which he stands: only something about him
        if f.id == nil, m.style == .none, at < 0 || !stack[at].open, generation == nil, c.count == 1, case .person(let p) = c[0], let q = spokenOf(p, m) {
            note(p, q); if reading.entries[q].note.isEmpty { reading.entries[q].note = p.note }; if let h = trail, line == h.line + 1 { trail!.line = line }; push(m, q); return
        }
        if f.id == nil, m.style == .none, at < 0 || !stack[at].open, generation == nil, listGoesOn(t, c, m) { return }
        if unsure, let x = f.id { let made = list(t, father: nil, sex: f.sex, line: s, alone: true); leaveOpen(made, x, x); push(m, -1); return }
        let outer = brotherOrSon(at), made = list(t, father: outer == nil ? f.id : nil, sex: f.sex, mother: f.mother, line: s, alone: true)
        if let o = outer { leaveOpen(made, f.id!, o); push(m, made.count == 1 ? made[0] : -1); return }
        if at >= 0 { stack[at].plainKids += made.count }
        if at >= 0, let x = stack[at].either { reading.either[x].children += made }
        else if f.id == nil, m.style == .none, made.count > 1 { brothers(made) }
        else if f.id == nil { peer(made.filter { reading.entries[$0].father == nil }, m) }
        if at >= 0 { grandchildren(made, of: stack[at].elder) }
        push(m, made.count == 1 ? made[0] : -1); if wife != nil, made.count == 1 { stack[stack.count - 1].mother = wife }
    }
    /// «سعد / عياله: / فهد / وليد / فهد / عياله: …», «١- فهد / ٢- وليد» and after an empty line «١- فهد» once more: the man of the list above, whose children come now. Leaves the list.
    private mutating func toldAgain(_ p: Mention, _ m: Mark) -> Int? {
        guard p.up.isEmpty, generation == nil, sons.line != line else { return nil }
        if m.style == .none {
            guard next == .label, let i = stack.lastIndex(where: { $0.open && $0.indent == m.indent && $0.kids?.style == Mark.Style.none }), stack[i].plainKids > 0, stack[i].entry >= 0 else { return nil }
            var a: Int? = stack[i].entry; while let f = a { if let q = named["\(f)|\(p.key)"], q != stack[i].entry { stack.removeSubrange(i...); return q }; a = reading.entries[f].father }
            return nil
        }
        // «١ فهد / له: … / ٢ وليد / له: …» goes on like the list above
        if let a = retold, m.path == [a.last + 1], next == .label, let q = named["\(a.father)|\(p.key)"], q != a.entry, let i = stack.lastIndex(where: { $0.entry == a.father }) { stack.removeSubrange((i + 1)...); retold = (a.father, a.last + 1, q); return q }
        guard m.path == [1], !allOnes, gap || next == .label, let n = stack.last, n.style == .number, n.indent == m.indent, n.entry >= 0, let f = reading.entries[n.entry].father, let q = named["\(f)|\(p.key)"], let i = stack.lastIndex(where: { $0.entry == f }), q != n.entry else { return nil }
        stack.removeSubrange((i + 1)...); retold = (f, 1, q); return q
    }
    private var retold: (father: Int, last: Int, entry: Int)?
    /// The listed man a line with a name and only a date or a remark speaks about.
    private func spokenOf(_ p: Mention, _ m: Mark) -> Int? {
        guard p.up.isEmpty, p.dead || p.birth != nil || p.death != nil || !p.note.isEmpty, let q = listedAlready(p.key, [], m, told: true) else { return nil }
        // «محمد (سالم)»: that is no remark
        if Letters.words(p.note).contains(where: known) { return nil }
        let e = reading.entries[q]; if e.father == nil || p.birth != nil && e.birth != nil || p.death != nil && e.death != nil { return nil }
        return q
    }
    /// The heading «عيال سالم: محمد» above bare names: the last one of its kind, its line, and whether it asks for more names.
    private var trail: (entry: Int, indent: Int, line: Int, more: Bool)?
    /// A name on a line of its own that nobody was announced for.
    private mutating func listGoesOn(_ t: [Token], _ c: [Chunk], _ m: Mark) -> Bool {
        // «سالم» and below him «الأولاد: …»: he is spoken of, not listed
        if c.count == 1, next == .label, sons.line != line, case .person(let p) = c[0] { let e = reference(p, p.up[...]); reading.headings.insert(e); note(p, e); if reading.entries[e].note.isEmpty { reading.entries[e].note = p.note }; push(m, e); stack[stack.count - 1].alone = true; if wife != nil { stack[stack.count - 1].mother = wife }; return true }
        guard let h = trail, h.indent == m.indent, !gap, line == h.line + 1 else { return false }
        // «سالم» after «عيال راشد: سالم وفهد» is the same سالم, his children follow
        if c.count == 1, case .person(let p) = c[0], p.up.isEmpty, let e = named["\(h.entry)|\(p.key)"] { note(p, e); if reading.entries[e].note.isEmpty { reading.entries[e].note = p.note }; trail!.line = line; push(m, e); return true }
        guard c.allSatisfy({ if case .person(let p) = $0 { return p.up.isEmpty }; return false }) else { return false }
        let and = t.first(where: \.isWord).map { $0.key.first == "و" && conjunction($0) } ?? false
        let made = list(t, father: h.more || and ? h.entry : nil, line: "", alone: true); if !(h.more || and) { leaveOpen(made, h.entry, h.entry) }
        trail!.line = line; push(m, made.count == 1 ? made[0] : -1); return true
    }
    /// Words such as "are", "from", numbers and signs at the edges.
    func strip(_ t: [Token]) -> [Token] {
        var a = t[...]
        while let f = a.first, f.isSeparator || f.isColon || f.isNumber || (f.isWord && (Words.fill[f.key] != nil || ["and", "ve"].contains(f.key))) { a.removeFirst() }
        while let l = a.last, l.isSeparator || l.isColon || l.isNumber || (l.isWord && (["ve", "and", "و", "his", "her", "de", "da", "ait"].contains(l.key) || Words.trailing.contains(l.key))) { a.removeLast() }
        return Array(a)
    }
    /// Index behind the first name of a chunk.
    private func firstName(_ t: [Token]) -> Int { let w = t.indices.filter { t[$0].isWord }; let u = units(w.map { t[$0] }); return w[min(u[0].count, w.count - 1)] }

    mutating func unread(_ u: [String], _ father: Int?) {
        reading.spacedLines.append(line); if reading.spacedExample.isEmpty { reading.spacedExample = u.joined(separator: " ") }
        reading.unread.append(ImportEntry(id: 1_000_000 + reading.unread.count, name: u.joined(separator: " "), father: father, line: line))
    }

    /// Reads a list of names and puts them below one father. Labels inside the list («البنات: …») set the sex.
    @discardableResult mutating func list(_ t0: [Token], father: Int?, sex: Sex? = nil, mother: String? = nil, line s: String, alone: Bool = false) -> [Int] {
        var made: [Int] = [], sex = sex, part: [Token] = [], t = strip(t0)
        if let f = t0.first(where: \.isWord), let x = Words.fill[f.key], let g = x { sex = g }
        func isLabel(_ i: Int) -> Words.Kids? {
            guard t[i].isWord, let k = Words.kids[t[i].key] ?? (t[i].key.first == "و" ? Words.kids[String(t[i].key.dropFirst())] : nil), !k.grand else { return nil }
            if k.form == .construct || ["له", "لها", "وله", "ولها", "kiz", "erkek"].contains(t[i].key) { return i + 1 < t.count && t[i + 1].isColon ? k : nil }
            return k
        }
        func flush(_ r: inout TextReader) {
            defer { part = [] }
            let c = r.chunks(part), firm = father != nil && c.count == 1 && !alone          // «أبناء ناصر: راشد خالد سعد» can only be brothers
            for x in c {
                switch x {
                case .person(let p) where firm && r.twoNames(p) != nil || father != nil && !alone && c.count > 1 && r.areTwo(p, c, part):
                    let n = r.twoNames(p, several: !firm)!
                    if n.sure || r.spaced == .siblings { for x in n.names { made.append(r.add(Mention(name: x), below: father, sex: sex, mother: mother)) } }
                    else if r.spaced == .ask { r.unread(n.names, father) } else { made.append(r.add(p, below: father, sex: sex, mother: mother)) }
                case .person(let p): made.append(r.add(p, below: father, sex: sex, mother: mother))
                case .sibling(let p): made.append(r.add(p, below: made.last.flatMap { r.reading.entries[$0].father } ?? father, sex: p.sex, mother: mother))
                case .spaced(let u) where (alone || !firm && u.count == 2) && father.map({ Letters.key(r.reading.entries[$0].name) == Letters.key(u[1]) }) ?? false:
                    made.append(r.add(Mention(name: u[0]), below: father, sex: sex, mother: mother))          // «سعد راشد ناصر» below راشد
                case .spaced(let u) where alone && !Letters.hasArabic(u[0]):
                    made.append(r.add(Mention(name: u.joined(separator: " ")), below: father, sex: sex, mother: mother))          // a name with surnames
                case .spaced(let u):
                    switch r.spaced {
                    case .siblings: for n in u { made.append(r.add(Mention(name: n), below: father, sex: sex, mother: mother)) }
                    case .oneName: made.append(r.add(Mention(name: u.joined(separator: " ")), below: father, sex: sex, mother: mother))
                    case .lineage where !firm: made.append(r.add(Mention(name: u[0], up: u.dropFirst().map { Mention(name: $0) }), below: father, sex: sex, mother: mother))
                    case .ask where !firm: r.unread(u, father)
                    default: for n in u { made.append(r.add(Mention(name: n), below: father, sex: sex, mother: mother)) }
                    }
                case .mother(let n): if let e = made.last { r.reading.entries[e].mother = n }
                case .wife: r.skip(s.isEmpty ? part.map(\.text).joined(separator: " ") : s, .wife)
                case .prose: r.skip(s.isEmpty || !made.isEmpty ? part.map(\.text).joined(separator: " ") : s, .notNames)
                case .nothing: break
                }
            }
            // «رحمهم الله» behind the list
            for x in part { if case .dead(let scope, _) = x.kind, scope != .one { for e in scope == .all ? made[...] : made.suffix(2) { r.reading.entries[e].passedAway = true } } }
        }
        t.removeAll { $0.isArrow }
        var i = 0, named = false
        /// Behind the last comma: the man whose own children may follow.
        func lastWords() -> [Token] { let c = part.lastIndex { $0.isSeparator || $0.isColon }.map { $0 + 1 } ?? 0; return Array(part[c...]) }
        while i < t.count {
            // «سالم (عياله محمد وعلي)، فهد», "Hüseyin (eşi: Fatma, çocukları: Kemal, Orhan), Ali"
            if case .group(let g) = t[i].kind, lastWords().contains(where: \.isWord), let x = inBrackets(g) {
                flush(&self); if let e = made.last { if let w = x.wife { skip(w, .wife) }; list(x.names, father: e, sex: x.sex, mother: x.wife, line: s) }
                i += 1; continue
            }
            // «سالم وعياله محمد وعلي، فهد»: inside the list begins the list of the last one
            let near = lastWords().contains(where: \.isWord)
            if !named, let k = hisOwn(t, i, after: near ? lastWords() : father == nil ? [] : part) {
                flush(&self); i += 1; while i < t.count, t[i].isColon || t[i].isNumber || t[i].isDash || Words.fill[t[i].key].map({ $0 == nil }) ?? false { i += 1 }
                let end = t[i...].firstIndex { if case .comma = $0.kind { return true }; return false } ?? t.count, his = Array(t[i..<end])
                guard let e = made.last, his.contains(where: \.isWord) else { sex = k.sex; continue }
                // «سالم توفي، عياله محمد وعلي، فهد»: behind a comma it may be the list of his father
                if !near, let f = father, made.count > 0 {
                    let few = chunks(his).count > 1, stop = few ? end : (i..<t.count).first { isLabel($0) != nil } ?? t.count, r = list(Array(t[i..<stop]), father: nil, sex: k.sex, line: s)
                    reading.either.append(.init(children: r.filter { reading.entries[$0].father == nil }, fathers: [e, f], open: true)); made += r; i = stop; continue
                }
                let own = list(his, father: e, sex: k.sex, line: s); i = end
                // «سالم وعياله محمد، علي، فهد»: how far his list goes nobody can tell
                if own.count == 1, end < t.count, let f = father {
                    let stop = (end + 1..<max(end + 1, t.count)).first { isLabel($0) != nil || hisOwn(t, $0, after: [t[$0]]) != nil } ?? t.count, rest = Array(t[end..<stop])
                    if rest.contains(where: \.isWord) { let r = list(rest, father: nil, line: s); reading.either.append(.init(children: r.filter { reading.entries[$0].father == nil }, fathers: [e, f], open: true)); made += r; i = stop }
                }
                continue
            }
            if ["من", "ومن"].contains(t[i].key), i + 1 < t.count, isLabel(i + 1) != nil { i += 1; continue }
            // «ولد اسمه زايد وبنت اسمها ميرة»
            if t[i].isWord, i + 2 < t.count, let g = ["وبنت": Sex.female, "وولد": .male, "وابن": .male, "وابنه": .female, "بنت": .female][t[i].key], t[i + 1].isColon || Words.isNamed.contains(t[i + 1].key) || ["اسماها", "واحده", "واحد", "هو", "هي"].contains(t[i + 1].key) { flush(&self); sex = g; i += 2; continue }
            if let k = isLabel(i) { flush(&self); named = true; sex = k.sex; i += 1; while i < t.count, t[i].isColon || t[i].isNumber || t[i].isDash || Words.fill[t[i].key].map({ $0 == nil }) ?? false { i += 1 }; continue }
            if !t[i].isColon { part.append(t[i]) } else { part.append(Token(kind: .comma)) }
            i += 1
        }
        flush(&self)
        // «ولدين وبنت محمد وعلي وضبية»
        if order.count == made.count, zip(order, made).allSatisfy({ $0 == .female || !KnownNames.isFemale(Letters.key(reading.entries[$1].name)) }) { for (g, e) in zip(order, made) where reading.entries[e].sex == nil { reading.entries[e].sex = g } }
        order = []
        return made
    }

    /// The word that says that the children of the man before it follow: «وعياله», «وله», «توفي وعنده», "ve çocukları". Daughters after a list of sons are their father's.
    private func hisOwn(_ t: [Token], _ i: Int, after w: [Token]) -> Words.Kids? {
        guard t[i].isWord, w.contains(where: \.isWord), i + 1 < t.count, t[(i + 1)...].contains(where: \.isWord) else { return nil }
        let k = t[i].key; guard let x = Words.kids[k] ?? (k.first == "و" ? Words.kids[String(k.dropFirst())] : nil), x.form == .possessive, !x.grand, x.sex != .female else { return nil }
        // «وعنده بنتان نورة وحصة» after sons
        if let n = t[(i + 1)...].first(where: \.isWord), let g = Words.fill[n.key], g == .female { return nil }
        return x
    }
    /// Children in brackets behind a name. Other remarks stay remarks: "(Bursa, Ankara)".
    func inBrackets(_ g: [Token]) -> (names: [Token], sex: Sex?, wife: String?)? {
        if let i = g.firstIndex(where: { $0.isWord && (Words.kids[$0.key] ?? ($0.key.first == "و" ? Words.kids[String($0.key.dropFirst())] : nil)).map { !$0.grand } ?? false }) {
            let k = Words.kids[g[i].key] ?? Words.kids[String(g[i].key.dropFirst())]!, names = strip(Array(g[(i + 1)...])); guard names.contains(where: \.isWord) else { return nil }
            var wife: String?; if let j = g[..<i].firstIndex(where: { $0.isWord && Words.wife.contains($0.key) }) { let w = g[(j + 1)..<i].filter(\.isWord).map(\.text); if !w.isEmpty { wife = w.joined(separator: " ") } }
            return (names, k.sex, wife)
        }
        let c = chunks(g); guard c.count > 1 || c.count == 1 && bracketLists, c.allSatisfy({ if case .person(let p) = $0 { return p.up.isEmpty && p.note.isEmpty && p.key.split(separator: " ").allSatisfy { known(String($0)) } }; return false }) else { return nil }
        return (g, nil, nil)
    }

    // MARK: 5. names between separators
    /// Is this word "and", or a name behind the letter و?
    func conjunction(_ x: Token) -> Bool {
        if Words.conj.contains(x.key) { return true }
        if Words.fill[x.key] != nil || ["ولدي", "ولده", "ولدها", "والده", "والدته", "وحده"].contains(x.key) { return false }
        guard x.key.first == "و", x.key.count > 2, !KnownNames.waw.contains(x.key), !familyKeys.contains(x.key) else { return false }
        let rest = String(x.key.dropFirst())
        return known(rest) || rest.count > 2 && !KnownNames.isKnown(x.key)
    }
    /// The tokens of one name each.
    func pieces(_ t: [Token]) -> [[Token]] {
        var parts: [[Token]] = [[]]
        for x in t {
            if x.isSeparator || x.isColon { parts.append([]); continue }
            if x.isWord, conjunction(x) {
                parts.append([])
                if !Words.conj.contains(x.key) { var y = x; y.text.removeFirst(); while let f = y.text.unicodeScalars.first, Letters.isArabicVowelMark(f.value) { y.text.unicodeScalars.removeFirst() }; y.key.removeFirst(); parts[parts.count - 1].append(y) }
                continue
            }
            parts[parts.count - 1].append(x)
        }
        return parts.filter { !$0.isEmpty }
    }
    func chunks(_ t: [Token]) -> [Chunk] {
        var o: [Chunk] = []
        for p in pieces(t) {
            let c = chunk(p)
            if case .nothing = c {
                // «راشد، رحمه الله، خالد»: the remark belongs to the name before
                if case .person(var q)? = o.last { for x in p { if case .remark = x.kind { q.add(note: x.text) }; if case .dead(let s, _) = x.kind, s != .one { continue }; q.take(x.kind) }; o[o.count - 1] = .person(q) }
                continue
            }
            if case .mother(let n) = c, case .person(var q)? = o.last { q.mother = n; o[o.count - 1] = .person(q); continue }
            o.append(c)
        }
        return o
    }

    /// Words of names grouped: «عبد الله» and «صلاح الدين» are one.
    func units(_ w: [Token]) -> [[Token]] {
        var o: [[Token]] = [], i = 0
        while i < w.count {
            var u = [w[i]]
            while ["عبد", "ابو", "ابي", "ام", "ذو", "الشيخ", "الحاج", "الدكتور", "المهندس", "الاستاذ", "السيد", "الامير", "الشيخه", "haci", "seyh", "sheikh", "dr", "د", "م", "ا"].contains(u.last!.key), i + 1 < w.count { i += 1; u.append(w[i]); if !["عبد", "ابو", "الشيخ", "الحاج", "الدكتور", "السيد", "د"].contains(u.last!.key) { break } }
            if i + 1 < w.count, ["الدين", "الله", "الاسلام", "الزهراء"].contains(w[i + 1].key) { i += 1; u.append(w[i]) }
            o.append(u); i += 1
        }
        return o
    }
    private func text(_ u: [[Token]]) -> String { u.flatMap { $0 }.map(\.text).joined(separator: " ") }

    private enum Join { case down(Sex), turkish(Sex) }
    /// One person with fathers, or several names without a sign between them.
    func chunk(_ t0: [Token]) -> Chunk {
        var t = t0, sibling = false, mark: Sex?, mother: String?
        if let m = ArabicRemarks.mother(t) { t = m.t; mother = m.name }
        if let f = t.first(where: \.isWord) {
            if Words.wife.contains(f.key) { return .wife }
            if Words.mother.contains(f.key), t.filter(\.isWord).count > 1 { return .mother(t.filter(\.isWord).dropFirst().map(\.text).joined(separator: " ")) }
            if Words.brother.contains(f.key) || Words.sister.contains(f.key), t.count > 1 { sibling = true; if Words.sister.contains(f.key) { mark = .female }; t.removeFirst(t.firstIndex(where: \.isWord)! + 1) }
        } else if !t.contains(where: { if case .group = $0.kind { return true }; return false }) { return .nothing }
        // a mark for sons and daughters before or behind the name: «البنت نورة», "Nur (kız)", «نورة بنت»
        let ws = t.indices.filter { t[$0].isWord }
        if ws.count > 1, let l = ws.last, Words.girlMark.contains(t[l].key) || Words.boyMark.contains(t[l].key), ws.count == 2 || !["بن"].contains(t[l].key) { mark = Words.girlMark.contains(t[l].key) ? .female : .male; t.remove(at: l) }
        else if ws.count > 1, let f = ws.first, ["البنت", "بنته", "ابنته", "بنتي", "ابنتي", "kizi", "daughter"].contains(t[f].key) { mark = .female; t.remove(at: f) }
        else if ws.count > 1, let f = ws.first, ["الابن", "الولد", "ابني", "ولدي", "oglu", "son"].contains(t[f].key) { mark = .male; t.remove(at: f) }

        var parts: [[Token]] = [[]], joins: [Join] = [], info: [[Token.Kind]] = [[]], notes: [[String]] = [[]], tail: [(Int, Token.Kind, String)] = [], i = 0
        func attach(_ k: Token.Kind, _ note: String = "") { if parts[parts.count - 1].isEmpty { info[info.count - 1].append(k); if !note.isEmpty { notes[notes.count - 1].append(note) } } else { tail.append((parts.count - 1, k, note)) } }
        while i < t.count {
            let x = t[i]
            switch x.kind {
            case .word:
                let filled = !parts[parts.count - 1].isEmpty, more = t[(i + 1)...].contains(where: \.isWord)
                if filled, more, Words.sonJoin.contains(x.key) || (x.key == "b" && x.text == "b") { parts.append([]); info.append([]); notes.append([]); joins.append(.down(.male)) }
                else if filled, more, Words.daughterJoin.contains(x.key) || (x.key == "ابنه" && x.text.hasSuffix("ة")) { parts.append([]); info.append([]); notes.append([]); joins.append(.down(.female)) }
                else if filled, more, x.key == Words.turkishSon || x.key == Words.turkishDaughter { parts.append([]); info.append([]); notes.append([]); joins.append(.turkish(x.key == Words.turkishSon ? .male : .female)) }
                else if filled, x.key == "son" || x.key == "daughter", i + 2 < t.count, t[i + 1].key == "of" { parts.append([]); info.append([]); notes.append([]); joins.append(.down(x.key == "son" ? .male : .female)); i += 1 }
                else if x.key == "ال", filled, more { i += 1; surnames.add("آل " + t[i].text); while i + 1 < t.count, t[i + 1].isWord, titleWords.contains(t[i + 1].key) { i += 1 } }          // «آل وارف» behind the name
                else if x.key == "the" || x.key == "بن" && !filled { break }
                else { parts[parts.count - 1].append(x) }
            case .dead(let s, let before):
                if s != .one { break }
                if before, t[(i + 1)...].contains(where: \.isWord), i + 1 < t.count, t[i + 1].isWord, !Words.sonJoin.contains(t[i + 1].key) { info[info.count - 1].append(x.kind); if !parts[parts.count - 1].isEmpty { tail.append((parts.count - 1, x.kind, "")); info[info.count - 1].removeLast() } } else { attach(x.kind) }
            case .born, .died, .date: attach(x.kind)
            case .remark: attach(x.kind, x.text)
            case .group(let g):
                let gw = g.filter(\.isWord)
                if let f = gw.first, gw.count > 1, Words.sonJoin.contains(f.key) || Words.daughterJoin.contains(f.key), case .person(let p) = chunk(Array(g[(g.firstIndex(where: \.isWord)! + 1)...])) {
                    for q in [p] + p.up { parts.append([Token(kind: .word, text: q.name, key: q.key)]); info.append(q.dead ? [.dead(.one, before: false)] : []); notes.append([]); joins.append(.down(Words.daughterJoin.contains(f.key) ? .female : .male)) }
                } else if let l = gw.last, gw.count > 1, l.key == Words.turkishSon || l.key == Words.turkishDaughter, case .person(let p) = chunk(Array(g[..<g.lastIndex(where: \.isWord)!])) {
                    for (n, q) in ([p] + p.up).enumerated() { parts.append([Token(kind: .word, text: q.name, key: q.key)]); info.append(q.dead ? [.dead(.one, before: false)] : []); notes.append([]); joins.append(.down(n == 0 && l.key == Words.turkishDaughter ? .female : .male)) }
                } else if gw.count == 1, Words.girlMark.contains(gw[0].key) || Words.boyMark.contains(gw[0].key) { mark = Words.girlMark.contains(gw[0].key) ? .female : .male }
                else if let f = gw.first, gw.count > 1, Words.mother.contains(f.key) { mother = gw.dropFirst().map(\.text).joined(separator: " ") }
                else {
                    var words: [String] = []
                    // «متزوجة من سالم» stays one remark
                    if gw.count > 0, !g.contains(where: \.isSeparator), let y = g.first(where: { if case .remark = $0.kind { return true }; return false }) { attach(y.kind, x.text); break }
                    for y in g { switch y.kind { case .dead, .born, .died, .date: attach(y.kind); case .remark: attach(y.kind, y.text); case .word: words.append(y.text); default: break } }
                    if !words.isEmpty, !parts[parts.count - 1].isEmpty { attach(.remark(dead: false), words.joined(separator: " ")) }
                }
            default: break
            }
            i += 1
        }
        // Turkish lineages run from the father to the son
        let turkish = joins.contains { if case .turkish = $0 { return true }; return false }
        var order = Array(parts.indices); if turkish { order.reverse() }
        while let l = order.last, parts[l].isEmpty { order.removeLast() }
        guard let s = order.first, !parts[s].isEmpty else { return .nothing }
        // what stands at the very end is said about the person himself, not about his grandfather
        for (p, k, n) in tail { let to = p == parts.count - 1 ? s : p; info[to].append(k); if !n.isEmpty { notes[to].append(n) } }

        var people: [Mention] = [], own: String?
        for (n, p) in order.enumerated() {
            var u = units(parts[p])
            if u.count > 1, joins.count > 0, n == order.count - 1 { while u.count > 1, let l = u.last, l.count == 1, isSurname(l[0].key, chain: true) { surnames.add(l[0].text, sure: l[0].key.hasPrefix("ال")); u.removeLast() } }
            while u.count > 1, let l = u.last, l.count == 1, isSurname(l[0].key, chain: false) { u.removeLast() }
            if u.count > 4 && !(joins.isEmpty && u.allSatisfy { known(Letters.key(text([$0]))) }) || u.contains(where: { $0.contains { Words.prose.contains($0.key) && $0.key != "ضيف" || Words.fill[$0.key] != nil && $0.key != "من" || $0.key == "من" } }) { return .prose }
            // «حصة أم خالد»
            var called: String?
            if u.count > 1, let l = u.last, l.count > 1, ["ابو", "ام"].contains(l[0].key), !["بكر", "كلثوم", "طالب"].contains(l[1].key) { called = text([l]); u.removeLast() }
            // «سعد بن محمد أبو فهد»: that is سعد
            if n > 0, p == parts.count - 1, let c = called { own = c; called = nil }
            if joins.isEmpty, let names = apart(u) { return .spaced(names) }
            // «د. محمد»: the letter is no part of the name
            if u[0].count > 1, u[0][0].text.count == 1, Letters.titles.contains(u[0][0].key) { u[0].removeFirst() }
            var m = Mention(name: Letters.clean(text(u))); if let c = called { m.called = c; m.add(note: c) }
            guard Letters.hasLetter(m.name), m.key.count > 1 else { return .nothing }
            for k in info[p].sorted(by: { a, _ in if case .date = a { return false }; return true }) { m.take(k) }
            for x in notes[p] { m.add(note: x) }
            people.append(m)
        }
        var me = people[0]; me.up = Array(people.dropFirst()); if let c = own { me.called = c; me.note = me.note.isEmpty ? c : c + "، " + me.note }
        if let j = turkish ? joins.last : joins.first { switch j { case .down(let x), .turkish(let x): if x == .female { me.sex = .female } else if mark == nil { me.sex = .male } } }
        if let k = mark { me.sex = k }
        me.mother = mother
        return sibling ? .sibling(me) : .person(me)
    }
    private func isSurname(_ key: String, chain: Bool) -> Bool { titleWords.contains(key) && !familyKeys.contains(key) || chain && key.hasPrefix("ال") && key.count > 4 && !known(key) }

    /// «سعد راشد ناصر»: several names, or one? Returns the names when nobody can be sure.
    private func apart(_ u: [[Token]]) -> [String]? {
        guard u.count > 1 else { return nil }
        let k = u.map { Letters.key(text([$0])) }, arabic = Letters.hasArabic(u[0][0].text)
        if familyKeys.contains(Letters.key(text(u))) { return nil }
        if u.count == 2 { if !arabic || KnownNames.isDouble(k[0], k[1]) || !(known(k[0]) && known(k[1])) { return nil } }
        else if !arabic, !k.allSatisfy(known) || u.count == 3 && isFullName(k) { return nil }
        // "zeki metin ali rıza"
        var o: [String] = [], i = 0
        while i < u.count { if !arabic, i + 1 < u.count, KnownNames.isOne(k[i], k[i + 1]), !(owners[k[i]] ?? false), !(owners[k[i + 1]] ?? false) { o.append(text(Array(u[i...(i + 1)]))); i += 2 } else { o.append(text([u[i]])); i += 1 } }
        return o.count > 1 ? o : nil
    }

    // MARK: 6. sons and daughters
    mutating func finish() {
        checkWriters(); reading.familyName = reading.familyName ?? surnames.common
        // A list in which several children have such a line of their own means the child each time.
        for q in reading.either where !q.children.isEmpty && !q.open { labelled[q.fathers[1], default: []].insert(q.fathers[0]) }
        let often = Set(labelled.filter { $1.count > 1 }.keys)
        for q in reading.either where !q.open && often.contains(q.fathers[1]) { for c in q.children where reading.entries[c].father == nil { reading.entries[c].father = q.fathers[0] } }
        for q in reading.either where q.goesOn { for c in q.children where reading.entries[c].father == nil { reading.entries[c].father = q.fathers[0] } }
        for q in reading.either where q.girls && !q.children.isEmpty && !often.contains(q.fathers[1]) && !reading.entries.contains(where: { $0.father == q.fathers[1] && $0.id > q.children[0] }) { for c in q.children where reading.entries[c].father == nil { reading.entries[c].father = q.fathers[1] } }
        reading.either.removeAll { q in (q.girls || q.marked) && q.children.allSatisfy { reading.entries[$0].father != nil } }
        for i in reading.either.indices where Set(reading.either[i].fathers).count == 1 { reading.either[i].fathers = [reading.either[i].fathers[0]] }
        reading.either.removeAll { $0.children.isEmpty || !$0.open && often.contains($0.fathers[1]) }
        for i in reading.entries.indices { reading.entries[i].name = Letters.cased(reading.entries[i].name, family.language); reading.entries[i].mother = reading.entries[i].mother.map { Letters.cased($0, family.language) } }
        for i in reading.unread.indices { reading.unread[i].name = Letters.cased(reading.unread[i].name, family.language) }
        for i in reading.entries.indices where reading.entries[i].sex == nil && !reading.entries[i].isReference {
            let k = Letters.key(reading.entries[i].name)
            if KnownNames.isFemale(k) { reading.entries[i].sex = .female; reading.assumedDaughters.insert(reading.entries[i].id) } else if KnownNames.isUnclear(k) { reading.unclearSex.insert(reading.entries[i].id) }
        }
    }
}

private extension ImportEntry {
    mutating func take(_ k: Token.Kind) {
        switch k {
        case .dead: passedAway = true
        case .born(let d): birth = birth ?? d
        case .died(let d): death = death ?? d; passedAway = true
        case .date(let d): if passedAway { death = death ?? d } else { birth = birth ?? d }
        default: break
        }
    }
}

/// Time stamps, senders and notices of an exported or copied WhatsApp chat.
enum WhatsApp {
    enum Head: Equatable { case none, system, message(String, String) }

    static func strip(_ s: String) -> Head {
        var c = Array(s)[...]
        while c.first?.isWhitespace == true { c.removeFirst() }
        guard let f = c.first, f == "[" || (f.isASCII && f.isNumber) else { return .none }
        let bracket = f == "["; if bracket { c.removeFirst() }
        // the stamp: digits, signs, AM/PM in our languages
        var stamp = "", rest: ArraySlice<Character>?
        while let x = c.first, stamp.count < 40 {
            if bracket, x == "]" { rest = c.dropFirst(); break }
            if !bracket, x == "-" || x == "–", stamp.last == " ", hasTime(stamp) { rest = c.dropFirst(); break }
            stamp.append(x); c.removeFirst()
        }
        guard var r = rest, hasTime(stamp), hasDay(stamp), stamp.allSatisfy({ !$0.isLetter || "صمAPMapmÖÖSöös".contains($0) }) else { return .none }
        while r.first?.isWhitespace == true { r.removeFirst() }
        guard let k = r.indices.first(where: { r[$0] == ":" && $0 + 1 <= r.endIndex }), k - r.startIndex <= 80 else { return .system }
        return .message(String(r[..<k]), String(r[(k + 1)...].drop { $0.isWhitespace }))
    }
    private static func hasTime(_ s: String) -> Bool { let c = Array(s); return c.indices.contains { $0 > 0 && $0 + 2 < c.count && c[$0] == ":" && c[$0 - 1].isNumber && c[$0 + 1].isNumber && c[$0 + 2].isNumber } }
    private static func hasDay(_ s: String) -> Bool { s.split { !($0.isNumber || $0 == "/" || $0 == "." || $0 == "-") }.contains { p in let q = p.split { !$0.isNumber }; return q.count == 3 && q.allSatisfy { $0.count <= 4 } } }

    private static let notes: [String] = ["media omitted", "image omitted", "video omitted", "audio omitted", "sticker omitted", "document omitted", "gif omitted", "this message was deleted", "you deleted this message", "messages and calls are end-to-end encrypted",
        "تم استبعاد الوسائط", "الوسائط مستبعده", "تم حذف هذه الرساله", "لقد حذفت هذه الرساله", "الرسائل والمكالمات مشفره", "medya dahil edilmedi", "goruntu dahil edilmedi", "bu mesaj silindi", "bu mesaji sildiniz", "mesajlar ve aramalar uctan uca sifrelidir", "ses dahil edilmedi", "video dahil edilmedi"]
        .map { Letters.words($0).joined(separator: " ") }
    static func isPlaceholder(_ s: String) -> Bool { guard s.count < 300 else { return false }; let w = Letters.words(s).joined(separator: " "); return notes.contains { w.hasPrefix($0) } }
}
