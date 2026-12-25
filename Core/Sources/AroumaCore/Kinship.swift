import Foundation

/// What one person is to another: the way up to the ancestor they share and down again, and the words for it.
///
/// The words speak to the first person ("your uncle"). Relations through a daughter of the tree get their own words («خالك», "dayınız").
public struct Kinship: Hashable, Sendable {
    public let me: Person.ID, other: Person.ID
    /// The nearest ancestor of both; one of the two when he is the other's forefather.
    public let ancestor: Person.ID
    /// Me, my father, … up to and with the shared ancestor.
    public let up: [Person.ID]
    /// The shared ancestor, … down to the other person.
    public let down: [Person.ID]
    /// The way of the golden thread: me … shared ancestor … other.
    public var path: [Person.ID] { up + down.dropFirst() }
    public var stepsUp: Int { up.count - 1 }
    public var stepsDown: Int { down.count - 1 }
    /// For sorting: nearest first.
    public var distance: Int { stepsUp + stepsDown }

    private let names: [String], upSex: [Sex], downNames: [String], downSex: [Sex], branch: String, lateAncestor: Bool, lateOther: Bool
    private let ancestorLine: [Language: String], otherLine: [Language: String], meLine: [Language: String]

    public init?(_ me: Person.ID, _ other: Person.ID, in f: Family) {
        guard let a = f[me], let b = f[other] else { return nil }
        let x = [a] + f.ancestors(of: me), y = [b] + f.ancestors(of: other)
        let at = Dictionary(x.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { p, _ in p })
        guard let d = y.firstIndex(where: { at[$0.id] != nil }), let u = at[y[d].id] else { return nil }
        self.me = me; self.other = other; ancestor = y[d].id
        up = x[...u].map(\.id); down = y[...d].reversed().map(\.id)
        names = x[...u].map(\.name); upSex = x[...u].map(\.sex); downNames = y[...d].reversed().map(\.name); downSex = y[...d].reversed().map(\.sex)
        branch = f.mainBranch(of: other)?.name ?? ""
        lateAncestor = y[d].passedAway; lateOther = b.passedAway
        func line(_ id: Person.ID) -> [Language: String] { Dictionary(uniqueKeysWithValues: Language.allCases.map { l in (l, id == f.rootID ? f.founder : Lineage.text(id, in: f, l, names: l == .ar ? (id == me ? 3 : 2) : 2)) }) }
        ancestorLine = line(ancestor); otherLine = line(other); meLine = line(me)
    }

