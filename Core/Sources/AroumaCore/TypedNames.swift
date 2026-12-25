import Foundation

/// One name out of the field on the page "add names".
public struct TypedName: Hashable, Sendable {
    public var name: String
    /// Said («بنت», "kızı") or certain from the name, for men too; nil: nothing known.
    public var sex: Sex?
    public var passedAway = false, birth: LifeDate?, death: LifeDate?, mother: String?, note = ""
}

/// Reads what somebody types below a father. People write there the way they speak: «عبدالله وفهد», «هيا بنت محمد», «ناصر الله يرحمه», "Ali ve Veli", "Ahmet Yılmaz".
/// Nothing that was typed is ever dropped: what is not understood stays in the name.
public enum TypedNames {
    public static func read(_ text: String, below father: Person.ID, in f: Family) -> [TypedName] {
        let r = TextReader(family: f, spaced: .oneName); var o: [TypedName] = []
        for t in pieces(text, r) {
            if let n = one(t, r, father, f) { o.append(n) } else if !o.isEmpty { note(t, &o[o.count - 1]) }
        }
        return o
    }
    /// «سعد راشد ناصر» without a sign between them: the single names, if they can be brothers.
    public static func apart(_ text: String, below father: Person.ID, in f: Family) -> [String]? {
        let r = TextReader(family: f, spaced: .oneName)
        guard let p = pieces(text, r).only, case .spaced(let u) = r.chunk(p), !isFather(u[1], father, f) else { return nil }
        return u
    }

    private static func pieces(_ text: String, _ r: TextReader) -> [[Token]] {
        Letters.plain(text).split(whereSeparator: \.isNewline).flatMap { l -> [[Token]] in
            let m = TextReader.Mark(String(l)), whole = m.style == .letter && Letters.words(String(l)).first.map(Letters.titles.contains) ?? false          // «د. سلطان» is no list with letters
            return r.pieces(r.tokenizer.tokens(TextReader.withoutCommaBeforeFather(whole ? String(l) : m.rest)))
        }
    }
    private static func isFather(_ n: String, _ id: Person.ID, _ f: Family) -> Bool { f[id].map { Letters.key($0.name) == Letters.key(n) } ?? false }
    private static func words(_ t: [Token]) -> String { Letters.clean(t.map { if case .group = $0.kind { return "(" + $0.text + ")" }; return $0.text }.joined(separator: " ")) }

    private static func one(_ t: [Token], _ r: TextReader, _ father: Person.ID, _ f: Family) -> TypedName? {
        let whole = words(t); var n: TypedName
        switch r.chunk(t) {
        case .person(let m), .sibling(let m):
            n = TypedName(name: m.name, sex: m.sex, passedAway: m.dead || m.death != nil, birth: m.birth, death: m.death, mother: m.mother, note: m.note)
            if let c = m.called { n.name += " " + c; n.note = n.note == c ? "" : n.note.replacingOccurrences(of: c + "، ", with: "").replacingOccurrences(of: "، " + c, with: "") }          // «حصة أم خالد» stays the name
            if let a = t.first, a.isWord, a.text.count == 1, Letters.titles.contains(a.key), t.count > 1 { n.name = a.text + ". " + n.name }          // «د. محمد»
            if let u = m.up.first, !isFather(u.name, father, f) { n.name = words(t.filter { if case .word = $0.kind { return true }; return false }) }          // somebody else's child: as it was written
        case .spaced(let u): n = TypedName(name: isFather(u[1], father, f) ? u[0] : whole)          // «خالد محمد العتيبي» below محمد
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
        case .remark(let dead): n.note += (n.note.isEmpty ? "" : "، ") + x.text; if dead { n.passedAway = true }
        default: break
        } }
    }
}
