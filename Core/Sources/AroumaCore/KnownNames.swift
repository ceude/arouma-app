import Foundation

/// What the core knows about first names. Used to recognise daughters in a list and to tell the letter و from the word "and". Never used to correct a spelling.
enum KnownNames {
    private static let arabicFemale = """
    نورة نوره حصة منيرة لطيفة سارة ساره هيا الجوهرة موضي مها هند لولوة نوف نوفة شيخة مريم فاطمة عائشة عايشة موزة شما ميثاء علياء عليا سلامة العنود مشاعل أمل هدى عبير دانة غالية وضحى وضحة مزنة طرفة سلطانة البندري جواهر بدور أسماء خلود لمياء ريما ريم الريم غادة نجلاء أروى لمى رغد شهد
    ديمة جود حور ليان خولة حمدة عفراء آمنة خديجة بشاير وسمية سبيكة غنيمة رقية سمية زينب زهراء كوثر بتول سكينة رباب ليلى سلمى سلوى سعاد سميرة سهام سهى سناء سوسن شذى شيماء صفية صفاء ضحى عهود عزيزة عزة عواطف فوزية فضيلة فريدة فرح فاتن كلثم كلثوم لبنى لينا لين مي ميسون منال منى مناير منار
    مشيرة مرام ملاك نادية نجوى ندى نهى نهلة نورية هالة هاجر هبة هيفاء هيلة وفاء وداد ولاء وجدان وعد ياسمين يارا يسرى جميلة جميله حليمة حنان حياة خيرية دلال دينا رانيا رشا رنا رهف روان ريهام زبيدة زكية جنى تالا لولو العنود مضاوي نايفة ترفة قماشة شريفة رفعة بهية بدرية أميرة أمينة أماني إيمان إيناس
    أحلام أزهار أريج أفنان أسيل أثير الهنوف الدانة الشيماء المها البتول حسناء خزنة صالحة صيتة طيبة طفلة عفيفة عليه فلوة فوزة كريمة مزون معصومة مهرة ميرة نشمية نفيسة هنادي هنوف وردة وصال غزيل غزلان غلا جوهرة جميلة ثريا تهاني تغريد بسمة بشرى ابتسام ابتهال إسراء آلاء آية آسيا آسية سحر سماح سندس سوزان شروق
    شمسة صبيحة عذراء عبلة فايزة فائزة فتحية فضة قمر كاذية لجين لطيفه لميس ماجدة محبوبة مديحة مروة مريومة منيره نعيمة نوير نويّر هدية هنية هياء ميعاد نجود ود ورود حفصة أم_كلثوم رحمة رحاب رقيه زكيه شيخه فاطمه عائشه
    """
    private static let arabicMale = """
    أحمد إبراهيم بدر بندر تركي ثامر ثنيان جابر جاسم حسن حسين حمد حمدان حمود خالد خليفة دخيل ذياب راشد راكان ريان زايد زياد زيد سالم سطام سعد سعود سلطان سلمان سليمان سهيل سيف صالح ضاري طارق طلال عادل عبدالإله عبدالرحمن عبدالرزاق عبدالعزيز عبدالكريم عبداللطيف عبدالله عبدالمجيد عبدالمحسن عبدالملك
    عبدالهادي عبدالوهاب عبدالقادر عبدالحميد عبدالسلام عبدالغني عبدالستار عبدالجبار عثمان عذبي عساف علي عمر عيسى غازي غانم غيث فارس فلاح فهد فواز فيصل ماجد مبارك متعب محمد مرزوق مساعد مسفر مشاري مشعل مطلق معاذ منصور موسى ناصر نايف نواف هادي هزاع وليد يزيد يوسف هشام حاتم مازن حسام جاسر جراح جمال جمعة
    حازم حامد حميد حبيب حيدر خلف خلفان داود رائد رامي رشيد رضا سامي سامر سعيد شاكر شهاب صقر صلاح عامر عباس عبيد عقيل عماد عمار غسان فؤاد فايز فائز فراس قاسم كريم كمال لؤي ليث مؤيد ماهر محمود محسن مروان مسعود مصطفى معتز ملحم منير مهند ميسر نادر نبيل نصر نعيم وائل وسام وسيم وضاح وارف وديع وهب يحيى يعقوب ياسر ياسين
    يونس إسماعيل إسحاق إدريس أسامة أنس أيمن أيوب آدم بلال بسام البراء الوليد المهند الحارث الحسن الحسين حذيفة زكريا سلمان طلحة عبدالمنعم عبدالرحيم عبدالخالق عبدالصمد عبداللّه مجاهد مقرن سلطان فيحان فالح مفلح مناحي منيف نهار سعدون سعدي شافي شبيب صباح ضيدان طلق عايض عوض غنام فرحان قحطان كساب لافي ماضي مجبل محيسن مزيد مهدي هلال هليل
    """
    /// Names whose first letter is و. Everywhere else a و at the start of a word in a list is the word "and".
    private static let wawNames = "وليد وائل وايل وسام وسيم وضاح وارف وديع وهب وهيب وهبي وجدي وجيه وحيد وافي واصف واصل وثاب وقاص وداد وردة ورد ورود وصال وضحى وضحة وعد وفاء وفيق ولاء وئام وجدان وسن وسمية ونيس واثق والي وتين وصايف ودّ"