    // MARK: words
    /// «ابن عمّك», "amcanızın oğlu", "your cousin". Starts small; use `Grammar.sentence` at the start of a line.
    public func title(_ l: Language) -> String {
        switch l { case .ar: return arabic; case .tr: return turkish; case .en: return english }
    }
    /// More exact where it helps: «عمّك، أخو والدك», "Amcanız, babanızın kardeşi".
    public func detailed(_ l: Language, withName: Bool = false) -> String {
        let t = Grammar.sentence(title(l), l); guard let e = explanation(l, withName: withName) else { return t }
        return t + (l == .ar ? "، " : ", ") + e
    }
    /// «أخو والدك سعد», "babanızın kardeşi"; nil when the title says it all.
    private func explanation(_ l: Language, withName: Bool) -> String? {
        guard stepsUp == 2, stepsDown == 1 else { return nil }
        let f = upSex[1] == .male, s = downSex.last! == .male, n = names[1]
        switch l {
        case .ar: return (s ? "أخو " : "أخت ") + (f ? "والدك" : "والدتك") + (withName ? " " + Grammar.afterNoun(n) : "")
        case .tr: return withName ? "\(f ? "babanız" : "anneniz") \(Turkish.genitive(n)) kardeşi" : "\(f ? "babanızın" : "annenizin") kardeşi"
        case .en: return "your \(f ? "father" : "mother")’s \(s ? "brother" : "sister")"
        }
    }
    /// Title of the page: «راشد عمّك، أخو والدك سعد», "Raşit, babanızın kardeşi", "Rashid is your uncle".
    public func headline(_ l: Language) -> String {
        let n = downNames.last!
        if distance == 0 { return Text3(ar: "هذا أنت", tr: "Bu sizsiniz", en: "This is you")[l] }
        switch l {
        case .ar: return "\(n) \(title(.ar))" + (explanation(.ar, withName: true).map { "، " + $0 } ?? "")
        case .tr: return "\(n), \(explanation(.tr, withName: false) ?? title(.tr))"
        case .en: return "\(n) is \(title(.en))"
        }
    }
    /// «ناصر بن حمد، رحمه الله: جدّك، ووالد راشد». Nil when one of the two is the forefather of the other.
    public func meeting(_ l: Language) -> String? {
        guard stepsUp > 0, stepsDown > 0 else { return nil }
        let f = upSex.last! == .male, n = ancestorLine[l]! + (lateAncestor ? Text3(ar: f ? "، رحمه الله" : "، رحمها الله", tr: ", rahmetli", en: ", deceased")[l] : "")
        let to = downNames.last!, viaFather = downSex[downSex.count - 2] == .male
        switch l {
        case .ar:
            if stepsUp == stepsDown { return "\(n): " + (stepsUp == 1 ? (f ? "والدكما" : "والدتكما") : stepsUp == 2 ? (f ? "جدّكما" : "جدّتكما") : f ? "من أجدادكما" : "من جدّاتكما") }
            let w = stepsDown == 1 ? (f ? "والد" : "والدة") : stepsDown == 2 ? (f ? "جدّ" : "جدّة") : stepsDown == 3 ? (f ? "جدّ " : "جدّة ") + (viaFather ? "والد" : "والدة") : f ? "من أجداد" : "من جدّات"
            return "\(n): \(Kinship.forefather(upSex, .ar))، و\(w) \(Grammar.afterNoun(to))"
        case .tr:
            if stepsUp == stepsDown { return "\(n): ikinizin de \(stepsUp == 1 ? (f ? "babası" : "annesi") : stepsUp == 2 ? (f ? "dedesi" : "büyükannesi") : "atası")" }
            let w = stepsDown == 1 ? (f ? "babası" : "annesi") : stepsDown == 2 ? (f ? "dedesi" : "büyükannesi") : stepsDown == 3 ? (viaFather ? "babasının " : "annesinin ") + (f ? "dedesi" : "büyükannesi") : "atası"
            return "\(n): sizin \(stepsUp > 4 ? "\(stepsUp) kuşak önceki atanız" : Kinship.forefather(upSex, .tr)), onun \(w)"
        case .en:
            if stepsUp == stepsDown { return "\(n): \(stepsUp == 1 ? (f ? "father" : "mother") : Kinship.great(stepsUp - 2) + (f ? "grandfather" : "grandmother")) of you both" }
            let w = stepsDown == 1 ? (f ? "father" : "mother") : Kinship.great(stepsDown - 2) + (f ? "grandfather" : "grandmother")
            return "\(n): \(Kinship.forefather(upSex, .en)), and \(to)’s \(w)"
        }
    }
    /// «عبدالله بن سعد بن ناصر», the full names for the page.
    public func names(_ l: Language) -> (me: String, other: String, ancestor: String) { (meLine[l]!, otherLine[l]! + (lateOther ? Text3(ar: downSex.last! == .male ? "، رحمه الله" : "، رحمها الله", tr: ", rahmetli", en: ", deceased")[l] : ""), ancestorLine[l]!) }

