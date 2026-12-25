import Foundation

/// Arabic letters for names written the English way: "Khalid Al-Qahtani", "The Al Warif Family". Always a proposal: the family confirms every one.
enum EnglishSpelling {
    /// Family names of the Gulf whose spelling cannot be guessed from the English letters.
    private static let families = table("""
    Qahtani قحطاني|Kahtani قحطاني|Otaibi عتيبي|Otaiby عتيبي|Utaibi عتيبي|Shammari شمري|Shammary شمري|Dosari دوسري|Dossari دوسري|Dosary دوسري|Harbi حربي|Mutairi مطيري|Mutairy مطيري|Anazi عنزي|Enezi عنزي|Anezi عنزي|Ghamdi غامدي|Zahrani زهراني|Shehri شهري|Shahri شهري|Asiri عسيري|Aseeri عسيري
    Subaie سبيعي|Subaiei سبيعي|Rashidi رشيدي|Ajmi عجمي|Hajri هاجري|Marri مري|Juhani جهني|Johani جهني|Malki مالكي|Maliki مالكي|Balawi بلوي|Yami يامي|Harthi حارثي|Thaqafi ثقفي|Khalidi خالدي|Tamimi تميمي|Shaikh شيخ|Sheikh شيخ|Ansari أنصاري|Hashimi هاشمي|Hashemi هاشمي|Omari عمري
    Saud سعود|Nahyan نهيان|Maktoum مكتوم|Sabah صباح|Thani ثاني|Khalifa خليفة|Qasimi قاسمي|Nuaimi نعيمي|Nuaymi نعيمي|Mazrouei مزروعي|Mazroui مزروعي|Mansoori منصوري|Mansouri منصوري|Ketbi كتبي|Kaabi كعبي|Shamsi شامسي|Suwaidi سويدي|Muhairi مهيري|Mheiri مهيري|Dhaheri ظاهري|Falasi فلاسي|Ghanim غانم|Ghanem غانم
    Hamdan حمدان|Zaabi زعابي|Ameri عامري|Hammadi حمادي|Marzooqi مرزوقي|Marzouqi مرزوقي|Kuwari كواري|Mulla ملا|Fadhli فضلي|Azmi عازمي|Azemi عازمي|Enazi عنزي|Rasheed رشيد|Humaidi حميدي|Awadhi عوضي|Kandari كندري|Jaafar جعفر|Jafar جعفر
    """)
    /// First names the English letters hide.
    private static let given = table("""
    Wadha وضحى|Wadhha وضحى|Dhabia ظبية|Dhabya ظبية|Rowdha روضة|Rawdha روضة|Rawda روضة|Mahra مهرة|Meera ميرة|Mira ميرة|Alia علياء|Alya علياء|Aliya علياء|Shaikha شيخة|Shaykha شيخة|Anoud عنود|Ishaq إسحاق|Isaac إسحاق|Ishak إسحاق|Essa عيسى|Isa عيسى|Eisa عيسى|Moses موسى|Musa موسى|Mousa موسى|Moosa موسى|Yunus يونس|Younis يونس|Yunis يونس
    Taha طه|Abdallah عبدالله|Abdulla عبدالله|Adnan عدنان|Bakr بكر|Hamza حمزة|Hamzah حمزة|Usama أسامة|Loay لؤي|Louay لؤي|Qusay قصي|Qusai قصي|Uday عدي|Udai عدي|Obaid عبيد|Ubaid عبيد|Dhiyab ذياب|Theyab ذياب|Diab ذياب|Mohanad مهند|Muhannad مهند|Aqeel عقيل|Isam عصام|Essam عصام|Issam عصام|Emad عماد|Imad عماد|Ammar عمار|Atiya عطية|Ayed عايد|Ayedh عايض|Awad عوض|Awwad عواد|Michael مايكل|George جورج|Ghalia غالية
    """)
    /// Houses that are written with آل and not with the article.
    private static let houses: Set<String> = ["saud", "nahyan", "maktoum", "thani", "sabah", "khalifa"]
    private static let words = ["bin": "بن", "ibn": "بن", "ben": "بن", "bint": "بنت", "abu": "أبو", "abou": "أبو", "umm": "أم", "um": "أم", "haj": "الحاج", "hajj": "الحاج", "haji": "الحاج"]
    private static func table(_ t: String) -> [String: String] { Dictionary(t.split(whereSeparator: { $0 == "|" || $0 == "\n" }).compactMap { e in let p = e.split(separator: " "); return p.count == 2 ? (Letters.key(String(p[0])), String(p[1])) : nil }, uniquingKeysWith: { a, _ in a }) }

