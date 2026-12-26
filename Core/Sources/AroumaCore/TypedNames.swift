import Foundation

/// One name out of the field on the page "add names".
public struct TypedName: Hashable, Sendable {
    public var name: String
    /// Said («بنت», "kızı") or certain from the name, for men too; nil: nothing known.
    public var sex: Sex?
    public var passedAway = false, birth: LifeDate?, death: LifeDate?, mother: String?, note = ""
    /// «سعد بن خالد» on the page of خالد's father: he belongs below this brother.
    public var below: Person.ID?
    /// «سعد بن تركي», and nobody here is called تركي: the father that was written. The page has to say so and adds nothing.
    public var foreign: String?
}

/// Reads what somebody types below a father. People write there the way they speak: «عبدالله وفهد», «هيا بنت محمد», «ناصر الله يرحمه», "Ali ve Veli", "Ahmet Yılmaz".
/// Nothing that was typed is ever dropped: what is not understood stays in the name.
public enum TypedNames {
    public static func read(_ text: String, below father: Person.ID, in f: Family) -> [TypedName] {
        let r = TextReader(family: f, spaced: .oneName); var o: [TypedName] = [], p = pieces(text, r), twins: String?
        // «توأم: طلال وفيصل»: said about all that follow
        if p.count > 2, twin.contains(Letters.words(words(p[0])).joined(separator: " ")) { twins = words(p.removeFirst()) }
        for t in p {
            if let n = one(t, r, father, f) { o.append(n) } else if !o.isEmpty { note(t, &o[o.count - 1]) }
        }
        if let twins { for i in o.indices where o[i].note.isEmpty { o[i].note = twins } }
        return o
    }
    /// «سعد راشد ناصر» without a sign between them: the single names, if they can be brothers.
    public static func apart(_ text: String, below father: Person.ID, in f: Family) -> [String]? {
        let r = TextReader(family: f, spaced: .oneName)
        guard let p = pieces(text, r).only, case .spaced(let u) = r.chunk(p), !isLineage(u, father, f) else { return nil }
        return u
    }

    private static let twin: Set<String> = ["توام", "التوام", "توامان", "ikiz", "ikizler", "twins"]
    /// "oğlum Murat", «ابني محمد»: who is speaking, not his name.
    private static let mine: [String: Sex] = ["oglum": .male, "kizim": .female, "ابني": .male, "ولدي": .male, "بنتي": .female, "ابنتي": .female]
    /// Wishes that follow «رحمه الله» and are no names.
    private static let wishes = try! NSRegularExpression(pattern: "\\s*(رحمة\\s+واسعة|و?[أا]سكنه\\S*\\s+فسيح\\s+جنات\\S*|وغفر\\s+له\\S*|وجعل\\s+مثواه\\S*\\s+الجنة|وطي?ب\\s+ثراه\\S*)")
    private static func pieces(_ text: String, _ r: TextReader) -> [[Token]] {
        wishes.stringByReplacingMatches(in: Letters.plain(text), range: NSRange(location: 0, length: Letters.plain(text).utf16.count), withTemplate: "").split(whereSeparator: \.isNewline).flatMap { l -> [[Token]] in
            let m = TextReader.Mark(String(l)), whole = m.style == .letter && Letters.words(String(l)).first.map(Letters.titles.contains) ?? false          // «د. سلطان» is no list with letters
            return r.pieces(r.tokenizer.tokens(TextReader.withoutCommaBeforeFather(whole ? String(l) : m.rest)))
        }
    }
    private static func isFather(_ n: String, _ id: Person.ID, _ f: Family) -> Bool { f[id].map { Letters.key($0.name) == Letters.key(n) } ?? false }
    /// «خالد محمد العتيبي»: every word behind the first is his father, one of the ancestors or the family. Turkish families do not write the father like that.
    private static func isLineage(_ u: [String], _ id: Person.ID, _ f: Family) -> Bool {
        guard u.count > 1, isFather(u[1], id, f), Letters.hasArabic(u[1]) else { return false }
        let known = Set((f.ancestors(of: id).map(\.name) + [f.title, f.founder]).flatMap { Letters.words($0).map(Letters.key) }); return u.dropFirst(2).allSatisfy { Letters.words($0).map(Letters.key).allSatisfy(known.contains) }
    }
    private static func words(_ t: [Token]) -> String { Letters.clean(t.map { if case .group = $0.kind { return "(" + $0.text + ")" }; return $0.text }.joined(separator: " ")) }

