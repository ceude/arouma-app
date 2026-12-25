import Foundation

/// Counting and joining words correctly in the three languages.
public enum Grammar {
    public enum Noun: Sendable { case name, son, daughter, girl, line, generation, branch, change, grandchild, question }
    /// `object`: after a verb («أضف اسمين»), `subject`: everywhere else («اسمان»).
    public enum Role: Sendable { case subject, object }

    private struct Forms { let one, oneAcc, dual, dualAcc, plural, many, hundred: String; var feminine = false }
    private static func forms(_ n: Noun) -> Forms {
        switch n {
        case .name: return Forms(one: "اسم", oneAcc: "اسمًا", dual: "اسمان", dualAcc: "اسمين", plural: "أسماء", many: "اسمًا", hundred: "اسم")
        case .son: return Forms(one: "ابن", oneAcc: "ابنًا", dual: "ابنان", dualAcc: "ابنين", plural: "أبناء", many: "ابنًا", hundred: "ابن")
        case .daughter: return Forms(one: "ابنة", oneAcc: "ابنة", dual: "ابنتان", dualAcc: "ابنتين", plural: "بنات", many: "ابنة", hundred: "ابنة", feminine: true)
        case .girl: return Forms(one: "بنت", oneAcc: "بنتًا", dual: "بنتان", dualAcc: "بنتين", plural: "بنات", many: "بنتًا", hundred: "بنت", feminine: true)
        case .line: return Forms(one: "سطر", oneAcc: "سطرًا", dual: "سطران", dualAcc: "سطرين", plural: "أسطر", many: "سطرًا", hundred: "سطر")
        case .generation: return Forms(one: "جيل", oneAcc: "جيلًا", dual: "جيلان", dualAcc: "جيلين", plural: "أجيال", many: "جيلًا", hundred: "جيل")
        case .branch: return Forms(one: "فرع", oneAcc: "فرعًا", dual: "فرعان", dualAcc: "فرعين", plural: "فروع", many: "فرعًا", hundred: "فرع")
        case .change: return Forms(one: "تغيير", oneAcc: "تغييرًا", dual: "تغييران", dualAcc: "تغييرين", plural: "تغييرات", many: "تغييرًا", hundred: "تغيير")
        case .grandchild: return Forms(one: "حفيد", oneAcc: "حفيدًا", dual: "حفيدان", dualAcc: "حفيدين", plural: "أحفاد", many: "حفيدًا", hundred: "حفيد")
        case .question: return Forms(one: "سؤال", oneAcc: "سؤالًا", dual: "سؤالان", dualAcc: "سؤالين", plural: "أسئلة", many: "سؤالًا", hundred: "سؤال")
        }
    }

    /// «اسم واحد», «اسمان», «3 أسماء», «23 اسمًا», «300 اسم»; "23 isim"; "23 names".
    public static func count(_ n: Int, _ noun: Noun, _ l: Language, role: Role = .subject, digits: Digits = .western) -> String {
        switch l {
        case .ar:
            let f = forms(noun)
            switch n {
            case 0: return "لا " + f.plural
            case 1: return role == .subject ? f.one + (f.feminine ? " واحدة" : " واحد") : f.oneAcc + (f.feminine ? " واحدة" : " واحدًا")
            case 2: return role == .subject ? f.dual : f.dualAcc
            default:
                let m = n % 100
                return digits.string(n) + " " + ((3...10).contains(m) ? f.plural : m >= 11 ? f.many : f.hundred)
            }
        case .tr:
            let w: String
            switch noun { case .name: w = "isim"; case .son: w = "oğul"; case .daughter, .girl: w = "kız"; case .line: w = "satır"; case .generation: w = "kuşak"; case .branch: w = "dal"; case .change: w = "değişiklik"; case .grandchild: w = "torun"; case .question: w = "soru" }
            return "\(n) \(w)"
        case .en:
            let w: String
            switch noun { case .name: w = "name"; case .son: w = "son"; case .daughter, .girl: w = "daughter"; case .line: w = "line"; case .generation: w = "generation"; case .branch: return n == 1 ? "1 branch" : "\(n) branches"; case .change: w = "change"; case .question: w = "question"; case .grandchild: return n == 1 ? "1 grandchild" : "\(n) grandchildren" }
            return "\(n) \(w)" + (n == 1 ? "" : "s")
        }
    }

