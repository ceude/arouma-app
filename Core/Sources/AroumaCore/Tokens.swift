import Foundation

/// A line cut into words and signs, with the meaning of set phrases (passed away, dates, …) already found.
struct Token {
    enum Scope { case one, two, all }
    enum Kind {
        case word                                   // `text` as written, `key` folded
        case number                                 // digits and what belongs to them
        case comma, dash, slash, colon, arrow, stop
        case group([Token])                         // (…)
        case dead(Scope, before: Bool)
        case born(LifeDate), died(LifeDate), date(LifeDate)
        case remark(dead: Bool)
        case married                                // ∞ in front of a wife
    }
    var kind: Kind
    var text = "", key = ""
    /// The word had a genitive ending: Nasuh’un, Nasir's.
    var genitive = false
    /// A blank stood before it.
    var blank = false

    var isWord: Bool { if case .word = kind { return true }; return false }
    var isNumber: Bool { if case .number = kind { return true }; return false }
    var isColon: Bool { if case .colon = kind { return true }; return false }
    var isDash: Bool { if case .dash = kind { return true }; return false }
    var isArrow: Bool { if case .arrow = kind { return true }; return false }
    var isSeparator: Bool { switch kind { case .comma, .dash, .slash, .stop: return true; default: return false } }
}

struct Tokenizer {
    let language: Language
    let known: (String) -> Bool

    /// Folded, so that MEHMET'İN counts like Mehmet'in.
    private static let suffixes: Set<String> = ["in", "un", "nin", "nun", "s"], isEnds: Set<String> = ["dir", "dur", "tir", "tur", "di", "du", "ydi", "ydu"], yearEnds: Set<String> = ["de", "da", "te", "ta", "den", "dan", "ten", "tan"]

    func tokens(_ line: String) -> [Token] { phrases(TurkishWords.withoutLooseDates(dates(raw(Array(line))))) }

