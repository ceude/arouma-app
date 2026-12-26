import Foundation

/// What Arabic lines say about a person or about the list itself: «توفي صغير», «بدون ذرية», «الله يشفيه», «منقول», «اخوكم خالد». None of it is ever a name.
enum ArabicRemarks {
    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    private static func key(_ t: [Token], _ i: Int) -> String { t.indices.contains(i) && t[i].isWord ? t[i].key : "" }

    // MARK: death and childlessness
    private static let died = set("توفي توفيت مات ماتت متوفي متوفية متوفاة توفا"), too = set("وهو وهي هو هي كان وكان وهم"), young = set("صغير صغيرا صغيرة رضيع رضيعا رضيعة طفل طفلا طفلة شاب شابا شابة شباب مبكرا جنينا"), youth = set("صغره صغرها طفولته طفولتها شبابه شبابها المهد مهده الصغر الطفولة الشباب")
    private static let age = set("وعمره وعمرها عمره عمرها وعمر بعمر عن"), span = set("سنة سنتين سنوات سنين عام عامين أعوام شهر شهرين أشهر شهور يوم يومين أيام أسبوع أسبوعين عاما سنه")
    private static let without = set("بدون بلا بغير دون لا"), not = set("ما ليس لم مو"), has = set("له لها عنده عندها لديه خلف خلفت جاب جابت جاه ياب يخلف تخلف ينجب تنجب انجب انجبت يرزق ترزق اعقب يعقب"), joined = set("ماله مالها ماعنده ماعندها ماخلف ماجاب"), none = set("ذرية عيال أولاد أبناء عقب خلفة أحد أطفال يهال بزران ورعان ولد نسل خلف")
    private static let his = set("له لها عنده عندها"), aged = set("عمره عمرها وعمره وعمرها"), twin = set("توأم توام توأمه توأمان توأمين توم التوأم التوأمان التوأمين"), wished = set("لنا لكم له لها لهم فيه فيها فيهم بعمره عمره بعمرها عمرها بأعمارهم أعمارهم العافية الصحة الخير خير العمر حاله حالها ويا")
    /// «توفي صغير», «مات وعمره سنتين», «بلا ذرية»: how many words, and what they mean.
    static func about(_ t: [Token], _ i: Int) -> (count: Int, kind: Token.Kind)? {
        if let n = childless(t, i) { return (n, .remark(dead: false)) }
        if aged.contains(key(t, i)) { for e in (i + 1)..<(i + 5) where span.contains(key(t, e)) { return (e + 1 - i, .remark(dead: false)) } }
        guard died.contains(key(t, i)) else { return nil }
        var j = i + 1; while too.contains(key(t, j)) { j += 1 }
        if young.contains(key(t, j)) { return (j + 1 - i, .remark(dead: true)) }
        if key(t, j) == "في" || key(t, j) == "من", youth.contains(key(t, j + 1)) { return (j + 2 - i, .remark(dead: true)) }
        if age.contains(key(t, j)) || key(t, j) == "وهو" { for e in (j + 1)..<(j + 5) where span.contains(key(t, e)) { return (e + 1 - i, .remark(dead: true)) } }
        if key(t, j) == "قبل", key(t, j + 1).hasPrefix("ال") || key(t, j + 1) == "ان" { return (min(j + (key(t, j + 1) == "ان" ? 3 : 2), t.count) - i, .remark(dead: true)) }
        if let n = childless(t, j) { return (j + n - i, .remark(dead: true)) }
        for p in Words.childless where key(t, j) == p[0] || key(t, j) == "و" + p[0] { if zip(p.dropFirst(), t.dropFirst(j + 1)).allSatisfy({ $1.isWord && $1.key == $0 }), j + p.count <= t.count { return (j + p.count - i, .remark(dead: true)) } }
        return key(t, i).hasPrefix("مات") ? (1, .dead(.one, before: false)) : nil
    }
    private static func childless(_ t: [Token], _ i: Int) -> Int? {
        var k = key(t, i), j = i + 1; if k.first == "و", k.count > 2 { k.removeFirst() }
        if k == "من", key(t, j) == "غير" { j += 1 } else if not.contains(k), has.contains(key(t, j)) { j += 1 } else if !without.contains(k) && !joined.contains(k) { return nil }
        guard none.contains(key(t, j)), !(k == "لا" && key(t, j) == "احد") else { return nil }
        j += 1; if his.contains(key(t, j)) { j += 1 }
        return j - i
    }
    static func saysDied(_ k: String) -> Bool { died.contains(k) || k == "توفت" }
    /// Does this remark say that nobody stands below him?
    static func saysChildless(_ s: String) -> Bool {
        let w = Letters.words(s); if Words.childless.contains(w) || SpokenRemarks.saysNone(w) { return true }
        let t = w.map { Token(kind: .word, text: $0, key: $0) }; return about(t, 0)?.count == t.count
    }
    /// Does this remark say that he died as a child?
    static func saysYoung(_ s: String) -> Bool {
        let w = Letters.words(s).map(Letters.fold)
        if w.contains(where: { young.contains($0) || youth.contains($0) || ["kucukken", "cocukken", "bebekken", "bebek"].contains($0) }) { return true }
        // «وعمره سنتين», "2 yaşında"
        if let i = w.firstIndex(where: { ["yasinda", "aylikken", "aylik"].contains($0) }), i > 0 { return w[i] != "yasinda" || (Int(w[i - 1]) ?? 99) < 13 }
        return w.contains(where: aged.contains) && w.contains { ["سنتين", "شهر", "شهرين", "اشهر", "شهور", "يوم", "يومين", "ايام", "اسبوع", "اسبوعين", "عامين"].contains($0) }
    }
    /// What God is asked for. Only these: in «عوض الله يزن» the last word is a name.
    private static let asks = ["يحفظ", "يطول", "يطيل", "يخل", "يشفي", "يهدي", "يعاف", "يبارك", "يوفق", "يسعد", "يصلح", "يعط", "يجز", "يرزق", "يستر", "يثبت", "يفرج", "يعين", "يقوي", "يجعل", "يديم", "يكرم", "ينور", "يسهل", "يغني", "يرض"]
    private static func isAsking(_ v: String) -> Bool { asks.contains { v.hasPrefix($0) } && !KnownNames.isKnown(v) }
    /// «الله يشفيه», «الله يطول بعمره ويحفظه»: a wish for somebody alive.
    static func wish(_ t: [Token], _ i: Int) -> Int? {
        guard key(t, i) == "الله" || key(t, i) == "والله", !["عبد", "سيف", "ضيف", "خلف", "عطا", "عون", "جار", "حمد", "نصر", "فتح"].contains(key(t, i - 1)), isAsking(key(t, i + 1)) else { return nil }
        var j = i + 2
        while case let k = key(t, j), wished.contains(k) || k.hasPrefix("وي") && k.count > 4 && !KnownNames.isKnown(k) && !KnownNames.isKnown(String(k.dropFirst())) { j += 1 }
        return j - i
    }
    static func isTwin(_ k: String) -> Bool { twin.contains(k) }
    /// «حسن وحسين توأم» is a remark, «حسن توأم حسين» parts two names, «التوأم حسن وحسين» goes before them.
    static func twins(_ t: [Token], _ i: Int, _ o: inout [Token]) -> Int? {
        guard twin.contains(key(t, i)) else { return nil }
        let before = o.last?.isWord ?? false, after = !key(t, i + 1).isEmpty && !Words.conj.contains(key(t, i + 1))
        o.append(before && after ? Token(kind: .comma) : Token(kind: .remark(dead: false), text: "توأم")); return 1
    }
    /// «سلطان من أم خالد», «سعد أمه نورة»: the words without the mother, and her name.
    static func mother(_ t: [Token]) -> (t: [Token], name: String)? {
        guard t.contains(where: { $0.isWord && Letters.hasArabic($0.text) }), let i = t.indices.dropFirst().first(where: { let k = key(t, $0), n = key(t, $0 + 1); return Words.mother.contains(k) && !n.isEmpty || k == "من" && (n == "ام" && !key(t, $0 + 2).isEmpty || KnownNames.isFemale(n) || ArabicLine.wives.contains(n) && !key(t, $0 + 2).isEmpty) }), t[..<i].contains(where: \.isWord) else { return nil }
        let a = ArabicLine.wives.contains(key(t, i + 1)) ? i + 2 : i + 1, e = t[a...].firstIndex { !$0.isWord } ?? t.count
        return (Array(t[..<i] + t[e...]), Letters.clean(t[a..<e].map(\.text).joined(separator: " ")))
    }

