import Foundation

/// Several statements on one line: "Ali'nin çocukları Can ve Cem. Can'ın çocukları Efe ve Ada.", «علي عنده فايز ومحمد وفايز عنده علي ومحمد عنده سعد».
extension TextReader {
    /// The line is cut where a sentence begins with somebody's children, or, without any sign, where a name of the line comes again and his children are told.
    /// A name that comes for the first time stays where it is: «علي عنده فايز ومحمد عنده سعد» makes محمد a son of علي.
    func statements(_ t: [Token]) -> [[Token]] {
        guard t.count > 4, let k = kidsWord(t) else { return [t] }
        func bare(_ x: Token) -> String { x.key.first == "و" && conjunction(x) ? String(x.key.dropFirst()) : x.key }
        func isKid(_ i: Int) -> Bool { i < t.count && t[i].isWord && (Words.turkishKid.contains(t[i].key) || Words.kids[t[i].key] != nil) }
        /// "Can'ın çocukları", «فايز عنده», «سعد عياله»: the length of the name.
        func subject(_ i: Int) -> Int? {
            for n in 1...3 where i + n < t.count {
                guard t[i + n - 1].isWord, !isKid(i + n - 1) else { return nil }
                if isKid(i + n) { return t[i + n - 1].genitive || Words.kids[t[i + n].key]?.form == .possessive && Letters.hasArabic(t[i + n].text) && t[(i + n + 1)...].contains(where: \.isWord) ? n : nil }
            }
            return nil
        }
        var cuts: [Int] = [], seen: Set<String> = [], from = k.end
        for i in t.indices.dropFirst() where t[i].isWord {
            var stop = false, sign = false; if case .stop = t[i - 1].kind { stop = t[i - 1].text == "." } else if case .comma = t[i - 1].kind { sign = true }
            let start = cuts.last ?? 0
            if stop, i < k.at || !t[start..<i].contains(where: { Words.kids[$0.key] != nil || Words.turkishKid.contains($0.key) }), Words.kids[t[i].key].map({ $0.form != .construct && !$0.grand }) ?? false, i > start + 1 { cuts.append(i); from = i + 1; continue }
            if stop, Words.kids[t[i].key]?.form == .construct, i + 1 < t.count, t[i + 1].isWord, t[start..<i].contains(where: { Words.kids[$0.key] != nil }) { cuts.append(i); from = i + 2; continue }
            guard i > k.at, let n = subject(i) else { if i >= from { seen.insert(bare(t[i])) }; continue }
            let name = ([bare(t[i])] + t[(i + 1)..<(i + n)].map(\.key)).joined(separator: " "), loose = !stop && !sign && (t[i - 1].genitive || isKid(i - 1))
            if i > from, stop || !loose && seen.contains(name) { cuts.append(i); from = i + n + 1 } else { seen.insert(name) }
        }
        guard !cuts.isEmpty else { return [t] }
        return zip([0] + cuts, cuts + [t.count]).map { a, b in
            var u = Array(t[a..<b]); if a > 0, u[0].key.first == "و", conjunction(u[0]), u[0].text.first == "و" { u[0].text.removeFirst(); u[0].key.removeFirst() }
            while let l = u.last, l.isSeparator || l.isWord && Words.conj.contains(l.key) { u.removeLast() }
            return u
        }.filter { !$0.isEmpty }
    }
}