    // MARK: words and signs
    private func raw(_ c: [Character], depth: Int = 0) -> [Token] {
        var o: [Token] = [], i = 0, blank = true
        func isNameChar(_ x: Character) -> Bool { x.isLetter || x.unicodeScalars.allSatisfy { Letters.isArabicVowelMark($0.value) || (0x0300...0x036F).contains($0.value) } }
        while i < c.count {
            let x = c[i]
            if x.isWhitespace { blank = true; i += 1; continue }
            defer { blank = false }
            if x.isASCII, x.isNumber {
                var j = i; while j < c.count, c[j].isASCII, c[j].isNumber { j += 1 }
                if depth == 0, j - i < 3, j < c.count, c[j] == ")", o.last?.isWord ?? false { o.append(Token(kind: .comma, blank: blank)); i = j + 1; continue }          // «١)محمد٢)أحمد»
                o.append(Token(kind: .number, text: String(c[i..<j]), blank: blank)); i = j
                // "1901'de doğdu"
                if j + 1 < c.count, "'’`´‘ʼ".contains(c[j]) { var k = j + 1; while k < c.count, c[k].isLetter { k += 1 }; if Tokenizer.yearEnds.contains(Letters.fold(String(c[(j + 1)..<k]))) { i = k } }
                continue
            }
            if x.isLetter, x != "\u{0640}" {
                var j = i + 1
                while j < c.count, isNameChar(c[j]) || (c[j] == "-" && j + 1 < c.count && c[j + 1].isLetter && c[j + 1].isLowerOrUpperLatin && c[j - 1].isLowerOrUpperLatin) || c[j] == "\u{200C}" || c[j] == "\u{200D}" { j += 1 }
                var t = String(c[i..<j]), genitive = false
                if t.hasPrefix("ـ") { t.removeFirst() }
                // Nasuh’un, Nasir's, but also Mu'adh
                if j + 1 < c.count, "'’`´‘ʼ".contains(c[j]), c[j + 1].isLetter {
                    var k = j + 1; while k < c.count, c[k].isLetter { k += 1 }
                    let tail = String(c[(j + 1)..<k])
                    if Tokenizer.suffixes.contains(Letters.fold(tail)) { genitive = true } else if !Tokenizer.isEnds.contains(Letters.fold(tail)) { t += "'" + tail }
                    j = k
                }
                t = Letters.clean(t)
                // abbreviations with a stroke or dots: s/o, ö. , d.
                if j + 1 < c.count, c[j] == "/", "sdSD".contains(x), t.count == 1, c[j + 1] == "o" || c[j + 1] == "O" { t = x == "s" || x == "S" ? "bin" : "bint"; j += 2 }
                if t.count <= 2, j < c.count, c[j] == ".", x.isLowerOrUpperLatin || t.count == 1 { j += 1 }
                var key = Letters.fold(t).split(separator: " ").joined()
                if key == "olmus" || key == "oldu", t.lowercased().hasPrefix("ö") { key = "vefat" }          // died, not became
                if let l = TurkishWords.long(key, c, &j) { t = l; key = Letters.fold(l) }
                if !key.isEmpty { o.append(Token(kind: .word, text: t, key: key, genitive: genitive, blank: blank)) }
                i = j; continue
            }
            switch x {
            case "(", "[", "{", "（", "﴾", "«", "\"", "“":
                let close: Character = x == "(" || x == "（" ? ")" : x == "[" ? "]" : x == "{" ? "}" : x == "«" ? "»" : x == "“" ? "”" : x == "\"" ? "\"" : "﴿"
                if let e = c[(i + 1)...].firstIndex(of: close) ?? (x == "(" ? c.count : nil), depth < 3 {
                    let inner = raw(Array(c[(i + 1)..<min(e, c.count)]), depth: depth + 1)
                    // quotation marks only hold a name together
                    if !inner.isEmpty { if "«\"“".contains(x) { o += inner } else { o.append(Token(kind: .group(inner), text: Letters.clean(String(c[(i + 1)..<min(e, c.count)])), blank: blank)) } }
                    i = min(e, c.count - 1)
                }
            case "∞", "⚭", "⚮", "💍": o.append(Token(kind: .married, blank: blank))
            case ",", "،", ";", "؛", "|", "•", "·", "●", "+", "&", "\u{060D}": o.append(Token(kind: .comma, text: String(x), blank: blank))
            case "/", "\\":
                if let l = o.last, l.isWord, Letters.titles.contains(l.key) { break }                         // «المهندس/ خالد»
                o.append(Token(kind: .slash, blank: blank))
            case ":", "=": o.append(Token(kind: .colon, blank: blank))
            case "-", "–", "—", "ـ", "−", "‐", "‑":
                if i + 1 < c.count, c[i + 1] == ">" { o.append(Token(kind: .arrow)); i += 1 } else { o.append(Token(kind: .dash, blank: blank)) }
            case ">", "→", "←", "⇐", "⇒", "›", "↓", "⬅", "➡", "◀", "▶", "<": o.append(Token(kind: .arrow))
            case ".", "…", "!", "؟", "?": o.append(Token(kind: .stop, text: String(x), blank: blank))
            case "†", "✝", "☪": o.append(Token(kind: .dead(.one, before: false)))
            case "'", "’", "*", "_", "~", "`", "»", "”", ")", "]", "}", "%", "#", "@", "^", "°": break
            default: if x.unicodeScalars.first!.properties.isEmoji { o.append(Token(kind: .comma, blank: blank)) }          // a picture between two names parts them
            }
            i += 1
        }
        return o
    }
    // MARK: dates
    private func isYear(_ t: Token) -> Bool { guard t.isNumber, let v = Int(t.text) else { return false }; return t.text.count == 4 ? (1000...2150).contains(v) : t.text.count == 3 && v >= 600 }
    private func dates(_ a: [Token]) -> [Token] {
        var t = a
        for i in t.indices { if case .group(let g) = t[i].kind { t[i].kind = .group(dates(g)) } }
        guard t.contains(where: \.isNumber) else { return t }
        var o: [Token] = [], i = 0
        while i < t.count {
            // where a date starts: words in front (ت, مواليد, about), then numbers, signs and month names
            var j = i, words = 0
            while j < t.count, t[j].isWord, Words.diedWords.contains(t[j].key) || Words.bornWords.contains(t[j].key) || Words.dateFill.contains(t[j].key) || Words.about.contains(t[j].key) || t[j].key == "d" || (t[j].key.first == "و" && Words.diedWords.contains(String(t[j].key.dropFirst()))) { j += 1; words += 1 }
            if j < t.count, t[j].isColon, words > 0 { j += 1 }
            if words == 0, isNamedMonth(t, j) || t[j].isNumber && isNamedMonth(t, j + 1, numbered: true) { o.append(t[i]); i += 1; continue }
            guard j < t.count, let end = dateEnd(t, j) else { o.append(t[i]); i += 1; continue }
            let lead = Array(t[i..<j]).filter(\.isWord).map(\.key)
            let body = t[i..<end].filter { !($0.isWord && (Words.diedWords.contains($0.key) || Words.bornWords.contains($0.key) || $0.key == "d") && !Words.era.contains($0.key)) }
            guard let d = LifeDate.parse(text(Array(body)), turkish: language == .tr) else { o.append(t[i]); i += 1; continue }
            var kind = Token.Kind.date(d)
            if lead.contains(where: { Words.diedWords.contains($0) || Words.diedWords.contains(String($0.dropFirst())) && $0.first == "و" }) { kind = .died(d) }
            else if lead.contains(where: Words.bornWords.contains) { kind = .born(d) }
            else if lead.contains("d") { kind = language == .en ? .died(d) : .born(d) }
            else if end + 1 < t.count, t[end].isWord, ["dogumlu", "dogumludur"].contains(t[end + 1].key), TurkishWords.saidBehind(t, end) == nil { o.append(Token(kind: .born(d))); o.append(Token(kind: .remark(dead: false), text: t[end].text + " " + t[end + 1].text)); i = end + 2; continue }          // "1928 Sivas doğumlu"
            else if let b = TurkishWords.saidBehind(t, end) { o.append(Token(kind: b.died ? .died(d) : .born(d))); i = b.end; continue }          // "1901 doğumlu", "1970'te öldü"
            // 1340-1420: born and died
            if case .date = kind, end + 1 < t.count, t[end].isDash || ["الى", "الي", "to"].contains(t[end].key), let e2 = dateEnd(t, end + 1), let d2 = LifeDate.parse(text(Array(t[(end + 1)..<e2])), turkish: language == .tr) {
                var first = d; if first.calendar != d2.calendar, d2.calendar == .hijri, let h = LifeDate.parse(text(Array(body))), h.year < 1700 { first = h; first.calendar = .hijri }
                if first.calendar == d2.calendar, first.year <= d2.year { o.append(Token(kind: .born(first))); o.append(Token(kind: .died(d2))); i = e2; continue }
            }
            o.append(Token(kind: kind)); i = end
        }
        return o
    }
    /// "Şaban 1938", «رجب 1360», "Eylül 2010": somebody called like a month, and the year of birth. The month of such a name never goes with a year of the other calendar.
    private func isNamedMonth(_ t: [Token], _ j: Int, numbered: Bool = false) -> Bool {
        guard j < t.count, t[j].isWord, let m = Hijri.monthNumbers[t[j].key], known(t[j].key) else { return false }
        let year = j + 1 < t.count && isYear(t[j + 1]) ? Int(t[j + 1].text) : nil
        if m.1 == .hijri, let y = year, y > 1600 { return true }
        guard !numbered, j == 0 || t[j - 1].isSeparator || t[j - 1].isColon || t[j - 1].isWord && (Words.conj.contains(t[j - 1].key) || Words.turkishKid.contains(t[j - 1].key) || Words.kids[t[j - 1].key] != nil), let y = year else { return false }
        return m.1 != .hijri || y < 1440
    }
    private func text(_ t: [Token]) -> String { t.map { x in switch x.kind { case .slash: return "/"; case .dash: return "-"; case .stop: return "."; default: return x.text } }.joined(separator: " ") }
    /// End of the date that starts here: 1445, 1445هـ, 12/7/1375, 12 رجب 1375هـ, 1956-02-24.
    private func dateEnd(_ t: [Token], _ s: Int) -> Int? {
        guard s < t.count, t[s].isNumber || Hijri.monthNumbers[t[s].key] != nil else { return nil }
        var i = s, last: Int?, numbers = 0, sign = false
        while i < t.count, i < s + 8 {
            if t[i].isNumber { if isYear(t[i]) { if last != nil { break }; last = i + 1 } else if Int(t[i].text) ?? 99 > 31 || (last != nil && !sign) { break } else if last != nil { last = i + 1 }; numbers += 1; sign = false }
            else if t[i].isWord, numbers > 0 || Hijri.monthNumbers[t[i].key] != nil, Words.era.contains(t[i].key) || Words.about.contains(t[i].key) || isMonth(t, i) { if last != nil { last = i + 1 } }
            else if case .slash = t[i].kind { sign = true } else if case .stop = t[i].kind, t[i].text == "." { sign = true }
            else if t[i].isDash { if last != nil && !(numbers < 3 && i + 1 < t.count && t[i + 1].isNumber && !isYear(t[i + 1])) { break }; sign = true }
            else { break }
            i += 1
        }
        return last
    }
    private func isMonth(_ t: [Token], _ i: Int) -> Bool {
        if Hijri.monthNumbers[t[i].key] != nil { return true }
        if i + 1 < t.count, t[i + 1].isWord, Hijri.monthNumbers[t[i].key + t[i + 1].key] != nil { return true }
        return i > 0 && t[i - 1].isWord && Hijri.monthNumbers[t[i - 1].key + t[i].key] != nil
    }