    /// The first letter large, as at the start of a line (Turkish: i → İ).
    public static func sentence(_ s: String, _ l: Language) -> String {
        guard l != .ar, let f = s.first else { return s }
        return (l == .tr && f == "i" ? "İ" : l == .tr && f == "ı" ? "I" : String(f).uppercased()) + s.dropFirst()
    }
    /// Small numbers in words, larger ones in digits: «تسعة», "altı", "six".
    public static func numberWord(_ n: Int, _ l: Language) -> String {
        let w: [String]
        switch l {
        case .ar: w = ["", "واحد", "اثنان", "ثلاثة", "أربعة", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة", "عشرة"]
        case .tr: w = ["", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz", "on"]
        case .en: w = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        }
        return (1...10).contains(n) ? w[n] : String(n)
    }
    /// «الجيل الثالث», "3. kuşak", "3rd generation"
    public static func generation(_ n: Int, _ l: Language) -> String {
        switch l {
        case .ar:
            let w = ["", "الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع", "الثامن", "التاسع", "العاشر", "الحادي عشر", "الثاني عشر"]
            return "الجيل " + ((1...12).contains(n) ? w[n] : String(n))
        case .tr: return "\(n). kuşak"
        case .en: return ordinal(n) + " generation"
        }
    }
    static func ordinal(_ n: Int) -> String { let t = n % 100, u = n % 10; return "\(n)" + ((11...13).contains(t) ? "th" : u == 1 ? "st" : u == 2 ? "nd" : u == 3 ? "rd" : "th") }

    /// «عبدالله وزايد وناصر», "Abdullah, Ziya ve Nasuh", "A, B and C"
    public static func list(_ a: [String], _ l: Language) -> String {
        guard a.count > 1 else { return a.first ?? "" }
        switch l {
        case .ar: return a.count > 6 ? a.joined(separator: "، ") : a.joined(separator: " و")
        case .tr: return a.dropLast().joined(separator: ", ") + " ve " + a.last!
        case .en: return a.dropLast().joined(separator: ", ") + " and " + a.last!
        }
    }
    /// «3 أبناء وابنتان», "3 oğlu, 2 kızı var", "3 sons, 2 daughters"
    public static func children(sons: Int, daughters: Int, _ l: Language) -> String {
        if sons + daughters == 0 { return Text3(ar: "بلا أبناء بعد", tr: "Henüz çocuk yok", en: "No children yet")[l] }
        switch l {
        case .ar:
            // after «و» the word «واحد» would sound odd: «ابنان وابنة»
            let s = sons == 1 && daughters > 0 ? "ابن" : count(sons, .son, .ar), d = daughters == 1 && sons > 0 ? "ابنة" : count(daughters, .daughter, .ar)
            return sons == 0 ? d : daughters == 0 ? s : s + " و" + d
        case .tr: return (sons == 0 ? "\(daughters) kızı" : daughters == 0 ? "\(sons) oğlu" : "\(sons) oğlu, \(daughters) kızı") + " var"
        case .en: return [sons > 0 ? count(sons, .son, .en) : "", daughters > 0 ? count(daughters, .daughter, .en) : ""].filter { !$0.isEmpty }.joined(separator: ", ")
        }
    }
    /// «لعمر», «للبراء»: the preposition is written together with the name and swallows the alif of the article.
    public static func arabicTo(_ name: String) -> String {
        let f = Letters.fold(name), article = f.hasPrefix("ال") && !["الياس", "اليسع", "الهام", "الين", "الما"].contains(String(f.split(separator: " ").first ?? "")) && name.hasPrefix("ال")
        return Letters.hasArabic(name) ? (article ? "لل" + name.dropFirst(2) : "ل" + afterNoun(name)) : "ل\u{0640} " + name
    }
    /// After a noun or «بن»: «أبناء أبي فهد», «ذرية أبي فهد». All other names stay as they are.
    public static func afterNoun(_ name: String) -> String {
        // compared letter by letter: a list of thousands of long lineages comes through here
        var i = name.unicodeScalars.makeIterator(); guard let a = i.next()?.value, a == 0x0623 || a == 0x0627, let b = i.next()?.value, i.next()?.value == 0x0648, i.next()?.value == 0x20 else { return name }
        return b == 0x0628 ? (a == 0x0623 ? "أبي " : "ابي ") + String(name.unicodeScalars.dropFirst(4)) : name
    }
    /// The way back, before a text is read: «فهد بن أبي فهد» is the son of «أبو فهد». Only behind a word that asks for it: «أبي فهد» alone may be "my father Fahd". The length stays the same.
    static func beforeNoun(_ text: String) -> String {
        guard text.contains(" أبي ") || text.contains(" ابي ") else { return text }
        return text.replacingOccurrences(of: "(^|[^\\p{L}])(بن|ابن|إبن|بنت|ابنة|أبناء|ابناء|أولاد|اولاد|عيال|بنو|بنات|ذرية|ذريه|فرع) ([أا])بي (?=\\p{L})", with: "$1$2 $3بو ", options: .regularExpression)
    }
    /// "Warif Family" for "The Warif Family", after "the".
    public static func withoutThe(_ title: String) -> String { title.lowercased().hasPrefix("the ") ? String(title.dropFirst(4)) : title }
    /// Is this the name of a woman, as far as the list of names knows? For the endings of Arabic verbs only.
    public static func isWoman(_ name: String) -> Bool {
        let first = Letters.fold(name).split(separator: " ").first.map(String.init) ?? ""
        return ["ام", "امي", "العمه", "عمتي", "الخاله", "خالتي", "الجده", "جدتي", "اختي"].contains(first) || KnownNames.isFemale(Letters.key(Lineage.firstName(of: name)))
    }
    /// Line under a father's name when daughters are only counted: «وله ابنتان», «وله ٣ بنات».
    public static func daughtersNote(_ n: Int, father: Sex, _ l: Language, digits: Digits) -> String {
        guard n > 0 else { return "" }
        switch l {
        case .ar: return (father == .male ? "وله " : "ولها ") + (n == 1 ? "ابنة" : n == 2 ? "ابنتان" : count(n, .girl, .ar, digits: digits))
        case .tr: return "\(n) kızı var"
        case .en: return count(n, .daughter, .en)
        }
    }
}

/// Turkish endings after a proper name.
public enum Turkish {
    /// Arabic words with a soft end: Kemal’in, Makbul’ün, Sabahat’in.
    private static let soft: Set<String> = Set("kemal cemal celal bilal hilal nihal iclal ikbal iqbal talal meral zuhal visal ihlal helal zülal neval nevval şevval emsal misal timsal meal celâl cidal kıtal hayal nakkal resul rasul makbul mahsul meşgul mahmul menkul usul vusul kabul betul mesul".split(separator: " ").map { Letters.fold(String($0)) })
    private static func isSoft(_ word: String) -> Bool {
        let w = Letters.fold(word); if soft.contains(w) || soft.contains(where: { $0.count > 4 && w.hasSuffix($0) }) { return true }          // Abdülcelal, Nurnihal
        return w.count > 5 && (w.hasSuffix("ahat") || w.hasSuffix("aat"))
    }
    private static func vowel(_ name: String) -> (Character, Bool)? {
        let w = name.lowercased(with: Locale(identifier: "tr_TR")); var last: Character?
        for c in w { if "aeıioöuüâîû".contains(c) { last = c } }
        guard var v = last, let e = w.last else { return nil }
        if v == "â" { v = "a" } else if v == "î" { v = "i" } else if v == "û" { v = "u" }
        if let word = w.split(separator: " ").last, isSoft(String(word)) { v = v == "u" ? "ü" : "e" }
        return (v, "aeıioöuüâîû".contains(e))
    }
    /// Nasuh’un, Ali’nin, Kemal’in
    public static func genitive(_ name: String) -> String {
        guard let (v, open) = vowel(name) else { return name }
        let e: String; switch v { case "a", "ı": e = "ın"; case "e", "i": e = "in"; case "o", "u": e = "un"; default: e = "ün" }
        return name + "’" + (open ? "n" : "") + e
    }
    /// Ömer’e, Nasuh’a, Ali’ye
    public static func dative(_ name: String) -> String {
        guard let (v, open) = vowel(name) else { return name }
        return name + "’" + (open ? "y" : "") + ("aıou".contains(v) ? "a" : "e")
    }
}

/// «راشد بن ناصر بن حمد» and its sisters.
public enum Lineage {
    static let sonWords: Set<String> = ["بن", "ابن"]
    /// The first name in a full name: «حمد بن راشد» → حمد, "Hamdi Çınar" with the title "Çınar Ailesi" → Hamdi, "Osman oğlu Hüseyin" → Hüseyin. More about it in `FounderName`.
    public static func firstName(of full: String, title: String = "") -> String { FounderName(full, title: title).name }
    /// "Mehmet Yılmaz" of the "Yılmaz Ailesi" or the "Yılmazlar" without the name of the family. "Deli Hasan" of the "Hasanlar" keeps his: the family is called after him.
    static func withoutSurname(_ w: [String], _ title: String) -> [String] {
        guard w.count > 1, let s = surname(title) else { return w }
        let f = w.map { Letters.words($0).joined() }, t = Letters.words(s).joined(); var n = 0
        if let k = (1..<w.count).first(where: { f.suffix($0).joined() == t }) { n = k } else if let l = f.last, l.count > 2 {
            if t.hasPrefix(l) || (l.hasSuffix("oglu") && t.hasPrefix(l.dropLast(2) + "ullari")) { n = 1 }
            if n == 1, KnownNames.isKnown(Letters.key(w.last!)), !surnamesToo.contains(l) { return w }
        }
        // what is left must be a name, not only what he was called: Deli, Kara. Hacı and Gazi are names too, in front of a word that is only a surname
        let house = !KnownNames.isKnown(Letters.key(w.last!)) || surnamesToo.contains(f.last!)
        return n == 0 || f.dropLast(n).allSatisfy({ (nicknames.contains($0) || Letters.titles.contains($0)) && !(house && KnownNames.isKnown($0)) }) ? w : Array(w.dropLast(n))
    }
    private static let nicknames: Set<String> = Set("deli kara koca molla topal uzun kısa sarı ak akça küçük büyük kör sağır çolak kambur köse kel şişman gavur imam hafız çavuş onbaşı usta aşık derviş seyit pir gazi kadı bey ağa paşa efendi dede baba cin çil tek tatar arap kürt çerkez laz yörük türkmen göçmen muhacir dellal çoban demirci kahya muhtar tüccar".split(separator: " ").map { Letters.fold(String($0)) })
    /// First names that are common as names of families too: "Mehmet Yılmaz" of the "Yılmazlar".
    private static let surnamesToo: Set<String> = Set("yılmaz kaya demir şahin aslan arslan doğan çınar özcan aydın polat yalçın bulut yavuz tekin güven toprak coşkun tuna duran dursun güngör bayram yıldız ünal turan turhan yüksel gül kahraman korkut yiğit ışık erdem erdoğan çetin deniz altan akın bilgin karahan orhan özgür poyraz durmuş satılmış tunç şen kurt koç oğuz ateş güneş uysal soylu keskin ergün yaşar tamer savaş barış uğur temel bilge sönmez türkan özkan erkan alp alper ertürk timur taner gürsel şenol".split(separator: " ").map { Letters.fold(String($0)) })
    /// "Çınar Ailesi" → Çınar; "The Smith Family" → Smith; nil for Arabic titles.
    public static func surname(_ title: String) -> String? {
        guard !Letters.hasArabic(title) else { return nil }
        let w = Letters.clean(title).split(separator: " ").map(String.init).filter { !["ailesi", "aile", "sulalesi", "soyu", "family", "the", "house", "of", "soyagaci", "hanedani"].contains(Letters.fold($0)) }
        return w.isEmpty ? nil : w.joined(separator: " ")
    }
    /// How the family stands after a name in Arabic: «آل وارف».
    static func arabicFamily(_ title: String) -> String {
        var w = Letters.clean(title).split(separator: " ").map(String.init)
        while w.count > 1, ["عايله", "اسره", "ذريه", "شجره"].contains(Letters.fold(w[0])) { w.removeFirst() }
        return w.joined(separator: " ")
    }

    /// Joins a name with the names of his fathers in the way of its letters and language.
    public static func join(_ names: [String], sexes: [Sex], _ l: Language) -> String {
        guard let first = names.first else { return "" }
        if Letters.hasArabic(first) { var s = first; for i in names.indices.dropFirst() { s += (sexes[i - 1] == .female ? " بنت " : " بن ") + Grammar.afterNoun(names[i]) }; return s }
        switch l {
        case .tr: var s = ""; for i in names.indices.reversed() { s += names[i]; if i > 0 { s += sexes[i - 1] == .female ? " kızı " : " oğlu " } }; return s
        case .en: var s = first; for i in names.indices.dropFirst() { s += (sexes[i - 1] == .female ? " daughter of " : " son of ") + names[i] }; return s
        case .ar: var s = first; for i in names.indices.dropFirst() { s += (sexes[i - 1] == .female ? " bint " : " bin ") + names[i] }; return s
        }
    }
    /// The person with up to `names - 1` fathers. `family`: the family name is added at the end.
    public static func text(_ id: Person.ID, in f: Family, _ l: Language, names: Int = 3, family: Bool = false) -> String {
        guard let p = f[id] else { return "" }
        let chain = [p] + f.ancestors(of: id).prefix(max(0, names - 1))
        var s = join(chain.map(\.name), sexes: chain.map(\.sex), l)
        if family {
            if Letters.hasArabic(p.name) { let t = Letters.hasArabic(f.title) ? arabicFamily(f.title) : ""; if !t.isEmpty { s += " " + t } }
            else if let t = surname(f.title) { s += " " + t }
        }
        return s
    }
    /// Lineage for a list of people with the same name: two fathers, more where two lines would read the same; the oldest ancestor is left out when the line is long enough without him.
    public static func distinct(_ ids: [Person.ID], in f: Family, _ l: Language) -> [Person.ID: String] {
        var o: [Person.ID: String] = [:], n: [Person.ID: Int] = [:]
        for i in ids { let a = f.ancestors(of: i).count + 1; n[i] = a > 3 ? min(a - 1, 3) : a }
        for _ in 0..<40 {
            var seen: [String: [Person.ID]] = [:]
            for i in ids { let t = text(i, in: f, l, names: n[i]!); o[i] = t; seen[t, default: []].append(i) }
            var more = false
            for (_, g) in seen where g.count > 1 { for i in g where n[i]! <= f.ancestors(of: i).count { n[i]! += 1; more = true } }
            if !more { break }
        }
        return o
    }
    /// «أبناء راشد بن ناصر», "Nasuh oğlu Raşit’in çocukları", "Children of Rashid son of Nasir"
    public static func childrenHeading(of id: Person.ID, in f: Family, _ l: Language) -> String {
        let t = id == f.rootID ? f.founder : text(id, in: f, l, names: 2)
        switch l { case .ar: return "أبناء " + Grammar.afterNoun(t); case .tr: return Turkish.genitive(t) + " çocukları"; case .en: return "Children of " + t }
    }
    /// «فرع ناصر», "Nasuh’un dalı", "Nasir’s branch"
    public static func branchName(_ name: String, _ l: Language) -> String {
        switch l { case .ar: return "فرع " + Grammar.afterNoun(name); case .tr: return Turkish.genitive(name) + " dalı"; case .en: return name + "’s branch" }
    }
}
