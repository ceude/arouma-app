import Foundation

/// Cleaning and comparing of names. Comparing uses keys: two spellings of one name have the same key. The spelling itself is never changed.
public enum Letters {
    /// Marks that are invisible and only steer the direction of the text.
    static func isInvisible(_ u: UInt32) -> Bool {
        switch u {
        case 0x200B, 0x200E, 0x200F, 0x061C, 0xFEFF, 0x00AD: return true
        case 0x202A...0x202E, 0x2060...0x2069, 0xFE00...0xFE0F, 0xE0000...0xE007F: return true
        default: return false
        }
    }
    static func isArabicVowelMark(_ u: UInt32) -> Bool {
        switch u { case 0x064B...0x065F, 0x0670, 0x06D6...0x06DC, 0x06DF...0x06E8, 0x06EA...0x06ED, 0x0610...0x061A: return true; default: return false }
    }
    static func isArabicLetter(_ u: UInt32) -> Bool {
        switch u { case 0x0620...0x063F, 0x0641...0x064A, 0x066E, 0x066F, 0x0671...0x06D3, 0x06D5, 0x06EE, 0x06EF, 0x06FA...0x06FF, 0x0750...0x077F, 0xFB50...0xFDFF, 0xFE70...0xFEFC: return true; default: return false }
    }
    /// Two remarks one after the other, with the comma of their script.
    static func noted(_ a: String, _ b: String) -> String { a.isEmpty ? b : b.isEmpty ? a : a + (hasArabic(a) || hasArabic(b) ? "، " : ", ") + b }
    public static func hasArabic(_ s: String) -> Bool { s.unicodeScalars.contains { isArabicLetter($0.value) } }
    /// A name in letters that no font of the artworks has (Greek, Chinese, Hindi …), written in plain Latin ones: «Αλέξανδρος» → "Alexandros". All other names stay as they are.
    static func inKnownLetters(_ s: String) -> String {
        func known(_ u: UInt32) -> Bool { u < 0x370 || (0x1E00...0x1EFF).contains(u) || isArabicLetter(u) || isArabicVowelMark(u) }
        guard s.unicodeScalars.contains(where: { $0.properties.isAlphabetic && !known($0.value) }), let l = s.applyingTransform(.toLatin, reverse: false), let p = l.applyingTransform(.stripDiacritics, reverse: false), hasLetter(p) else { return s }
        return p.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
    static func hasLetter(_ s: String) -> Bool { s.unicodeScalars.contains { $0.properties.isAlphabetic && $0.value != 0x0640 } }

    /// Value of any decimal digit used in our languages: 0-9, ٠-٩, ۰-۹.
    static func digit(_ u: UInt32) -> Int? {
        switch u { case 0x30...0x39: return Int(u - 0x30); case 0x0660...0x0669: return Int(u - 0x0660); case 0x06F0...0x06F9: return Int(u - 0x06F0); default: return nil }
    }
    /// All digits as 0-9, all invisible marks gone, all kinds of blanks as one plain blank. Line breaks and tabs stay.
    static func plain(_ s: String) -> String {
        var o = String.UnicodeScalarView()
        for c in s.unicodeScalars {
            let u = c.value
            if u < 0x80 { o.append(c); continue }
            if isInvisible(u) { continue }
            if let d = digit(u) { o.append(Unicode.Scalar(0x30 + UInt32(d))!); continue }
            switch u {
            case 0x00A0, 0x1680, 0x2000...0x200A, 0x202F, 0x205F, 0x3000: o.append(" ")
            case 0x2028, 0x2029, 0x0085: o.append("\n")
            case 0xFF1A, 0xFE55: o.append(":")
            case 0xFF0C: o.append(",")
            default: o.append(c)
            }
        }
        return String(o)
    }

    /// A name as it is kept: no invisible marks, no stretching strokes, no doubled blanks. Letters and vowel marks stay as written.
    public static func clean(_ s: String) -> String {
        var o = String.UnicodeScalarView(); var gap = false; let all = s.unicodeScalars
        for i in all.indices {
            let c = all[i], u = c.value
            // «1372هـ» keeps its stroke: there it is the sign for the calendar
            if u == 0x0640, o.last?.value == 0x0647, o.dropLast().last(where: { $0 != " " }).flatMap({ digit($0.value) }) != nil, all[all.index(after: i)...].first.map({ !isArabicLetter($0.value) && $0.value != 0x0640 }) ?? true { o.append(c); continue }
            if isInvisible(u) || u == 0x0640 { continue }
            if c.properties.isWhitespace || c.properties.generalCategory == .control { gap = !o.isEmpty; continue }
            if gap { o.append(" "); gap = false }
            o.append(c)
        }
        return String(o)
    }

    /// Names in Latin letters start with a capital: "mustafa" → Mustafa, "HASAN HÜSEYİN" → Hasan Hüseyin, "HUSEYIN" → Hüseyin. Words with both kinds of letters stay as they are, so do Arabic ones.
    public static func cased(_ s: String, _ l: Language) -> String {
        guard s.contains(where: \.isLowerOrUpperLatin) else { return s }
        let turkish = l == .tr || s.contains { "çğıöşüÇĞİÖŞÜ".contains($0) }, place = Locale(identifier: turkish ? "tr_TR" : "en_US")
        var first = true
        func word(_ w: String) -> String {
            defer { if w.contains(where: \.isLetter) { first = false } }
            let letters = w.filter(\.isLetter), low = w.lowercased(with: place)
            guard !letters.isEmpty, letters.allSatisfy(\.isLowerOrUpperLatin) else { return w }
            let small = letters.allSatisfy(\.isLowercase), big = letters.count > 1 && letters.allSatisfy(\.isUppercase)
            guard small || big, !(big && ["II", "III", "IV", "VI", "VII", "VIII"].contains(letters)) else { return w }
            if !first, joining.contains(fold(w)) { return low }
            if big, l == .tr, let known = KnownNames.turkishAsWritten[fold(w)] { return known }
            guard let i = low.firstIndex(where: \.isLetter) else { return w }
            return low[..<i] + String(low[i]).uppercased(with: place) + low[low.index(after: i)...]
        }
        return s.split(separator: " ", omittingEmptySubsequences: false).map { $0.split(separator: "-", omittingEmptySubsequences: false).map { word(String($0)) }.joined(separator: "-") }.joined(separator: " ")
    }
    private static let joining: Set<String> = ["bin", "ibn", "ibni", "bint", "binti", "oglu", "kizi", "ve", "and", "of", "son", "daughter", "al", "el"]

    /// Letters folded for comparing: alef, yeh, hamza, teh marbuta, Persian and Turkish letters; case; vowel marks; digits.
    static func fold(_ s: String) -> String {
        var o: [UInt8] = []; o.reserveCapacity(s.utf8.count)
        func put(_ u: UInt32) { if u < 0x80 { o.append(UInt8(u)) } else { o.append(UInt8(0xC0 | (u >> 6))); o.append(UInt8(0x80 | (u & 0x3F))) } }
        func scalar(_ c: Unicode.Scalar) {
            let u = c.value
            switch u {
            case 0x61...0x7A: put(u)
            case 0x41...0x5A: put(u + 32)
            case 0x30...0x39: put(u)
            case 0x27, 0x60, 0xB4, 0x2018, 0x2019, 0x02BC, 0x02BB: break
            case 0..<0x80: put(0x20)
            case 0x0131, 0x0130: put(0x69)
            case 0x015E, 0x015F, 0x0218, 0x0219: put(0x73)
            case 0x00C7, 0x00E7: put(0x63)
            case 0x011E, 0x011F: put(0x67)
            case 0x00D6, 0x00F6: put(0x6F)
            case 0x00DC, 0x00FC, 0x00DB, 0x00FB: put(0x75)
            case 0x00C2, 0x00E2: put(0x61)
            case 0x00CE, 0x00EE: put(0x69)
            case 0x0622, 0x0623, 0x0625, 0x0627, 0x0671, 0x0672, 0x0673: put(0x0627)
            case 0x0621, 0x0640, 0x0674: break
            case 0x0624: put(0x0648)
            case 0x0626, 0x0649, 0x064A, 0x06CC, 0x06CD, 0x06D0, 0x06D2, 0x06D3: put(0x064A)
            case 0x0629, 0x0647, 0x06C0, 0x06C1, 0x06C2, 0x06BE, 0x06D5, 0x06C3: put(0x0647)
            case 0x0643, 0x06A9, 0x06AA, 0x06AB, 0x06AF: put(0x0643)
            case 0x0686: put(0x062C)
            case 0x067E: put(0x0628)
            case 0x0698: put(0x0632)
            case 0x06A4: put(0x0641)
            case 0x0628...0x064A: put(u)
            case 0x2020: put(0x20)
            case 0x200C, 0x200D: break
            default:
                if isInvisible(u) || isArabicVowelMark(u) || (0x0300...0x036F).contains(u) { return }
                if let d = digit(u) { put(0x30 + UInt32(d)); return }
                if (0xFB50...0xFDFF).contains(u) || (0xFE70...0xFEFC).contains(u) || (0x00C0...0x024F).contains(u) || (0x1E00...0x1EFF).contains(u) {
                    for d in String(c).decomposedStringWithCompatibilityMapping.unicodeScalars where d.value != u { scalar(d) }
                    return
                }
                put(0x20)
            }
        }
        for c in s.unicodeScalars { scalar(c) }
        return String(decoding: o, as: UTF8.self)
    }

    static let titles: Set<String> = ["الشيخ", "شيخ", "الحاج", "حاج", "الحاجه", "الدكتور", "دكتور", "الدكتوره", "المهندس", "الاستاذ", "السيد", "سيد", "السيده", "الشيخه", "الامير", "العم", "د", "م", "ا",
                                              "haci", "hac", "hoca", "seyh", "seyyid", "dr", "prof", "av", "sheikh", "shaikh", "shaykh", "haji", "hajji", "mr", "mrs", "ms", "sir"]
    /// Words of a name joined the way the Gulf writes them: عبد الله = عبدالله, أبو بكر = ابوبكر, صلاح الدين = صلاحالدين.
    static func join(_ words: [Substring]) -> [String] {
        var o: [String] = []; var i = 0
        while i < words.count {
            var w = String(words[i])
            if w == "ابي", i + 1 < words.count { w = "ابو" }          // «أبناء أبي فهد» is about أبو فهد
            while (w == "عبد" || w == "ابو" || w == "ابي" || w == "ام" || w == "ذو") && i + 1 < words.count { i += 1; w += words[i]; if !w.hasSuffix("عبد") { break } }
            if i + 1 < words.count, words[i + 1] == "الدين" || words[i + 1] == "الله" || words[i + 1] == "الاسلام" { i += 1; w += words[i] }
            o.append(w); i += 1
        }
        return o
    }

    /// The key of a name. Words are joined with one blank.
    public static func key(_ s: String) -> String {
        var w = fold(s).split(separator: " ")
        while w.count > 1, titles.contains(String(w[0])) { w.removeFirst() }
        var j = join(w)
        if let c = j.first?.utf8.first, c < 0x80 {     // Halid = Halit, Receb = Recep
            for i in j.indices where j[i].utf8.count > 3 { if j[i].hasSuffix("d") { j[i].removeLast(); j[i] += "t" } else if j[i].hasSuffix("b") { j[i].removeLast(); j[i] += "p" } }
        }
        return j.joined(separator: " ")
    }
    /// Words of a text folded, not joined, titles kept.
    static func words(_ s: String) -> [String] { fold(s).split(separator: " ").map(String.init) }

    /// Number of single-letter changes between two keys, stops counting above `limit`.
    static func distance(_ a: String, _ b: String, limit: Int) -> Int {
        let x = Array(a.unicodeScalars), y = Array(b.unicodeScalars)
        if abs(x.count - y.count) > limit { return limit + 1 }
        if x.isEmpty || y.isEmpty { return max(x.count, y.count) }
        var p = Array(0...y.count), q = p
        for i in 1...x.count {
            q[0] = i; var best = i
            for j in 1...y.count { q[j] = min(p[j] + 1, q[j - 1] + 1, p[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1)); best = min(best, q[j]) }
            if best > limit { return limit + 1 }
            swap(&p, &q)
        }
        return p[y.count]
    }
}

/// Keys computed once per spelling. Not shared between threads.
struct KeyCache {
    private var keys: [String: Int] = [:]
    private var ids: [String: Int] = [:]
    private(set) var names: [String] = []
    /// Number of the key: equal for names that count as the same.
    mutating func id(_ s: String) -> Int {
        if let k = keys[s] { return k }
        let k = Letters.key(s); let n: Int
        if let i = ids[k] { n = i } else { n = names.count; names.append(k); ids[k] = n }
        keys[s] = n; return n
    }
}