    /// One name, most likely spelling first.
    static func propose(_ name: String) -> [String] {
        var w = name.replacingOccurrences(of: "-", with: " ").split(separator: " ").map(String.init), o = [""], article = false
        if w.count > 1, let l = w.last, Letters.fold(l) == "family" { w.removeLast() }
        // "Abdul Rahman", "Abd Al Aziz" are one name
        while let i = w.indices.dropLast().first(where: { ["abdul", "abdal", "abdel", "abd"].contains(Letters.fold(w[$0])) }) {
            var n = i + 1; if Letters.fold(w[i]) == "abd", n + 1 < w.count, ["al", "el", "ul", "ar", "as", "an"].contains(Letters.fold(w[n])) { n += 1 }
            w.replaceSubrange(i...n, with: ["Abdul" + w[n].lowercased()])
        }
        for x in w {
            let k = Letters.key(x)
            if ["al", "el", "ad", "ar", "as", "ash", "an", "at", "az"].contains(k), x != w.last { article = true; continue }
            let house = article && houses.contains(Letters.fold(x))
            let p = words[k].map { [$0] } ?? one(x, k)
            o = o.flatMap { a in p.prefix(3).map { q in (a.isEmpty ? "" : a + " ") + (article ? house ? "آل " : "ال" : "") + (article && !house && q.hasPrefix("ال") ? String(q.dropFirst(2)) : q) } }
            article = false
        }
        return Array(o.prefix(6)).filter { !$0.isEmpty }
    }
    /// A whole line: "Hamad bin Rashid", "The Al Warif Family", "Smith Family".
    static func line(_ s: String) -> String {
        var w = s.split(separator: " ").map(String.init); let the = w.count > 1 && Letters.fold(w[0]) == "the"; if the { w.removeFirst() }
        let title = w.count > 1 && Letters.fold(w[w.count - 1]) == "family"; if title { w.removeLast() }
        if title || the, w.count > 1, ["al", "aal"].contains(Letters.fold(w[0])) { return "آل " + first(w.dropFirst().joined(separator: " ")) }
        let name = first(w.joined(separator: " "))
        return (title ? "عائلة " + (w.count == 1 && name.hasSuffix("ي") && !name.hasPrefix("ال") && families[Letters.key(w[0])] != nil ? "ال" : "") : "") + name
    }
    private static func first(_ s: String) -> String { propose(s).first ?? s }

    private static func one(_ word: String, _ key: String) -> [String] {
        if let k = KnownNames.turkishSpellings[key] { return k }
        if let g = given[key] ?? families[key] { return [g] }
        let known = alike(word); return known.isEmpty ? [byRule(word)] : known
    }

    // MARK: the sounds of a word
    private struct Sound { let letters: String, vowel: Bool, long: Bool, double: Bool }
    private static func sounds(_ word: String) -> [Sound] {
        var w = Array(Letters.fold(word).filter { $0.isLetter }), o: [Sound] = [], i = 0
        if w.count > 3, w.suffix(2) == ["a", "h"], w.suffix(4) != ["l", "l", "a", "h"] { w.removeLast() }          // "Munirah"
        let pairs: [String: String] = ["sh": "ش", "kh": "خ", "gh": "غ", "th": "ثذ", "dh": "ذضظ", "ch": "شت", "ph": "ف"], long: [String: String] = ["aa": "ا", "ee": "ي", "ei": "ي", "ey": "ي", "ai": "ي", "ay": "ي", "ie": "ي", "oo": "و", "ou": "و", "au": "و", "aw": "و", "ow": "و", "uw": "و"]
        let one: [Character: String] = ["b": "ب", "c": "كس", "d": "دض", "f": "ف", "g": "قجغ", "h": "هح", "j": "ج", "k": "كق", "l": "ل", "m": "م", "n": "ن", "p": "ب", "q": "ق", "r": "ر", "s": "سص", "t": "تط", "v": "ف", "w": "و", "x": "كس", "y": "ي", "z": "زظذ"]
        while i < w.count {
            let two = i + 1 < w.count ? String(w[i...(i + 1)]) : ""
            if let p = pairs[two] { let again = i + 3 < w.count && String(w[(i + 2)...(i + 3)]) == two; o.append(Sound(letters: p, vowel: false, long: false, double: again)); i += again ? 4 : 2; continue }
            if let l = long[two], !(two.last == "y" || two.last == "w") || i + 2 == w.count || !"aeiou".contains(w[i + 2]) && w[i + 2] != w[i + 1] { o.append(Sound(letters: l, vowel: true, long: true, double: false)); i += 2; continue }
            if let c = one[w[i]] { let again = i + 1 < w.count && w[i + 1] == w[i]; o.append(Sound(letters: c, vowel: false, long: false, double: again)); i += again ? 2 : 1; continue }
            o.append(Sound(letters: "ae".contains(w[i]) ? "ا" : w[i] == "i" ? "ي" : "و", vowel: true, long: false, double: false)); i += 1
        }
        return o
    }