    // MARK: words that end a message
    private static let closing = set("منقول منقوله انتهى انتهت وبس يتبع سلامتكم وسلامتكم دمتم ودمتم مشكورين وشكرا وخلاص"), signed = set("اخوكم أخوكم أختكم ابنكم ولدكم بنتكم محبكم عمكم خالكم والدكم اخوك ابنك محبك كتبه كتبها إعداد بقلم المرسل")
    private static let starts: [[String]] = ["ما قصرت", "ما شاء الله", "ماشاء الله", "تبارك الله", "صححوا", "صلوا على", "وصلوا على", "وصلى الله", "عدلوا لي", "راجعوا", "هذا اللي", "هذي اللي", "والباقي"].map { Letters.words($0) }
    /// Only as the very last line: تمام may be a man, and الكويت a word people sign with.
    private static let last = set("تمام طيب اوكي اوك ok حلو صح خلاص بس نهاية النهاية الكويت السعودية الإمارات قطر البحرين عمان الرياض جدة المدينة الدمام الأحساء الخبر القصيم بريدة عنيزة حائل تبوك أبها نجران الدوحة دبي أبوظبي الشارقة عجمان العين الفجيرة المنامة المحرق مسقط صلالة الجهراء الأحمدي")
    private static let tribes = set("العتيبي المطيري الشمري الدوسري القحطاني الحربي العنزي الغامدي الزهراني السبيعي الهاجري العجمي الرشيدي المري الكعبي المنصوري الظاهري الشامسي الكتبي الفلاسي المهيري الهاملي المزروعي السويدي النعيمي الكندري الشهري الأسمري القرني الخالدي التميمي الشهراني البلوي الجهني السهلي العازمي الفضلي الظفيري المهري الكثيري البوسعيدي الحارثي البلوشي الأنصاري العمري الثقفي المالكي السلمي العمودي الصيعري اليامي الوادعي البقمي العسيري الشريف")
    enum Closing: Equatable { case no, talk, surname(String), unsure }
    /// `titleWords`: the name of the family, if it is known. `end`: nothing but such lines follows.
    static func closing(_ s: String, end: Bool, titleWords: Set<String>, known: (String) -> Bool) -> Closing {
        if SpokenWords.isTalk(s) { return .talk }
        guard s.count < 80, Letters.hasArabic(s) else { return .no }
        let w = Letters.words(s); guard let f = w.first else { return .no }
        if w.allSatisfy({ titleWords.contains($0) && !known($0) }) { return .talk }
        if w.count == 1, closing.contains(f) || f.count > 2 && f.allSatisfy({ $0 == "ه" }) || s.contains("آمين") { return .talk }
        if signed.contains(f), w.count < 6, !s.contains(where: { ":,،".contains($0) }) { return .talk }
        if starts.contains(where: { w.starts(with: $0) || w.count == $0.count && zip(w, $0).allSatisfy { $0.hasPrefix($1) } }) { return .talk }
        if f == "الله" || f == "والله", w.count > 1, isAsking(w[1]), !w.dropFirst().contains(where: known) { return .talk }
        guard end, w.count == 1 else { return .no }
        if tribes.contains(f) { return .surname(Letters.clean(s)) }
        if last.contains(f), !(known(f)) { return .talk }
        return f.hasPrefix("ال") && f.count > 4 && !known(f) ? .unsure : .no
    }

    /// «آل خليفه», «المطوع» behind the lineages: how often each was seen. The reader looks at names without changing itself, so this is kept aside.
    final class Surnames {
        private var seen: [String: (text: String, count: Int)] = [:]
        func add(_ s: String, sure: Bool = true) { let k = Letters.key(s); if k.count > 3 { seen[k] = (seen[k]?.text ?? Letters.clean(s), seen[k, default: ("", 0)].count + (sure ? 1 : 0)) } }
        /// Nearly everybody has the same one.
        var common: String? { let a = seen.values.sorted { ($1.count, $1.text) < ($0.count, $0.text) }; guard let f = a.first, f.count > 0, a.dropFirst().allSatisfy({ $0.count * 3 < f.count }) else { return nil }; return f.text }
    }
}
