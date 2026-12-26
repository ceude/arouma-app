import Foundation

/// How a spelling in Arabic letters is read, written for somebody who cannot read it: راشد is «Râşid», رشيد is «Raşîd».
/// The letters of the typed name are laid beside the Arabic ones; a vowel that is written out there is long.
public enum SpellingSound {
    private static let consonants: [Character: String] = [
        "ب": "bp", "ت": "td", "ث": "st", "ج": "cçj", "ح": "h", "خ": "hk", "د": "dt", "ذ": "zd", "ر": "r", "ز": "z", "س": "s", "ش": "ş", "ص": "s", "ض": "dz", "ط": "td", "ظ": "z",
        "غ": "gğ", "ف": "fv", "ق": "kg", "ك": "kg", "گ": "g", "ل": "l", "م": "m", "ن": "n", "ه": "h", "پ": "p", "چ": "ç", "ژ": "j", "و": "vw", "ي": "yj", "ى": "y"]
    private static let long: [Character: Character] = ["a": "â", "e": "â", "i": "î", "ı": "î", "u": "û", "ü": "û", "o": "ô", "ö": "ô"]
    private static let vowels = Set("aeıioöuü"), marks = Set("\u{064B}\u{064C}\u{064D}\u{064E}\u{064F}\u{0650}\u{0651}\u{0652}\u{0670}\u{0640}")

    /// Nil when the two do not fit letter by letter; then nothing is claimed.
    public static func hint(_ arabic: String, for name: String) -> String? {
        let words = name.split(separator: " "), parts = arabic.split(separator: " "); guard words.count == parts.count, !words.isEmpty else { return nil }
        let read = zip(words, parts).map { word(String($1), String($0)) }; guard !read.contains(nil) else { return nil }
        return read.map { $0! }.joined(separator: " ")
    }
    /// The hints for several spellings of one name. When two would sound the same they tell nothing and are left out.
    public static func hints(_ spellings: [String], for name: String) -> [String?] {
        let h = spellings.map { hint($0, for: name) }
        return h.map { x in h.filter { $0 == x }.count > 1 ? nil : x }
    }
    private static func word(_ arabic: String, _ latin: String) -> String? {
        let l = Array(latin.lowercased(with: Locale(identifier: "tr")).replacingOccurrences(of: "sh", with: "ş").replacingOccurrences(of: "ch", with: "ç")).filter { $0.isLetter }
        let a = arabic.filter { !marks.contains($0) }.map { $0 }
        var i = 0, out: [Character] = []
        func turned(_ c: Character) -> Character { switch c { case "â": return "a"; case "î": return "i"; case "û": return "u"; default: return c } }
        for (n, c0) in l.enumerated() {
            let c = turned(c0)
            while i < a.count, a[i] == "ع" || a[i] == "ء" || a[i] == "ئ" || a[i] == "ؤ" { if !out.isEmpty { out.append("’") }; i += 1 }
            if vowels.contains(c) {
                if out.isEmpty {
                    if i < a.count, "اأإ".contains(a[i]) { i += 1; if i < a.count, a[i] == "ي" && (c == "i" || c == "ı") || i < a.count && a[i] == "و" && "uüoö".contains(c) { out.append(long[c]!); i += 1 } else { out.append(c) } } else if i < a.count, a[i] == "آ" { i += 1; out.append("â") } else if i > 0 { if i < a.count, fits(a[i], c) { i += 1; out.append(long[c]!) } else { out.append(c) } } else { return nil }
                    continue
                }
                if i < a.count, fits(a[i], c) { out.append(long[c]!); i += 1 } else { if i < a.count, a[i] == "أ" { i += 1; out.append("’") }; out.append(c) }
                continue
            }
            if i < a.count, let k = consonants[a[i]], k.contains(c) {
                // the last letter is spoken as it is written in Arabic: Ahmet is أحمد
                let last = n == l.count - 1
                out.append(last ? (["د": "d", "ب": "b", "ج": "c", "ت": "t", "ط": "t"] as [Character: Character])[a[i]] ?? c : c); i += 1; continue
            }
            if n > 0, turned(l[n - 1]) == c { out.append(c); continue }       // written twice in Latin letters, once in Arabic
            return nil
        }
        let rest = a[i...]; guard rest.allSatisfy({ "ةهعءىا".contains($0) }), rest.count <= 1 else { return nil }
        if rest.first == "ع" || rest.first == "ء" { out.append("’") }
        guard let f = out.first else { return nil }
        return String(f).uppercased(with: Locale(identifier: "tr")) + String(out.dropFirst())
    }
    private static func fits(_ a: Character, _ v: Character) -> Bool { switch v { case "a", "e": return a == "ا" || a == "آ"; case "i", "ı": return a == "ي"; default: return a == "و" } }
}
