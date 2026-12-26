import Foundation

/// Lines with arrows: "Mustafa → Hüseyin, Ali", "Mustafa > Hüseyin > Kemal, Orhan", «ناصر ← راشد، خالد».
/// What stands behind an arrow are the children of the last name in front of it. No name may get lost on the way.
extension TextReader {
    /// "---->", "=>", "==>", ": ->" are one arrow.
    static func oneArrow(_ t: [Token]) -> [Token] {
        guard t.contains(where: \.isArrow) else { return t }
        var o: [Token] = [], i = 0
        while i < t.count {
            var j = i; while j < t.count, t[j].isArrow || t[j].isDash || t[j].isColon { j += 1 }
            if j > i, t[i..<j].contains(where: \.isArrow) { o.append(Token(kind: .arrow, text: "→", blank: true)); i = j } else { o += t[i..<max(j, i + 1)]; i = max(j, i + 1) }
        }
        return o
    }
    /// Does the line hold names we know? Then it was not understood, instead of being without names.
    func holdsNames(_ s: String) -> Bool { Letters.words(s).contains { $0.count > 2 && !Words.prose.contains($0) && !TurkishWords.nobody.contains($0) && known(Letters.key($0)) } }

    mutating func arrows(_ t: [Token], _ m: Mark, _ s: String) {
        func says(_ x: [Token]) -> Bool { x.contains { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) } }
        // "Ali → Can; Veli → Efe": each for itself
        let apart = t.split { if case .comma = $0.kind { return ";؛|".contains($0.text) && !$0.text.isEmpty }; return false }.map(Array.init)
        if apart.count > 1, apart.allSatisfy({ $0.contains(where: \.isArrow) }) { for x in apart { arrows(x, m, s) }; return }
        var p = t.split(omittingEmptySubsequences: false, whereSeparator: \.isArrow).map(Array.init)
        // an arrow in front is a mark of a list, one at the end announces the lines below
        while let f = p.first, !says(f), p.count > 1 { p.removeFirst() }
        var open = false; while let l = p.last, !says(l), p.count > 1 { p.removeLast(); open = true }
        p.removeAll { !says($0) }
        guard let head = p.first else { return }
        if p.count == 1 { if open { withColon(head, [], m, s) } else if let c = head.firstIndex(where: \.isColon), c > 0 { withColon(Array(head[..<c]), Array(head[(c + 1)...]), m, s) } else { plain(head, m, s) }; return }
        if kidsWord(head) != nil, p.count == 2 { withColon(head, p[1], m, s); return }
        let names = p.map { chunks($0) }
        func one(_ c: [Chunk]) -> Mention? { if c.count == 1, case .person(let p) = c[0] { return p }; return nil }
        // from father to son: Nasuh > Raşit > Fatih
        let line = names.compactMap(one)
        // below somebody the line starts with his child, unless every line tells the whole way from the top
        var look = self, up = look.father(look.enter(m)).id; let below = up != nil
        while let q = up, let f = line.first { if Letters.key(reading.entries[q].name) == f.key { break }; up = reading.entries[q].father }
        if !open, line.count == p.count, !below || up != nil { var c = line.last!; c.up = line.dropLast().reversed(); _ = enter(m); push(m, add(c, below: nil)); return }
        // «Mustafa, Hüseyin → Kemal»: whose son?
        guard let first = one(names[0]) else { skip(s, .unclear); return }
        wholeWay = p.count > 2; defer { wholeWay = false }
        var made = heading(first, p[1], m, Words.Kids(form: .possessive), explicit: false)
        for x in p.dropFirst(2) {
            guard let f = made.last else { skip(x.map(\.text).joined(separator: " "), .noPlace); continue }
            made = list(x, father: f, line: x.map(\.text).joined(separator: " "))
        }
        if open, let f = made.last { push(m, f, open: true) }
    }
}