    private static func one(_ t: [Token], _ r: TextReader, _ father: Person.ID, _ f: Family) -> TypedName? {
        if t.count > 1, let a = t.first, a.isWord, let s = mine[a.key], var n = one(Array(t.dropFirst()), r, father, f) { n.sex = s; return n }
        let whole = words(t); var n: TypedName
        switch r.chunk(t) {
        case .person(let m), .sibling(let m):
            n = TypedName(name: m.name, sex: m.sex, passedAway: m.dead || m.death != nil, birth: m.birth, death: m.death, mother: m.mother, note: m.note)
            if let c = m.called { n.name += " " + c; n.note = n.note == c ? "" : ["، ", ", "].reduce(n.note) { $0.replacingOccurrences(of: c + $1, with: "").replacingOccurrences(of: $1 + c, with: "") } }          // «حصة أم خالد» stays the name
            if let a = t.first, a.isWord, a.text.count == 1, Letters.titles.contains(a.key), t.count > 1 { n.name = a.text + ". " + n.name }          // «د. محمد»
            if let u = m.up.first, !isFather(u.name, father, f) {
                // somebody else's child: a grandson goes below his own father, anybody else is asked about
                let k = f.children(of: father).filter { Letters.key($0.name) == Letters.key(u.name) }
                if let b = k.only, m.up.count < 2 || isFather(m.up[1].name, father, f) { n.below = b.id } else { n.foreign = u.name; n.name = words(t.filter { if case .word = $0.kind { return true }; return false }) }
            }
        case .spaced(let u): n = TypedName(name: isLineage(u, father, f) ? u[0] : whole)          // «خالد محمد العتيبي» below محمد
        case .mother, .wife, .prose: n = TypedName(name: whole)
        case .nothing: return nil
        }
        n.name = Letters.cased(n.name, f.language); guard Letters.hasLetter(n.name) else { return nil }
        if n.sex == nil { let k = Letters.key(n.name), first = k.split(separator: " ").first.map(String.init) ?? k; if KnownNames.isFemale(k) { n.sex = .female } else if !KnownNames.isUnclear(k), KnownNames.isKnown(k) || KnownNames.isKnown(first) { n.sex = .male } }
        return n
    }
    /// «راشد، رحمه الله»: said about the name before.
    private static func note(_ t: [Token], _ n: inout TypedName) {
        for x in t { switch x.kind {
        case .dead(.one, _): n.passedAway = true
        case .born(let d): n.birth = n.birth ?? d
        case .died(let d): n.death = n.death ?? d; n.passedAway = true
        case .date(let d): if n.passedAway { n.death = n.death ?? d } else { n.birth = n.birth ?? d }
        case .remark(let dead): n.note = Letters.noted(n.note, x.text); if dead { n.passedAway = true }
        default: break
        } }
    }
}

/// What is typed on that page and is more than a row of names.
public enum TypedSentence: Sendable {
    /// «خالد وعياله سالم وسعد», "Ahmet, oğlu Ali", «ماجد بن خالد وأخوه بندر»: as the reader of lists understands it. With questions it belongs on the page of pasted lists.
    case people(ImportProposal)
    /// «ما عنده عيال», "çocuğu yok"
    case childless
    /// «زوجته نورة», "eşi Fatma"
    case wife
    /// «ما أدري», "bilmiyorum"
    case unknown
}

extension TypedNames {
    private static func keys(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.key(String($0)) }) }
    private static func whole(_ s: String) -> Set<String> { Set(s.split(separator: "|").map { Letters.words(String($0)).map(Letters.key).joined(separator: " ") }) }
    /// Words for relatives that show that somebody speaks and does not only write down names.
    private static let kin = keys("عياله عيالها أولاده أولادها أبناؤه أبناءه أبنائه بناته بناتها ولده ولدها ابنه ابنها بنته ابنته أخوه أخوها أخته إخوانه إخوته أخواته زوجته زوجها حرمته مرته أخوي أخي أختي عنده عندها وله ولها له çocukları çocuğu oğulları oğlu kızı kızları kardeşi kardeşleri abisi ablası eşi hanımı karısı kocası ablam abim ağabeyim abiciğim kardeşim eniştem gelinim children sons daughters son daughter brother sister wife husband")
    private static let none = whole("ما عنده|ما عندها|ما عنده عيال|ما عنده أولاد|ما عندها عيال|ما له عيال|ليس له أبناء|ليس له أولاد|ليس لها أبناء|لا يوجد|لا يوجد أبناء|لا أبناء|بدون أبناء|بدون عيال|لم ينجب|لم تنجب|yok|çocuğu yok|çocukları yok|çocuk yok|çocuğu olmadı|çocuksuz|no children|none")
    private static let unknown = whole("ما أدري|ما أعرف|لا أعرف|لا أدري|مدري|ما أذكر|لا أذكر|bilmiyorum|bilmiyoruz|bilinmiyor|hatırlamıyorum|bilmem|i don't know|don't know|unknown|not known")
    /// Nil: only names, `read` is the more careful one there.
    public static func sentence(_ text: String, below father: Person.ID, in f: Family) -> TypedSentence? {
        let w = Letters.words(text).map(Letters.key), all = w.joined(separator: " "); guard !w.isEmpty else { return nil }
        if none.contains(all) { return .childless }; if unknown.contains(all) { return .unknown }
        guard w.contains(where: { kin.contains($0) || $0.hasPrefix("و") && kin.contains(String($0.dropFirst())) }) else { return nil }
        let p = ImportProposal(text: text, into: f, childrenOf: father)
        if p.additions.isEmpty, p.questions.isEmpty { return p.skipped.contains { $0.reason == .wife } ? .wife : p.alreadyThere.isEmpty ? .childless : nil }
        // «خالد بن سعد» and the like stay with `read`, which knows this page better
        let plain = read(text, below: father, in: f), same = plain.map { Letters.key($0.name) } == p.additions.map { Letters.key($0.name) }
        return plain.contains { $0.below != nil || $0.foreign != nil } && plain.count == 1 || same && p.additions.allSatisfy { $0.place == .under(father) } ? nil : .people(p)
    }
}