    static func keys(_ s: String) -> Set<String> { Set(s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { Letters.key($0.replacingOccurrences(of: "_", with: " ")) }) }
    private static func latin(_ table: String) -> [(String, [String])] {
        table.split(whereSeparator: { $0 == "|" || $0 == "\n" }).compactMap { e in
            let p = Letters.clean(String(e)).split(separator: " ", maxSplits: 1).map(String.init)
            return p.count == 2 ? (p[0], p[1].split(separator: "/").map(String.init)) : nil
        }
    }
    static let waw = keys(wawNames)
    /// All names of the two lists as they are written.
    static let arabicNames: [String] = { var seen = Set<String>(); return (arabicMale + " " + arabicFemale).split(whereSeparator: { $0 == " " || $0 == "\n" }).map { $0.replacingOccurrences(of: "_", with: " ") }.filter { seen.insert(Letters.key($0)).inserted } }()
    private static let femaleArabic = keys(arabicFemale), maleArabic = keys(arabicMale)
    private static let femaleLatin = Set((latin(TurkishNames.female) + latin(TurkishNames.englishFemale)).map { Letters.key($0.0) })
    private static let maleLatin = Set((latin(TurkishNames.male) + latin(TurkishNames.english)).map { Letters.key($0.0) })
    /// Names both sons and daughters carry, or that differ only in spelling between the two.
    private static let either = keys("نور صباح رضا وسام جود نجاة رجاء إحسان جهاد سماح ضياء هلال شمس أسامة نهاد عصمت رفعت وداد سلامة عليه ثريا") .union(["nur", "deniz", "suat", "sureyya", "ikbal", "hidayet", "hikmet", "sultan", "ismet", "nihat", "servet", "yuksel", "evren", "umut", "umit", "derya", "yildiz", "miraç", "mirac", "sefa", "ilkay", "imran", "umran", "melek", "ozgur", "vefa", "sait", "isik", "omur", "duru"])
    static let turkishSpellings: [String: [String]] = Dictionary((latin(TurkishNames.male) + latin(TurkishNames.female) + latin(TurkishNames.english) + latin(TurkishNames.englishFemale)).map { (Letters.key($0.0), $0.1) }, uniquingKeysWith: { a, _ in a })
    /// "HUSEYIN" written without Turkish letters: folded word → Hüseyin.
    static let turkishAsWritten: [String: String] = Dictionary((latin(TurkishNames.male) + latin(TurkishNames.female)).map { (Letters.fold($0.0), $0.0) }, uniquingKeysWith: { a, _ in a })
    static let turkishCount = (latin(TurkishNames.male) + latin(TurkishNames.female)).count