    private static func great(_ n: Int) -> String { String(repeating: "great-", count: max(0, n)) }
    /// Father, grandfather, … `s`: sexes from me up to him.
    private static func forefather(_ s: [Sex], _ l: Language) -> String {
        let n = s.count - 1, m = s.last! == .male, viaMother = s.count > 1 && s[1] == .female
        switch l {
        case .ar:
            switch n {
            case 0: return "أنت"
            case 1: return m ? "والدك" : "والدتك"
            case 2: return (m ? "جدّك" : "جدّتك") + (viaMother ? " لأمك" : "")
            case 3: return (m ? "جدّ" : "جدّة") + (viaMother ? " والدتك" : " والدك")
            case 4: return (m ? "جدّ" : "جدّة") + (s[2] == .male ? " جدّك" : " جدّتك")
            default: return (m ? "من أجدادك" : "من جدّاتك") + "، قبلك ب" + (n <= 10 ? "\(["", "", "", "", "", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة", "عشرة"][n]) أجيال" : Grammar.count(n, .generation, .ar))
            }
        case .tr:
            switch n {
            case 0: return "siz"
            case 1: return m ? "babanız" : "anneniz"
            case 2: return m ? (viaMother ? "anne tarafından dedeniz" : "dedeniz") : (viaMother ? "anneanneniz" : "babaanneniz")
            case 3: return (viaMother ? "annenizin " : "babanızın ") + (m ? "dedesi" : "büyükannesi")
            case 4: return (s[2] == .male ? "dedenizin " : "büyükannenizin ") + (m ? "dedesi" : "büyükannesi")
            default: return "atalarınızdan, \(n) kuşak önce"
            }
        case .en: return n == 0 ? "you" : n == 1 ? (m ? "your father" : "your mother") : "your " + great(n - 2) + (m ? "grandfather" : "grandmother") + (viaMother && n == 2 ? " on your mother’s side" : "")
        }
    }

    private var arabic: String {
        let u = stepsUp, d = stepsDown, m = downSex.last! == .male
        if d == 0 { return Kinship.forefather(upSex, .ar) }
        let child = m ? "ابن " : "ابنة "
        // my own line downwards
        if u == 0 {
            if d == 1 { return m ? "ابنك" : "ابنتك" }
            let first = downSex[2] == .male ? "حفيدك" : "حفيدتك"
            return d == 2 ? first : d == 3 ? child + first : d == 4 ? (m ? "حفيد " : "حفيدة ") + first : "من ذريتك"
        }
        if u == 1 {
            if d == 1 { return m ? "أخوك" : "أختك" }
            let s = downSex[1] == .male ? "أخيك" : "أختك"
            return d == 2 ? child + s : d == 3 ? (m ? "حفيد " : "حفيدة ") + s : "من ذرية " + s
        }
        // the brother or sister of my father, his father, …
        let father = upSex[u - 1] == .male, uncle = downSex[1] == .male
        let base: String
        switch u {
        case 2: base = father ? (uncle ? "عمّك" : "عمّتك") : (uncle ? "خالك" : "خالتك")
        case 3: base = (father ? (uncle ? "عمّ " : "عمّة ") : (uncle ? "خال " : "خالة ")) + (upSex[1] == .male ? "والدك" : "والدتك")
        case 4: base = (father ? (uncle ? "عمّ " : "عمّة ") : (uncle ? "خال " : "خالة ")) + (upSex[2] == .male ? "جدّك" : "جدّتك")
        default: base = ""
        }
        if !base.isEmpty {
            if d == 1 { return base }
            if d == 2 { return child + base }
            if d == 3, u <= 3 { return child + (downSex[2] == .male ? "ابن " : "ابنة ") + base }
        }
        // the brother or sister of a forefather is an uncle of the line, never a son of an uncle
        if d == 1 { return father ? (uncle ? "من أعمام أجدادك" : "من عمّات أجدادك") : (uncle ? "من أخوال أجدادك" : "من خالات أجدادك") }
        // further away nobody counts the steps any more
        if upSex.dropFirst().dropLast().allSatisfy({ $0 == .male }), downSex.dropFirst().dropLast().allSatisfy({ $0 == .male }) { return m ? "من أبناء عمومتك" : "من بنات عمومتك" }
        return m ? "من أقاربك" : "من قريباتك"
    }
    private var turkish: String {
        let u = stepsUp, d = stepsDown, m = downSex.last! == .male
        if d == 0 { return Kinship.forefather(upSex, .tr) }
        let child = m ? "oğlu" : "kızı"
        if u == 0 {
            switch d { case 1: return m ? "oğlunuz" : "kızınız"; case 2: return "torununuz"; case 3: return "torununuzun " + child; case 4: return "torununuzun torunu"; default: return "soyunuzdan" }
        }
        if u == 1 { switch d { case 1: return m ? "kardeşiniz" : "kız kardeşiniz"; case 2: return "yeğeniniz"; case 3: return "yeğeninizin " + child; default: return "kardeşinizin soyundan" } }
        let father = upSex[u - 1] == .male, uncle = downSex[1] == .male
        let word = father ? (uncle ? "amca" : "hala") : (uncle ? "dayı" : "teyze"), his = father ? (uncle ? "amcası" : "halası") : (uncle ? "dayısı" : "teyzesi")
        if u == 2 {
            let g = word + (word == "dayı" ? "nızın " : word == "teyze" ? "nizin " : "nızın ")
            switch d { case 1: return word + (word == "teyze" ? "niz" : "nız"); case 2: return g + child; case 3: return g + "torunu"; case 4: return g + "torununun " + child; default: return word + " soyundan" }
        }
        let whose = u == 3 ? (upSex[1] == .male ? "babanızın " : "annenizin ") : u == 4 ? (upSex[2] == .male ? "dedenizin " : "büyükannenizin ") : ""
        if !whose.isEmpty {
            switch d { case 1: return whose + his; case 2: return whose + his + "nın " .turkishFit(his) + child; case 3 where u == 3: return whose + his + "nın ".turkishFit(his) + "torunu"; default: break }
        }
        if d == 1 { return uncle ? "atalarınızdan birinin kardeşi" : "atalarınızdan birinin kız kardeşi" }
        return upSex.dropFirst().dropLast().allSatisfy({ $0 == .male }) && downSex.dropFirst().dropLast().allSatisfy({ $0 == .male }) ? "amca soyundan" : "akrabanız"
    }
    private var english: String {
        let u = stepsUp, d = stepsDown, m = downSex.last! == .male
        if d == 0 { return Kinship.forefather(upSex, .en) }
        if u == 0 { return d == 1 ? (m ? "your son" : "your daughter") : "your " + Kinship.great(d - 2) + (m ? "grandson" : "granddaughter") }
        if u == 1 { return d == 1 ? (m ? "your brother" : "your sister") : "your " + Kinship.great(d - 2) + (m ? "nephew" : "niece") }
        if d == 1, u > 4 { return m ? "a brother of one of your forefathers" : "a sister of one of your forefathers" }
        if d == 1 { return u == 2 ? (m ? "your uncle" : "your aunt") : u == 3 ? "your \(upSex[1] == .male ? "father" : "mother")’s \(m ? "uncle" : "aunt")" : "your \(upSex[2] == .male ? "grandfather" : "grandmother")’s \(m ? "uncle" : "aunt")" }
        if u == 2 { return d == 2 ? "your cousin" : d == 3 ? "your cousin’s \(m ? "son" : "daughter")" : "a grandchild of your cousin".fallback(d > 4, "a descendant of your cousin") }
        if d == 2 { return u == 3 ? "your \(upSex[1] == .male ? "father" : "mother")’s cousin" : "your \(upSex[2] == .male ? "grandfather" : "grandmother")’s cousin".fallback(u > 4, "a distant cousin") }
        if u == d { return "your \(["", "", "", "second", "third", "fourth", "fifth"][min(u, 6)]) cousin".fallback(u > 6, "a distant cousin") }
        return "a distant cousin"
    }
    /// «من أبناء عمومتك · فرع علي»: for far relatives the branch says more than the word.
    public func inList(_ l: Language) -> String {
        let far = stepsUp >= 3 && stepsDown >= 3 && !(stepsUp == 3 && stepsDown == 3) || stepsUp > 4 || (stepsUp == 4 && stepsDown > 2)
        let t = title(l); guard far, !branch.isEmpty else { return t }
        return t + " · " + Lineage.branchName(branch, l)
    }
}

private extension String {
    /// Genitive of a possessive: amcası → amcasının, dayısı → dayısının, teyzesi → teyzesinin.
    func turkishFit(_ w: String) -> String { w.hasSuffix("i") ? "nin " : "nın " }
    func fallback(_ use: Bool, _ s: String) -> String { use ? s : self }
}
