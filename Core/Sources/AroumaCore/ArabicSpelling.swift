import Foundation

/// Arabic spelling for names written in Latin letters. Always a proposal: the family confirms every one.
public enum ArabicSpelling {
    /// Number of Turkish names whose spelling is known.
    public static var knownNames: Int { KnownNames.turkishCount }
    /// Is the spelling certain (from the list, or put together from words of the list), or was it guessed letter by letter?
    public static func isKnown(_ name: String) -> Bool {
        let w = Letters.clean(name).split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init).filter(Letters.hasLetter)
        return !w.isEmpty && w.allSatisfy { inPlates[Letters.key($0)] != nil || titles[Letters.key($0)] != nil || word($0).known }
    }

    /// Spellings, most likely first. A name that is already in Arabic letters comes back unchanged. Every word that was typed appears, titles too.
    /// `language`: of the family. Anything but Turkish is read the English way ("sh", "kh", "Al-"), unless it has Turkish letters.
    public static func propose(_ name: String, _ language: Language = .tr) -> [String] {
        let n = Letters.clean(Letters.inKnownLetters(name)); if n.isEmpty || Letters.hasArabic(n) { return n.isEmpty ? [] : [n] }
        var w = n.split(separator: " ").map(String.init), front: [String] = []
        while w.count > 1, let t = titles[Letters.words(w[0]).joined()] { front.append(t); w.removeFirst() }
        let rest = w.joined(separator: " "), lead = front.joined(separator: " ") + (front.isEmpty ? "" : " ")
        if let whole = KnownNames.turkishSpellings[Letters.key(rest)], w.count == 1 || !Letters.titles.contains(Letters.words(w[0]).joined()) { return whole.map { lead + $0 } }
        if english(n, language) { return EnglishSpelling.propose(rest).map { lead + $0 } }
        var o = [lead]
        for x in rest.split(whereSeparator: { $0 == " " || $0 == "-" }) { let p = word(String(x)).spellings; o = o.flatMap { a in p.prefix(3).map { a + (a.isEmpty || a.hasSuffix(" ") ? "" : " ") + $0 } } }
        return Array(o.prefix(6))
    }
    /// First proposal for a whole line such as "Hamdi Çınar", "Çınar Ailesi" or "Osman oğlu Hacı Hüseyin".
    public static func proposeFull(_ s: String, _ language: Language = .tr) -> String {
        if english(s, language) { let w = Letters.clean(s).split(separator: " ").map(String.init), n = w.prefix { titles[Letters.words($0).joined()] != nil }.count; return n > 0 && n < w.count ? propose(w[..<n].joined(separator: " ") + " x", language)[0].dropLast(1).trimmingCharacters(in: .whitespaces) + " " + EnglishSpelling.line(w[n...].joined(separator: " ")) : EnglishSpelling.line(Letters.clean(s)) }
        let w = Letters.clean(s).split(separator: " ").map(String.init), k = w.map { Letters.words($0).joined() }
        // the father stands behind the son: حسين بن عثمان
        if let i = k.lastIndex(where: { [Words.turkishSon, Words.turkishDaughter].contains($0) }), i > 0, i + 1 < w.count { return proposeFull(w[(i + 1)...].joined(separator: " ")) + (k[i] == Words.turkishSon ? " بن " : " بنت ") + proposeFull(w[..<i].map { w in w.firstIndex { "’'".contains($0) }.map { String(w[..<$0]) } ?? w }.joined(separator: " ")) }
        if let l = k.last, w.count > 1, ["ailesi", "sulalesi"].contains(l) { return proposeFull(w.dropLast().joined(separator: " ")) + (l == "ailesi" ? " عائلەسی" : " سلالەسی") }
        // only the first word can be a double name together with the next: "Hacı Mehmet Yılmaz"
        return w.indices.map { i in i < w.count - 1 ? titles[k[i]] ?? propose(w[i])[0] : propose(w[i]).first ?? w[i] }.joined(separator: " ")
    }
    /// The plate of the oldest ancestor. Inside it his own name stands the way it was confirmed for him.
    static func plate(of f: Family) -> String {
        let s = Letters.inKnownLetters(f.founder), all = proposeFull(s, f.language)
        guard let r = f.root, let own = (r.spelling ?? "").isEmpty ? propose(r.name, f.language).first : r.spelling else { return all }
        let w = Letters.clean(s).split(separator: " ").map(String.init), k = w.map { Letters.key($0) }, o = r.name.split(separator: " ").map { Letters.key(String($0)) }
        let i = k.indices.last { (j: Int) -> Bool in j + o.count <= k.count && Array(k[j..<(j + o.count)]) == o }
        guard let i else { return all }
        let a = w[..<i], b = w[(i + o.count)...], father = a.lastIndex { [Words.turkishSon, Words.turkishDaughter].contains(Letters.fold($0)) }
        func full(_ x: ArraySlice<String>) -> String { x.isEmpty ? "" : x.count == 1 && titles[Letters.words(x.first!).joined()] != nil ? titles[Letters.words(x.first!).joined()]! : proposeFull(x.joined(separator: " "), f.language) }
        if let l = father, l > 0 { return [full(a[(l + 1)...]), own, Letters.fold(a[l]) == Words.turkishSon ? "بن" : "بنت", full(a[..<l]), full(b)].filter { !$0.isEmpty }.joined(separator: " ") }
        return [full(a), own, full(b)].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func english(_ s: String, _ l: Language) -> Bool { l != .tr && !Letters.hasArabic(s) && !s.contains { "çğıöşüÇĞİÖŞÜ".contains($0) } }
    private static func table(_ t: String) -> [String: String] { Dictionary(t.split(whereSeparator: { $0 == "|" || $0 == "\n" }).compactMap { e in let p = e.trimmingCharacters(in: .whitespaces).split(separator: " ", maxSplits: 1); return p.count == 2 ? (Letters.key(String(p[0])), String(p[1])) : nil }, uniquingKeysWith: { a, _ in a }) }

    // MARK: one word
    private static let titles = table("Hacı حاجي|Hac حاج|Hoca خوجه|Şeyh شيخ|Seyyid سيد|Seyit سيد|Dr د.|Prof أ.|Av المحامي|Sheikh الشيخ|Shaikh الشيخ|Shaykh الشيخ|Haji الحاج|Hajji الحاج|Mr السيد|Mrs السيدة|Ms السيدة|Sir السير")
    /// What a man is called beside his name.
    private static let inPlates = table("Bey بك|Efendi أفندي|Ağa آغا|Paşa پاشا|Hanım خانم|Usta أسطى|Dede دده|Baba بابا|Molla ملا|Hafız حافظ|İmam إمام|Deli دلي|Kara قره|Koca قوجه|Topal طوپال|Uzun أوزون|Kör كور|Sarı صاري|Büyük بيوك|Küçük كوچك|Çavuş چاووش|Onbaşı أونباشي|Çolak چولاق|Pehlivan پهلوان|Reis رئيس|Derviş درويش|Nine نينه|Teyze تيزه|Dayı دايي|Amca عمجه|Kadı قاضي|Muhtar مختار|Karani قرني|Ailesi عائلەسی|Sülalesi سلالەسی|oğlu بن|kızı بنت")
    /// What stands before "-eddin" and is no name by itself, or is written differently there.
    private static let faith = table("seyf سيف|şems شمس|fahr فخر|tac تاج|bedr بدر|hayr خير|sadr صدر|sad سعد|sa سعد|nasr نصر|necm نجم|nur نور|şeraf شرف|şeref شرف|hüsam حسام|imad عماد|gıyas غياث|izz عز|iz عز|kutb قطب|kutub قطب|mecd مجد|vahd وحيد|vahid وحيد|muh محيي|muhi محيي|muhy محيي|mühi محيي|rükn ركن|selah صلاح|salah صلاح|sabah صباح|sebah صباح|şihab شهاب|şehab شهاب|şahab شهاب|taky تقي|zahir ظهير|zeyn زين|ziya ضياء|ala علاء|ela علاء|baha بهاء|feyz فيض|fazl فضل|muin معين|sirac سراج|şuca شجاع|şüca شجاع|keram كرامة|keramet كرامة|necat نجاة|nusr نصر|sıtk صدق|asil أصيل|esat أسعد|vecih وجيه|vech وجيه|alem علم")
    private static let gift = table("fazl فضل|zikr ذكر|sun صنع|ruh روح|lutf لطف|lütf لطف|avn عون|seyf سيف|hifz حفظ|şükr شكر|şukr شكر|hibet هبة|hamd حمد|nasr نصر|nur نور|esed أسد|esad أسد|kelam كلام|halil خليل|feth فتح|kerem كرم|abid عبيد|aziz عزيز|sıbgat صبغة|muhib محب|necat نجاة|kudret قدرة|safv صفوة|zeyn زين|sena ثناء|bereket بركة|rahmet رحمة|hidayet هداية|atau عطاء|ata عطاء")
    /// The names of God behind "Abdül-".
    private static let lord = table("mukit مقيت|aziz عزيز|baki باقي|hamit حميد|kadir قادر|kerim كريم|latif لطيف|mecit مجيد|vahap وهاب|vehhap وهاب|vehap وهاب|halim حليم|gani غني|halik خالق|hak حق|hakim حكيم|hekim حكيم|celil جليل|cabbar جبار|cebbar جبار|fettah فتاح|menaf مناف|rezzak رزاق|rezak رزاق|samet صمد|selam سلام|vahit واحد|vahid واحد|melik ملك|malik مالك|bari باري|muhsin محسن|nasır ناصر|nasir ناصر|basit باسط|gaffar غفار|gafur غفور|gaffur غفور|hay حي|hayy حي|hadi هادي|hafız حفيظ|kuddus قدوس|muheymin مهيمن|mumin مؤمن|rauf رؤوف|rafi رافع|settar ستار|semi سميع|vedut ودود|vekil وكيل|veli ولي|zahir ظاهر|tevvap تواب|tevap تواب|alim عليم|ehat أحد|ehad أحد|cemil جميل|munim منعم|munem منعم|nur نور|nebi نبي|resul رسول|şekur شكور|sekur شكور|kahhar قهار|bedi بديع|macit ماجد|rahman رحمن|rahim رحيم|muttalip مطلب|mutalip مطلب|kudret قادر|muin معين|metin متين|basir بصير|hasip حسيب|mucip مجيب|musavvir مصور|mennan منان|menan منان|hannan حنان|vasi واسع|varis وارث|şafi شافي|safi شافي|kayyum قيوم|cevat جواد|cevad جواد|ala أعلى")
    private static let ends = [("sultan", "سلطان"), ("oglu", "أوغلو"), ("ogullari", "أوغوللري"), ("tekin", "تكين"), ("demir", "دمير"), ("turk", "ترك"), ("nisa", "نساء"), ("han", "خان"), ("can", "جان"), ("nur", "نور"), ("gul", "گل"), ("naz", "ناز"), ("sah", "شاه"), ("alp", "آلپ"), ("hakki", "حقي"), ("ali", "علي"), ("bey", "بك"), ("lar", "لر"), ("ler", "لر")]
    private static let starts = [("nur", "نور"), ("gul", "گل"), ("can", "جان"), ("mah", "ماه"), ("sah", "شاه"), ("ay", "آي"), ("dil", "دل")]

    /// One word. `known`: from the list or put together from certain pieces.
    static func word(_ w: String) -> (spellings: [String], known: Bool) {
        let k = Letters.key(w)
        if let s = KnownNames.turkishSpellings[k] { return (s, true) }
        if let s = inPlates[k] { return ([s], true) }
        let one = single(k)                                                  // Eyyüp, Zekeriyya, Safiyye
        if let s = loose[one] { return (s, true) }
        // Celaleddin, Seyfettin, Ziyaeddin
        for e in ["ddin", "ttin", "tdin", "dtin"] where k.hasSuffix(e) && k.count > e.count + 2 {
            var s = String(k.dropLast(e.count)); if let v = s.last, "aeiu".contains(v), faith[Letters.key(s)] == nil { s.removeLast() }
            if let f = faith[Letters.key(s)] ?? KnownNames.turkishSpellings[Letters.key(s)]?[0] { return ([f + " الدين"], true) }
            return ([byRule(s)[0] + " الدين"], false)
        }
        // Abdülvahit, Abdussamed
        if k.hasPrefix("abdu"), k.count > 6 {
            for n in [5, 4] { let r = String(k.dropFirst(n)); if let s = lord[Letters.key(r)] ?? lord[single(r)] ?? KnownNames.turkishSpellings[r]?[0] { return (["عبدال" + s], true) } }
            let r = String(k.dropFirst(5)); return (byRule(r).map { "عبدال" + $0 }, false)
        }
        // Ruhullah, Zikrullah
        if k.hasSuffix("ullah"), k.count > 7 { let s = String(k.dropLast(5)); if let f = gift[s] ?? KnownNames.turkishSpellings[Letters.key(s)]?[0] { return ([f + " الله"], true) }; return ([byRule(s)[0] + " الله"], false) }
        // Tahire of Tahir, Fethiye of Fethi, Şefika of Şefik
        if one.hasSuffix("iye") || one.hasSuffix("iya"), one.count > 5 {
            let a = String(one.dropLast(2)), b = String(one.dropLast(3))
            if let s = man(a), s.allSatisfy({ $0.hasSuffix("ي") }) { return (s.map { $0 + "ة" }, true) }
            if let s = man(b), !s[0].hasSuffix("ي") { return ([s[0] + "ية"], true) }
            return (byRule(b).map { $0 + "ية" }, false)
        }
        if let l = one.last, l == "e" || (l == "a" && "hkzt".contains(one.dropLast().last ?? " ")), one.count > 4, let s = man(String(one.dropLast())), s.allSatisfy({ x in !x.contains(" ") && !"ةاىء".contains(x.last!) && !x.contains { "چگپژ".contains($0) } }) { return (s.map { $0 + "ة" }, true) }
        if k.hasPrefix("ummu"), k.count > 6 { let r = word(String(w.dropFirst(4))); return (r.spellings.map { "أم " + $0 }, r.known) }
        // Nurcihan, Fatmanur, Tunahan, Yusufcan
        for (b, s) in starts where k.hasPrefix(b) && k.count > b.count + 2 { if let r = KnownNames.turkishSpellings[String(k.dropFirst(b.count))]?[0] { return ([s + ("أإآا".contains(r.first!) ? " " : "") + r], true) } }
        for (e, s) in ends where k.hasSuffix(e) && k.count > e.count + 2 {
            let a = Letters.key(String(k.dropLast(e.count))), known = KnownNames.turkishSpellings[a]?[0]
            guard known != nil || !["lar", "ler", "nisa", "turk", "ali", "bey", "hakki"].contains(e) else { continue }
            let f = known ?? byRule(String(w.prefix(w.count - e.count)))[0]
            return ([f + (["lar", "ler"].contains(e) || (s.first != "أ" && f.count < 5 && (f.count < 3 || !"ةهيىءا".contains(f.last!))) ? "" : " ") + s], known != nil)
        }
        if k.hasPrefix("gul"), k.count > 5, !"aeiou".contains(k.dropFirst(3).first!) { let r = word(String(w.dropFirst(3))); return ([ "گل" + (r.known ? " " : "") + r.spellings[0]], false) }          // Gülseren, Gülhanım
        return (byRule(w), false)
    }
    private static func single(_ k: String) -> String { var o = ""; for c in k where o.last != c || "ae".contains(c) { o.append(c) }; return Letters.key(o) }
    /// The list once more without doubled letters.
    private static let loose: [String: [String]] = Dictionary(KnownNames.turkishSpellings.map { (single($0.key), $0.value) }.sorted { $0.0 < $1.0 }, uniquingKeysWith: { a, _ in a })
    private static func man(_ s: String) -> [String]? { s.count < 3 || s == "berk" || s == "mert" ? nil : KnownNames.turkishMen[Letters.key(s)] ?? loose[Letters.key(s)].flatMap { KnownNames.turkishMenSpelled.contains($0) ? $0 : nil } }

    /// Letter by letter: first with the letters چ گ پ, then with the plain Arabic ones.
    static func byRule(_ word: String) -> [String] {
        var w: [Character] = []; for c in word.lowercased(with: Locale(identifier: "tr_TR")) where w.last != c || "aeıioöuü".contains(c) { w.append(c) }          // a doubled letter is written once
        let vowels = Set("aâeıiîoöuüû"), back = Set("aâıouû")
        func isBack(_ i: Int) -> Bool { for d in 0..<w.count { for j in [i + d, i - d] where w.indices.contains(j) && vowels.contains(w[j]) { return back.contains(w[j]) } }; return true }
        var o = ""
        for (i, c) in w.enumerated() {
            let first = i == 0, last = i == w.count - 1, afterVowel = i > 0 && vowels.contains(w[i - 1])
            switch c {
            case "a", "â": o += first ? "آ" : "ا"
            case "e": o += first ? "أ" : last ? "ه" : ""
            case "ı", "i", "î": o += first ? "إي" : afterVowel ? "ئي" : "ي"
            case "o", "ö", "u", "ü", "û": o += first ? "أو" : afterVowel ? "ؤ" : "و"
            case "b": o += "ب"
            case "c", "j": o += c == "c" ? "ج" : "ژ"
            case "ç": o += "چ"
            case "d": o += "د"
            case "f": o += "ف"
            case "g": o += isBack(i) ? "غ" : "گ"
            case "ğ": o += isBack(i) ? "غ" : "ي"
            case "h": o += "ه"
            case "k", "q": o += isBack(i) ? "ق" : "ك"
            case "l": o += "ل"
            case "m": o += "م"
            case "n": o += "ن"
            case "p": o += "پ"
            case "r": o += "ر"
            case "s": o += "س"
            case "ş": o += "ش"
            case "t": o += "ت"
            case "v", "w": o += "و"
            case "x": o += "كس"
            case "y": o += "ي"
            case "z": o += "ز"
            default: break
            }
        }
        if o.isEmpty { return [word] }
        let plain = o.replacingOccurrences(of: "چ", with: "ج").replacingOccurrences(of: "گ", with: "ك").replacingOccurrences(of: "پ", with: "ب").replacingOccurrences(of: "ژ", with: "ج")
        return plain == o ? [o] : [o, plain]
    }
}