    // MARK: set phrases
    private func phrases(_ a: [Token], inside: Bool = false) -> [Token] {
        var o: [Token] = [], i = 0
        func match(_ list: [[String]]) -> Int? {
            let k = a[i].key; for p in list where p[0] == k && i + p.count <= a.count { if zip(p, a[i...]).allSatisfy({ $1.isWord && $1.key == $0 }) { return p.count } }
            return nil
        }
        while i < a.count {
            var x = a[i]
            if case .group(let g) = x.kind { x.kind = .group(phrases(g, inside: true)); o.append(x); i += 1; continue }
            if x.isWord || x.isNumber, let r = SpokenRemarks.at(a, i, inside: inside, known: known) { if let k = r.kind { o.append(Token(kind: k, text: a[i..<(i + r.count)].map(\.text).joined(separator: " "))) }; i += r.count; continue }
            guard x.isWord else { o.append(x); i += 1; continue }
            // «1372هـ الموافق 1953م»: the same day in the other calendar
            if ["الموافق", "الموافقه", "المصادف", "موافق"].contains(x.key), i > 0, i + 1 < a.count {
                func day(_ t: Token?) -> Bool { switch t?.kind { case .date, .born, .died: return true; default: return false } }
                if day(a[i + 1]) { i += day(o.last) ? 2 : 1; continue }
            }
            let plain = x.key.first == "و" && x.key.count > 4 ? String(x.key.dropFirst()) : nil
            if let r = ArabicRemarks.about(a, i) { o.append(Token(kind: r.kind, text: a[i..<(i + r.count)].map(\.text).joined(separator: " "))); i += r.count; continue }
            if let r = TurkishWords.remark(a, i) { o.append(Token(kind: .remark(dead: r.dead), text: a[i..<(i + r.count)].map(\.text).joined(separator: " "))); i += r.count; continue }
            if let n = match(Words.remarks) { let d = Words.remarkDead.contains { p in p.count == n && zip(p, a[i...]).allSatisfy { $1.key == $0 } }; o.append(Token(kind: .remark(dead: d), text: a[i..<(i + n)].map(\.text).joined(separator: " "))); i += n; continue }
            if let n = match(Words.wishes) ?? ArabicRemarks.twins(a, i, &o) { i += n; continue }
            if let n = match(Words.deadAll) { o.append(Token(kind: .dead(.all, before: false))); i += n; continue }
            if let n = match(Words.deadTwo) { o.append(Token(kind: .dead(.two, before: false))); i += n; continue }
            if let n = match(Words.deadBefore) { o.append(Token(kind: .dead(.one, before: true))); i += n; continue }
            if let p = plain, Words.deadBefore.contains([p]) { o.append(Token(kind: .comma)); o.append(Token(kind: .dead(.one, before: true))); i += 1; continue }
            // «توفى الله يرحمه»; «رحمة» with no man in front of it is a name
            if ArabicRemarks.saysDied(x.key), i + 2 < a.count, a[i + 1].key == "الله", a[i + 2].key.hasPrefix("يرحم") || a[i + 2].key.hasPrefix("يغفر") { o.append(Token(kind: .dead(.one, before: false))); i += 1; continue }
            if x.key == "رحمه", i + 1 >= a.count || a[i + 1].key != "الله", !(i == 0 ? inside : a[i - 1].isWord && Words.kids[a[i - 1].key] == nil && !Words.sonJoin.contains(a[i - 1].key)) { o.append(x); i += 1; continue }
            if let n = match(Words.deadOne) { o.append(Token(kind: .dead(.one, before: false))); i += n; continue }
            if let n = ArabicRemarks.wish(a, i) { i += n; continue }
            o.append(x); i += 1
        }
        return o
    }
}

extension Character {
    var isLowerOrUpperLatin: Bool { isLetter && (unicodeScalars.first!.value < 0x0250 || (0x1E00...0x1EFF).contains(unicodeScalars.first!.value)) }
}