    // MARK: a well known Arabic name that sounds like it
    private static let names: [(name: String, letters: [Character])] = KnownNames.arabicNames.map { ($0, Array($0.replacingOccurrences(of: " ", with: "").map { "أإآ".contains($0) ? "ا" : $0 == "ى" ? "ا" : $0 })) }
    private static func alike(_ word: String) -> [String] {
        let s = sounds(word); guard s.count > 2 else { return [] }
        let a = names.compactMap { n in distance(s, n.letters).map { (n.name, $0) } }.filter { $0.1 <= 0.75 }
        guard let best = a.map(\.1).min() else { return [] }
        return a.filter { $0.1 <= best + 0.15 }.sorted { ($0.1, $0.0) < ($1.1, $1.0) }.prefix(3).map(\.0)
    }
    /// How badly the sounds fit the Arabic letters; nil: not at all.
    private static func distance(_ s: [Sound], _ a: [Character]) -> Double? {
        guard abs(s.filter { !$0.vowel }.count - a.filter { !"اعويةءئؤ".contains($0) }.count) <= 3 else { return nil }
        var row = [Double](repeating: 0, count: a.count + 1)
        func alone(_ c: Character, _ at: Int) -> Double { switch c { case "ا": return at == 0 ? 0.6 : 0.3; case "ع", "ء", "ئ", "ؤ": return 0.15; case "ة": return 0.5; case "و", "ي": return 0.6; case "ل": return at == 4 && a.starts(with: ["ع", "ب", "د", "ا"]) ? 0.35 : 2; default: return 2 } }
        for j in a.indices { row[j + 1] = row[j] + alone(a[j], j) }
        for (i, x) in s.enumerated() {
            var next = [Double](repeating: 0, count: a.count + 1); let skip = x.vowel ? (x.long ? 0.5 : i == 0 ? 0.5 : i == s.count - 1 ? 0.8 : s[i + 1].vowel ? 0.5 : s[i - 1].double && x.letters == "ا" ? 0.25 : 0) : 2
            next[0] = row[0] + skip
            for j in a.indices {
                let c = a[j]; var fit = 9.0
                if !x.vowel { if let p = x.letters.firstIndex(of: c) { fit = p == x.letters.startIndex ? 0 : 0.1 } }
                else if x.letters.contains(c) { fit = x.long || i == 0 || i == s.count - 1 ? 0 : 0.2 }
                else if c == "ة", i == s.count - 1, x.letters == "ا" { fit = 0 }
                else if c == "ع" { fit = 0.1 } else if c == "ا", i == 0 { fit = 0.05 } else if c == "ا", x.letters == "و" || x.letters == "ي" { fit = 0.35 }
                next[j + 1] = min(row[j] + fit, row[j + 1] + skip, next[j] + alone(c, j))
            }
            row = next
        }
        return row[a.count]
    }

    // MARK: letter by letter
    static func byRule(_ word: String) -> String {
        let s = sounds(word); if s.isEmpty { return word }
        let ta = word.count > 3 && word.lowercased().hasSuffix("ah"), beats = s.indices.filter { s[$0].vowel }
        var o = ""
        for (i, x) in s.enumerated() {
            let c = String(x.letters.first!)
            if !x.vowel { o += c; continue }
            if i == 0 { o += c == "ي" ? "إ" : "أ"; if c != "ا", x.long || c == "و" { o += c }; continue }
            if i == s.count - 1 { o += ta ? "ة" : c; continue }
            if s[i - 1].vowel { if c != "ا" { o += c }; continue }
            if x.long || beats.count == 1 { o += c; continue }
            let open = !s[i + 1].vowel && !s[i + 1].double && i + 2 < s.count && s[i + 2].vowel, after = beats.first { $0 > i }, u = Letters.fold(word).contains("o")
            if i == beats.first, open {
                // «سالم» and «جمال», «هلال», «دوسري»
                if c == "ا" ? after.map({ s[$0].letters == "ي" && !s[$0].long && $0 != s.count - 1 }) ?? false : c == "و" && u { o += c }
            } else if open || (c == "ا" && beats.count > 1 && after == nil) || (c == "و" && after == nil) { o += c }
        }
        return o.replacingOccurrences(of: "أا", with: "آ")
    }
}
