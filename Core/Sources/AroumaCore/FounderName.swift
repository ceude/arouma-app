import Foundation

/// What was typed for the oldest ancestor, taken apart: «المرحوم الشيخ محمد بن سعود العتيبي» is محمد, "Osman oğlu Hacı Hüseyin Yılmaz" is Hacı Hüseyin.
/// The plate keeps every word that belongs to him; words of mercy become `passedAway`, because the artwork writes them itself.
public struct FounderName: Hashable, Sendable {
    /// His own name, for the tree.
    public let name: String
    /// What stands on his plate.
    public let plate: String
    /// «الشيخ», «د.»: stands on the plate only. A Turkish Hacı or Deli belongs to the name.
    public let title: String
    /// The text says so: المرحوم, رحمه الله, rahmetli, †, ت 1405.
    public let passedAway: Bool
    public let sex: Sex
    public let birth: LifeDate?, death: LifeDate?
    /// The fathers that were named with him, nearest first.
    public let fathers: [String]
    /// The words of the plate in front of the name and behind it.
    let before: [String], after: [String]

    /// `family`: the name of the family, so that "Mehmet Yılmaz" of the "Yılmaz Ailesi" is Mehmet.
    public init(_ typed: String, title family: String = "", _ language: Language? = nil) {
        let all = FounderName.words(typed), ar = Letters.hasArabic(typed)
        var w: [String] = [], late = false, i = 0; let f = all.map(FounderName.key)
        func match(_ list: [[String]]) -> Int? { list.first { p in i + p.count <= f.count && zip(p, f[i...]).allSatisfy(==) }?.count }
        while i < all.count {
            if let n = match(FounderName.mercy) { late = true; i += n; continue }
            if let n = match(Words.wishes) { i += n; continue }
            let bare = all[i].filter { !"†✝".contains($0) }; if bare != all[i] { late = true }; if !bare.isEmpty { w.append(bare) }; i += 1
        }
        if !w.contains(where: Letters.hasLetter) { w = all }          // only «المرحوم»: better than nothing
        w.removeAll { $0.allSatisfy { "()[]{}".contains($0) } }
        let gap = w.joined().reduce(0) { $0 + ($1 == "(" ? 1 : $1 == ")" ? -1 : 0) }; if gap > 0, !w.isEmpty { w[w.count - 1] += ")" }          // «محمد (أبو خالد رحمه الله)»
        // «جدي سعود», "Dedemiz Hacı Osman", «الاسم: سعود» say who he is to the writer, and that has no place on the wall
        var k = w.map(FounderName.key), drop = 0
        for j in k.indices.dropLast() { if FounderName.ofWriter.contains(k[j]) || (ar && j > 0 && drop == j && FounderName.elder.contains(k[j])) { drop = j + 1 } else if !FounderName.elder.contains(k[j]) { break } }
        w.removeFirst(drop); k.removeFirst(drop)
        // dates, telephone numbers and everything in brackets belong to the plate, never to the name
        var open = 0; var usable: [Bool] = []
        for x in w { open += x.filter { "([{".contains($0) }.count; usable.append(open == 0 && Letters.hasLetter(x) && !x.contains(where: \.isNumber)); open = max(0, open - x.filter { ")]}".contains($0) }.count) }
        let end = usable.firstIndex(of: false).flatMap { $0 == 0 ? nil : $0 } ?? w.count
        var a = 0, b = end, up: [[String]] = [], woman = false

        if ar {
            // the titles in front, as long as a name of his own is left behind them
            while a + 1 < end, FounderName.titles.contains(k[a]) || (a > 0 && FounderName.elder.contains(k[a])), !FounderName.links.contains(k[a + 1]) { if FounderName.womanWords.contains(k[a]) { woman = true }; a += 1 }
            let link = k[a..<end].firstIndex { FounderName.links.contains($0) }.flatMap { $0 > a ? $0 : nil }
            if let l = link {
                b = l; if ["بنت", "ابنه"].contains(k[l]) { woman = true }
                for s in k.indices[l..<end].split(whereSeparator: { FounderName.links.contains(k[$0]) }) { var q = Array(s); while q.count > 1, FounderName.titles.contains(k[q[0]]) { q.removeFirst() }; up.append(q.prefix(FounderName.length(q.map { k[$0] })).map { w[$0] }) }
            } else if a > 0, FounderName.isFamily(Array(k[a..<end]), family) { a -= 1 }          // «الشيخ العتيبي»: nobody knows more
            else { b = a + FounderName.length(Array(k[a..<end])) }
        } else {
            let t = k[..<end].lastIndex { $0 == Words.turkishSon || $0 == Words.turkishDaughter }, comma = w[..<end].firstIndex { $0.hasSuffix(",") }
            if let l = t, l > 0, l + 1 < end {                                                     // the father stands first
                a = l + 1; woman = k[l] == Words.turkishDaughter
                up = k.indices[..<l].split { [Words.turkishSon, Words.turkishDaughter].contains(k[$0]) }.reversed().map { $0.map { FounderName.withoutEnding(w[$0]) } }
            } else if let l = t, let c = comma, c + 1 < l { b = c + 1; woman = k[l] == Words.turkishDaughter; up = [w[(c + 1)..<l].map(FounderName.withoutEnding)] }          // "Hüseyin, Osman oğlu"
            else {
                for j in k.indices[..<end] where j > 0 && j + 1 < end {
                    let two = ["son", "daughter"].contains(k[j]) && k[j + 1] == "of" && j + 2 < end
                    guard two || ["bin", "ibn", "ibni", "ben", "bint", "binti"].contains(k[j]) else { continue }
                    b = j; woman = ["daughter", "bint", "binti"].contains(k[j])
                    up = k.indices[(two ? j + 2 : j + 1)..<end].split { ["bin", "ibn", "ibni", "ben", "bint", "binti", "son", "daughter", "of"].contains(k[$0]) }.map { s in Lineage.withoutSurname(s.map { w[$0] }, family) }
                    break
                }
            }
            b = a + Lineage.withoutSurname(Array(w[a..<b]), family).count
        }
        func tidy(_ x: [String]) -> String { x.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,،:;؛-–—/")) }
        name = tidy(Array(w[a..<b])); before = Array(w[..<a]); after = Array(w[b...]); plate = tidy(w); fathers = up.map { String(Grammar.beforeNoun(" بن " + tidy($0)).dropFirst(4)) }.filter { !$0.isEmpty }
        title = ar ? w[..<a].filter { let x = FounderName.key($0); return FounderName.titles.contains(x) && !FounderName.kin.contains(x) }.joined(separator: " ") : ""
        // «محمد العتيبي (١٣٢٠هـ - ١٤٠٠هـ)»
        var from: LifeDate?, to: LifeDate?
        if typed.contains(where: \.isNumber) {
            func look(_ t: [Token]) { for x in t { switch x.kind { case .group(let g): look(g); case .born(let d): from = from ?? d; case .died(let d): to = to ?? d; default: break } } }
            look(Tokenizer(language: language ?? (ar ? .ar : .tr), known: { _ in false }).tokens(Letters.plain(typed)))
        }
        birth = from; death = to; passedAway = late || to != nil || k.contains { ["الشهيد", "sehit"].contains($0) }
        let own = Letters.key(name); sex = woman || k[a..<b].first == "ام" || KnownNames.isFemale(own) ? .female : .male
    }

    /// The name and the plate after he was given another name on the page "Edit". What still stands on the plate is not written twice: «أحمد بن سعود العتيبي» replaces «محمد بن سعود العتيبي».
    static func renamed(_ plate: String, from old: String, to typed: String, title family: String) -> (name: String, plate: String, passedAway: Bool) {
        let t = FounderName(typed, title: family), p = FounderName(plate, title: family); var front = p.before, back = p.after
        if Letters.key(p.name) != Letters.key(old) {          // an older version of the app had put «المرحوم» or "Deli" into the tree
            let w = FounderName.words(plate), o = Letters.words(old), k = w.map(key)
            guard let i = w.indices.first(where: { $0 + o.count <= k.count && Array(k[$0..<($0 + o.count)]) == o }) else { return (t.name, plate.isEmpty ? t.plate : plate, t.passedAway) }
            front = Array(w[..<i]).filter { !mercy.contains([key($0)]) }; back = Array(w[(i + o.count)...])
        }
        func same(_ a: ArraySlice<String>, _ b: ArraySlice<String>) -> Bool { a.map(key) == b.map(key) }
        // the name of the family behind the fathers
        let last = back.lastIndex { links.contains(key($0)) || ["bin", "ibn", "bint"].contains(key($0)) }
        let house = last.map { l in Array(back[(l + 1)...].dropFirst(Letters.hasArabic(plate) ? length(back[(l + 1)...].map(key)) : 1)) } ?? back
        var new = t.before + words(t.name) + t.after
        let k = stride(from: min(new.count, back.count), to: 0, by: -1).first { same(new.suffix($0), back.prefix($0)) } ?? 0
        if !t.fathers.isEmpty {
            let titles = t.before.isEmpty || !Letters.hasArabic(typed) ? p.title.split(separator: " ").map(String.init) : []
            let tail = k > 0 ? Array(back.dropFirst(k)) : !house.isEmpty && same(new.suffix(house.count), house[...]) ? [] : house
            return (t.name, (titles + new + tail).joined(separator: " "), t.passedAway)
        }
        if k > 0 { if k < new.count { new.removeLast(k) } else { back.removeFirst(k) } }
        else if new.count > house.count, !house.isEmpty, same(new.suffix(house.count), house[...]) { new.removeLast(house.count) }
        if let j = stride(from: min(new.count - 1, front.count), to: 0, by: -1).first(where: { same(new.prefix($0), front.suffix($0)) }) { new.removeFirst(j) }
        var own = new; if Letters.hasArabic(typed) { while own.count > 1, titles.contains(key(own[0])) { own.removeFirst() } }
        return (own.joined(separator: " "), (front + new + back).joined(separator: " "), t.passedAway)
    }

    /// His father, with everything that is known about him: «سعود العتيبي» out of «محمد بن سعود العتيبي».
    func father(title family: String) -> FounderName {
        guard let l = after.first.map(FounderName.key), FounderName.links.contains(l) || ["bin", "ibn", "ibni", "ben", "son"].contains(l) else { return FounderName(Lineage.join(fathers, sexes: fathers.map { _ in .male }, .tr), title: family) }
        return FounderName(after.dropFirst(l == "son" ? 2 : 1).joined(separator: " "), title: family)
    }
    func person(_ id: Person.ID, passedAway late: Bool) -> Person { Person(id: id, name: name, sex: sex, passedAway: late || passedAway, birth: birth, death: death) }

    // MARK: words
    /// Cut at blanks, without the number of a list in front; «د.محمد» and «الشيخ/محمد» are two words.
    static func words(_ s: String) -> [String] {
        let c = Letters.clean(s), i = c.firstIndex { $0.isLetter || "†✝".contains($0) } ?? c.startIndex, head = c[..<i]
        var t = String(c[i...]); if head.contains("("), let j = t.firstIndex(of: ")"), !t[..<j].contains("(") { t.remove(at: j) }          // (1) or (سعود)
        var o: [String] = []
        for w in t.split(separator: " ") { var x = ""; for (j, c) in w.enumerated() { x.append(c); if "./".contains(c), j + 1 < w.count, x.contains(where: \.isLetter), w.dropFirst(j + 1).first!.isLetter { o.append(x); x = "" } }; o.append(x) }
        return o
    }
    private static func key(_ w: String) -> String { Letters.words(w).joined() }
    /// «Osman’ın oğlu Hüseyin»
    private static func withoutEnding(_ w: String) -> String { w.firstIndex { "’'‘`´ʼ".contains($0) }.map { String(w[..<$0]) } ?? w }

    private static let mercy: [[String]] = (Words.deadBefore + Words.deadOne).filter { $0 != ["رحمه"] }.sorted { $0.count > $1.count }          // «رحمة» is also a name
    static let links: Set<String> = ["بن", "ابن", "بنت", "ابنه", "ولد"]
    /// Who he is to the writer.
    private static let ofWriter = set("جدي جدنا جدتي جدتنا ابوي ابونا والدي والدنا والدتي عمي عمنا خالي خالنا اخوي اسمه اسمها الاسم اسم dedem dedemiz dedemin dedemizin babam babamız babamın babamızın amcam amcamız dayım dayımız ninem ninemiz annem annemiz atam atamız ceddimiz büyükdedem büyükdedemiz kurucumuz adı ismi grandfather grandpa father ancestor forefather founder")
    private static let elder = set("الأكبر الكبير الأول المؤسس الأقدم en eski büyük ilk my our the great oldest first")
    private static let kin = set("الجد الجدة العم العمة الخال الخالة الوالد الوالدة الأب المؤسس جد جدة عم خال الأخ")
    static let titles: Set<String> = Letters.titles.union(kin).union(set("الشهيد الأميرة الدكتورة دكتورة الأستاذة أستاذ أستاذة مهندس المهندسة حاجة المعلم معلم الملا ملا القاضي قاضي الإمام الملك السلطان الوجيه المستشار المحامي البروفيسور بروفيسور اللواء العميد العقيد المقدم الرائد النقيب الملازم الفريق العمدة سمو سماحة"))
    private static let womanWords = set("الجدة العمة الخالة الوالدة جدة الأميرة الشيخة الدكتورة دكتورة الأستاذة أستاذة المهندسة السيدة الحاجة حاجة")
    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    /// «العتيبي»: only the name of a family, nobody's own name.
    private static func isFamily(_ k: [String], _ family: String) -> Bool { k.count == 1 && (Letters.words(Lineage.arabicFamily(family)).contains(k[0]) || (k[0].hasPrefix("ال") && k[0].hasSuffix("ي") && k[0].count > 4 && !KnownNames.isKnown(k[0]))) }
    /// Words of the first name in a full name: عبد الرحمن, أبو عبد الله, سيف الإسلام, زين العابدين, عبد رب النبي.
    static func length(_ k: [String]) -> Int {
        var n = 1
        while n < k.count, ["عبد", "ابو", "ابي", "ام", "ذو", "ذي"].contains(k[n - 1]) || ["الدين", "الله", "الاسلام", "الدوله", "العابدين", "العارفين", "الهدي", "الزمان", "النبي", "الرسول", "العرب", "النساء", "النسا", "البنين"].contains(k[n]) { n += 1 }
        return n
    }
}