    /// The first word decides: «نورة», "Ayşe Nur".
    private static func first(_ key: String) -> String { key.split(separator: " ").first.map(String.init) ?? key }
    static func isFemale(_ key: String) -> Bool { if either.contains(key) { return false }; let f = first(key); return !either.contains(f) && (femaleArabic.contains(key) || femaleArabic.contains(f) || femaleLatin.contains(f)) && !maleArabic.contains(f) && !maleLatin.contains(f) }
    static func isUnclear(_ key: String) -> Bool { either.contains(first(key)) }
    static func isKnown(_ key: String) -> Bool { maleArabic.contains(key) || femaleArabic.contains(key) || femaleLatin.contains(key) || maleLatin.contains(key) || key.hasPrefix("عبدال") }
    /// Double names that are one name although they are written with a blank.
    static func isDouble(_ a: String, _ b: String) -> Bool {
        if b == "nur" || b == "gul" || b == "can" || b == "han" { return true }
        return ["mehmet ali", "ali riza", "ahmet can", "ali osman", "ali ihsan", "ali kemal", "ali haydar", "mustafa kemal", "mehmet emin", "muhammet emin", "muhammet ali", "mehmet akif", "halil ibrahim", "omer faruk", "hasan huseyin", "yusuf ziya", "mehmet can", "huseyin avni", "omer asaf", "yunus emre", "ahmet emin", "mehmet fatih",
                "محمد علي", "محمد امين", "محمد صالح", "محمد نور", "محمد رضا", "محمد سعيد", "محمد حسن", "محمد حسين", "علي رضا"].contains(a + " " + b)
    }
}

/// Arabic spelling for names written in Latin letters. Always a proposal: the family confirms every one.
public enum ArabicSpelling {
    /// Number of Turkish names whose spelling is known.
    public static var knownNames: Int { KnownNames.turkishCount }
    /// Is the spelling known, or was it only built by rule?
    public static func isKnown(_ name: String) -> Bool { let w = Letters.key(name).split(separator: " "); return !w.isEmpty && w.allSatisfy { KnownNames.turkishSpellings[String($0)] != nil } }

    /// Spellings, most likely first. A name that is already in Arabic letters comes back unchanged.
    /// `language`: of the family. Anything but Turkish is read the English way ("sh", "kh", "Al-"), unless it has Turkish letters.
    public static func propose(_ name: String, _ language: Language = .tr) -> [String] {
        let n = Letters.clean(Letters.inKnownLetters(name)); if n.isEmpty || Letters.hasArabic(n) { return n.isEmpty ? [] : [n] }
        if let whole = KnownNames.turkishSpellings[Letters.key(n)] { return whole }
        if english(n, language) { return EnglishSpelling.propose(n) }
        let parts = n.split(whereSeparator: { $0 == " " || $0 == "-" }).map { w in KnownNames.turkishSpellings[Letters.key(String(w))] ?? byRule(String(w)) }
        var o = [""]
        for p in parts { o = o.flatMap { a in p.prefix(3).map { a.isEmpty ? $0 : a + " " + $0 } } }
        return Array(o.prefix(6))
    }
    /// First proposal for a whole line such as "Hamdi Çınar" or "Çınar Ailesi".
    public static func proposeFull(_ s: String, _ language: Language = .tr) -> String {
        if english(s, language) { return EnglishSpelling.line(Letters.clean(s)) }
        let w = Letters.clean(s).split(separator: " ").map(String.init)
        if let l = w.last, w.count > 1, ["ailesi", "sulalesi"].contains(Letters.fold(l)) { return w.dropLast().map { propose($0).first ?? $0 }.joined(separator: " ") + " عائلەسی" }
        return w.map { propose($0).first ?? $0 }.joined(separator: " ")
    }

    private static func english(_ s: String, _ l: Language) -> Bool { l != .tr && !Letters.hasArabic(s) && !s.contains { "çğıöşüÇĞİÖŞÜ".contains($0) } }
    /// Letter by letter: first with the letters چ گ پ, then with the plain Arabic ones.
    static func byRule(_ word: String) -> [String] {
        let w = Array(word.lowercased(with: Locale(identifier: "tr_TR"))), vowels = Set("aâeıiîoöuüû"), back = Set("aâıouû")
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
