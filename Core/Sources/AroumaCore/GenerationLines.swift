import Foundation

/// Titles over whole generations: "1. kuşak: Mustafa", "2.KUŞAK", "III. nesil - …", "Generation 2: …", «الجيل 2: …».
/// The number belongs to the generation, it does not count the names.
extension TextReader {
    mutating func generationLine(_ s: String) -> Bool {
        // most lines have no such word near their start
        guard Letters.words(String(s.prefix(48))).contains(where: { Words.generation.contains($0) || TurkishWords.generation.contains($0) }) else { return false }
        let t = tokenizer.tokens(s); var i = 0
        func isSign(_ k: Int) -> Bool { k < t.count && (t[k].isSeparator || t[k].isColon) }
        func number(_ k: Int) -> Int? {
            guard k < t.count else { return nil }
            if t[k].isNumber { return Int(t[k].text).flatMap { (1...40).contains($0) ? $0 : nil } }
            guard t[k].isWord else { return nil }
            return ["i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii"].firstIndex(of: t[k].key).map { $0 + 1 } ?? TableReader.generation([t[k].key])
        }
        func isWord(_ k: Int) -> Bool { k < t.count && t[k].isWord && (Words.generation.contains(t[k].key) || TurkishWords.generation.contains(t[k].key)) }
        while i < t.count, isSign(i) { i += 1 }
        var g: Int?, end = i, sure = true
        if let n = number(i) {
            var k = i + 1; if k < t.count, ["st", "nd", "rd", "th", "inci", "nci"].contains(t[k].key) { k += 1 }
            let sign = isSign(k); while isSign(k), !t[k].isColon { k += 1 }
            guard isWord(k) else { return false }
            g = n; end = k + 1
            // "3 kuşak …" can count them
            sure = sign || k > i + 1 || !t[i].isNumber || end == t.count || t[end].isColon || t[end].isDash
        } else if isWord(i), let n = number(i + 1) { g = n; end = i + 2; if end < t.count, case .stop = t[end].kind { end += 1 } }
        guard let g, sure else { return false }
        // «الجيل الثالث من العائلة»
        let rest = Array(t[end...].drop { $0.isSeparator || $0.isColon })
        if let f = rest.first, f.isWord, Words.fill[f.key] != nil || Words.prose.contains(f.key) { return false }
        stack = []; generation = g
        // "Kurucu: Mehmet / 1. kuşak: Ali, Osman": his sons
        let founder = g == 1 ? reading.entries.only.flatMap { $0.isReference || $0.father != nil ? nil : $0 } : nil, n = reading.entries.count
        if rest.contains(where: { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }) { tell(rest, Mark(""), s) }
        if let f = founder, case let l = reading.entries[n...], !l.isEmpty, l.allSatisfy({ $0.father == nil && !$0.isReference && Letters.key($0.name) != Letters.key(f.name) }) { for e in l { reading.entries[e.id].father = f.id; reading.peers[e.id] = nil } }
        return true
    }
    /// "3. kuşak: Kemal (Hüseyin), Yusuf (Ali)": in brackets stands the father, if he is one of the generation before.
    func fatherInBrackets(_ t: [Token]) -> [Token] {
        let t = t.map { x -> Token in
            // "Emre (babası Kemal)"
            guard case .group(let y) = x.kind, y.count > 1, y.count < 4, y.allSatisfy(\.isWord), y[0].key == "babasi" else { return x }
            var o = x; o.kind = .group(y.dropFirst() + [Token(kind: .word, text: "oğlu", key: Words.turkishSon, blank: true)]); return o
        }
        guard let g = generation, let before = ofGeneration[g - 1] else { return t }
        let names = Set(before.map { Letters.key(reading.entries[$0].name) })
        return t.enumerated().map { i, x in
            guard i > 0, case .group(let y) = x.kind, y.allSatisfy(\.isWord), names.contains(Letters.key(y.map(\.text).joined(separator: " "))) else { return x }
            var o = x; let arabic = Letters.hasArabic(y[0].text), girl = t[i - 1].isWord && KnownNames.isFemale(t[i - 1].key)
            let w = arabic ? (girl ? "بنت" : "بن") : girl ? "kızı" : "oğlu", join = Token(kind: .word, text: w, key: Letters.fold(w), blank: true)
            o.kind = .group(arabic ? [join] + y : y + [join]); return o
        }
    }
}
