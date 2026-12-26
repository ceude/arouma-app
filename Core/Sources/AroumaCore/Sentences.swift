import Foundation

/// Several statements on one line: "Ali'nin çocukları Can ve Cem. Can'ın çocukları Efe ve Ada.", «علي عنده فايز ومحمد وفايز عنده علي ومحمد عنده سعد».
extension TextReader {
    /// "Mehmet 'in çocukları", "Ali nin çocukları": the ending belongs to the name.
    static func withEndings(_ t0: [Token]) -> [Token] {
        var t = t0, i = 1
        while i + 1 < t.count {
            if t[i].isWord, ["in", "un", "nin", "nun"].contains(t[i].key), t[i - 1].isWord, !t[i - 1].genitive, t[i + 1].isNumber || t[i + 1].isWord && (Words.turkishKid.contains(t[i + 1].key) || Words.turkishOrder.contains(t[i + 1].key) || TurkishWords.numbers[t[i + 1].key] != nil || Words.kids[t[i + 1].key]?.form == .possessive) { t[i - 1].genitive = true; t.remove(at: i) } else { i += 1 }
        }
        return t
    }
    /// The line is cut where a sentence begins with somebody's children, or, without any sign, where a name of the line comes again and his children are told.
    /// A name that comes for the first time stays where it is: «علي عنده فايز ومحمد عنده سعد» makes محمد a son of علي.
    func statements(_ t: [Token]) -> [[Token]] {
        func isKid(_ i: Int) -> Bool { i < t.count && t[i].isWord && (Words.turkishKid.contains(t[i].key) || Words.kids[t[i].key] != nil) }
        guard t.count > 4, let first = t.indices.first(where: isKid) else { return [t] }
        func bare(_ x: Token) -> String { x.key.first == "و" && conjunction(x) ? String(x.key.dropFirst()) : x.key }
        func counts(_ i: Int) -> Bool { t[i].isNumber || t[i].isWord && (TurkishWords.numbers[t[i].key] != nil || Words.turkishOrder.contains(t[i].key)) }
        /// "Can'ın çocukları", «فايز عنده», «سعد بن علي عياله», "Nihat'ın iki oğlu": the length of the name.
        func subject(_ i: Int) -> (n: Int, lineage: Bool)? {
            var n = 0, names = 1
            while i + n < t.count, names < 4, t[i + n].isWord, !isKid(i + n) || n > 0 && Words.sonJoin.contains(t[i + n].key), n == 0 || !conjunction(t[i + n]) {
                n += 1; names = Words.sonJoin.contains(t[i + n - 1].key) ? 1 : names + 1
                var j = i + n; if t[j - 1].genitive { while j < t.count, counts(j) { j += 1 } }
                if j < t.count, t[j].key == "babasi", t[j - 1].genitive { return (n, false) }          // "Rasim'in babası Hurşit"
                if isKid(j), !(Words.sonJoin.contains(t[j].key)) { return t[i + n - 1].genitive || Words.kids[t[j].key]?.form == .possessive && Letters.hasArabic(t[j].text) && t[(j + 1)...].contains(where: \.isWord) ? (n, t[i..<(i + n)].dropFirst().contains { Words.sonJoin.contains($0.key) }) : nil }
            }
            return nil
        }
        /// "Kazım'ın 3 oğlu 2 kızı vardı": the names have not been told yet.
        func names(in r: Range<Int>) -> Bool { guard let k = r.last(where: isKid) else { return false }; return t[(k + 1)..<r.upperBound].contains { $0.isWord && !Words.turkishWere.contains($0.key) && !TurkishWords.were.contains($0.key) } }
        /// "M. Ali", "1. çocuğu": no end of a sentence.
        func isEnd(_ i: Int) -> Bool { guard i > 1, case .stop = t[i - 1].kind, t[i - 1].text == "." else { return false }; return !(t[i - 2].isNumber || t[i - 2].isWord && (t[i - 2].key.count < 2 || ["dr", "prof", "doc", "av", "hz", "yrd", "op", "muh"].contains(t[i - 2].key))) }
        /// "Cemal evlenmedi.": a sentence that only says something about somebody the line has named.
        func isAbout(_ i: Int, _ seen: Set<String>) -> Bool {
            let end = t[i...].firstIndex { if case .stop = $0.kind { return true }; return false } ?? t.count, x = t[i..<end]
            return seen.contains(bare(t[i])) && !x.contains { $0.isSeparator || $0.isColon } && x.filter(\.isWord).count == 1 && x.count > 1
        }
        var cuts: [Int] = [], seen: Set<String> = [], from = first + 1, i = 1
        while i < t.count {
            defer { i += 1 }
            guard t[i].isWord else { continue }
            let stop = isEnd(i), start = cuts.last ?? 0; var sign = false; if case .comma = t[i - 1].kind { sign = true }
            if stop, i > start + 1, Words.kids[t[i].key].map({ $0.form != .construct && !$0.grand }) ?? ([Words.turkishSon, Words.turkishDaughter].contains(t[i].key) && i + 1 < t.count && t[i + 1].isWord), !names(in: start..<i) { cuts.append(i); from = i + 1; continue }
            if stop, Words.kids[t[i].key]?.form == .construct, i + 1 < t.count, t[i + 1].isWord, t[start..<i].contains(where: { Words.kids[$0.key] != nil }) { cuts.append(i); from = i + 2; continue }
            if stop, i > first, isAbout(i, seen) { cuts.append(i); from = i; continue }
            guard i > first || stop, let s = subject(i) else { if i >= from { seen.insert(bare(t[i])) }; continue }
            let one = s.lineage ? bare(t[i]) : ([bare(t[i])] + t[(i + 1)..<(i + s.n)].map(\.key)).joined(separator: " "), loose = !stop && !sign && (t[i - 1].genitive || isKid(i - 1))
            let known = seen.contains(one) || s.lineage && t[(i + 2)..<(i + s.n)].contains { seen.contains($0.key) }
            if i > from || stop && i <= first, stop || !loose && known { cuts.append(i); from = i + s.n + 1; i += s.n - 1; if s.lineage { seen.insert(one) } } else { seen.insert(one); if s.lineage { i += s.n - 1 } }
        }
        guard !cuts.isEmpty else { return [t] }
        return zip([0] + cuts, cuts + [t.count]).map { a, b in
            var u = Array(t[a..<b]); if a > 0, u[0].key.first == "و", conjunction(u[0]), u[0].text.first == "و" { u[0].text.removeFirst(); u[0].key.removeFirst() }
            while let l = u.last, l.isSeparator || l.isWord && Words.conj.contains(l.key) { u.removeLast() }
            return u
        }.filter { !$0.isEmpty }
    }
}
