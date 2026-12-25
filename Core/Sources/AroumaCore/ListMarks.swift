import Foundation

/// What the marks in front of the names mean. Dashes, dots, hearts and pictures at the same margin are decoration: phones turn - into –, and people take another flower for every child.
/// Only a mark that comes back after others, or that opens the list, says that the names behind the other marks stand one step deeper. Looks at the whole list, before it is read.
struct ListMarks {
    typealias Mark = TextReader.Mark
    /// `outer`: the mark one step above; `ask`: may as well be a brother. Without `ask` the line is only deeper if nobody stands above the outer one.
    struct Change { var style: Mark.Style?, whole = false, outer: Mark.Style?, ask = false }
    private(set) var changes: [Int: Change] = [:]
    /// Lines like «🌹 عيال راشد».
    private var headings: Set<Int> = []

    init(_ lines: [String]) {
        var open: [Int: [(line: Int, kind: Character)]] = [:], letters: [Int: (last: Int, Character)] = [:]
        var before: [Int: Character] = [:]
        func close(_ i: Int) { if let b = open.removeValue(forKey: i) { before[i] = b[0].kind; settle(b[...], above: nil) } }
        for (n, s) in lines.enumerated() where !s.allSatisfy(\.isWhitespace) && s.count < TextReader.maxLength {
            let m = Mark(s)
            for i in open.keys where i > m.indent { close(i) }
            switch m.style {
            case .bullet(let c):
                // «• سالم / أبناء سالم: / - محمد / • فهد»: the mark from above the heading is back
                let k = ListMarks.kind(c); if let a = open[m.indent]?.first?.kind, a != k, before[m.indent] == k, ListMarks.isPlain(a), ListMarks.isPlain(k) { close(m.indent); before[m.indent] = k }
                open[m.indent, default: []].append((n, k))
                let w = Letters.words(String(s.prefix(60))); if w.count > 1, Words.kids[w[0]]?.form == .construct { headings.insert(n) }
            case .none:
                // «عياله: …» between two marked names belongs to the name above
                let w = Letters.words(String(s.prefix(40))).first ?? ""; if let k = Words.kids[w], k.form != .construct { break }
                close(m.indent)
            case .letter:
                // «د. احمد» is a doctor, unless أ. ب. ج. stand before him
                let run = ListMarks.alphabet.firstIndex(of: s.first { $0.isLetter } ?? "-") ?? -1
                if let l = letters[m.indent], run == l.last + 1 { letters[m.indent] = (run, "a") }
                else if run == 0, lines[(n + 1)...].prefix(60).contains(where: { let k = Mark($0); return k.style == .letter && k.indent == m.indent && $0.first(where: \.isLetter) == "ب" }) { letters[m.indent] = (0, "a") }
                else if let w = Letters.words(s).first, w.count == 1, Letters.titles.contains(w), s.drop(while: { !$0.isLetter }).dropFirst().first == "." { changes[n] = Change(whole: true) }
            case .number: if m.path.count == 1 { close(m.indent) }
            }
        }
        for i in open.keys.sorted() { close(i) }
    }
    private static let alphabet: [Character] = ["أ", "ب", "ج", "د", "ه", "و", "ز"]
    private static let dashes = Set<Character>("-–—ـ−‐‑➖"), dots = Set<Character>("•·∙"), hearts = Set("❤🧡💛💚💙💜🖤🤍🤎🩷🩵🩶💖💗💓💕💞💘💝♥".unicodeScalars), ticks = Set("✅☑✔✓√".unicodeScalars)
    private static let old = Set("👴👵🧓".unicodeScalars), grown = Set("👨👩🧑🧔👳🧕👱👲🤵👰👤🕺💃".unicodeScalars), young = Set("👦👧👶🧒🚹🚺🚼".unicodeScalars)
    /// Marks that mean the same. Colour of skin and hair makes no difference.
    static func kind(_ c: Character) -> Character {
        if dashes.contains(c) { return "-" }; if dots.contains(c) { return "•" }
        let f = c.unicodeScalars.first!; if hearts.contains(f) { return "❤" }; if ticks.contains(f) { return "✅" }
        return old.contains(f) ? "👴" : grown.contains(f) ? "👨" : young.contains(f) ? "👦" : Character(f)
    }
    /// Chosen on purpose, unlike flowers and stars.
    private static func isPlain(_ k: Character) -> Bool { "-•*▪◦●○+>~■□=.👴👨👦".contains(k) }

    private mutating func settle(_ b: ArraySlice<(line: Int, kind: Character)>, above: Character?) {
        guard let a = b.first?.kind else { return }
        // a mark that only the heading has is no step of its own: «عيال سالم:» further down has none
        if above == nil, headings.contains(b.first!.line), !b.dropFirst().contains(where: { $0.kind == a }) { changes[b.first!.line] = Change(style: Mark.Style.none); settle(b.dropFirst(), above: nil); return }
        func put(_ x: Int, _ c: Change) { var c = c; if c.outer == nil, let o = changes[x]?.outer { c.outer = o; c.ask = changes[x]!.ask }; changes[x] = c }
        let others = b.filter { $0.kind != a }
        if others.isEmpty { for x in b { put(x.line, Change(style: .bullet(a))) }; return }
        let parts = b.split(whereSeparator: { $0.kind == a }), back = b.dropFirst().drop { $0.kind == a }.contains { $0.kind == a }, k = others[0].kind
        let run = parts.contains { p in zip(p, p.dropFirst()).contains { $0.kind == $1.kind } }, plain = ListMarks.isPlain(a) && ListMarks.isPlain(k)
        let deeper = parts.allSatisfy { $0.first!.kind == k } && (back ? run || plain : parts.count == 1 && run && b.dropFirst().first!.kind == k && (Set(others.map(\.kind)).count == 1 || others.dropFirst().contains { $0.kind == k } && Set(others.map(\.kind)).count > 1 && others[1].kind != k))
        guard deeper else { for x in b { put(x.line, Change(style: .bullet(a))) }; return }
        for x in b where x.kind == a { put(x.line, Change(style: .bullet(a))) }
        for p in parts {
            if !(back && run) { for x in p { changes[x.line] = Change(outer: .bullet(a), ask: plain) } }
            settle(p, above: a)
        }
    }
    static let first: [String] = ["اولا", "ثانيا", "ثالثا", "رابعا", "خامسا", "سادسا", "سابعا", "ثامنا", "تاسعا", "عاشرا"], nth: [[String]] = [["الاول", "الاولي"], ["الثاني", "الثانيه"], ["الثالث", "الثالثه"], ["الرابع", "الرابعه"], ["الخامس", "الخامسه"], ["السادس", "السادسه"], ["السابع", "السابعه"], ["الثامن", "الثامنه"], ["التاسع", "التاسعه"], ["العاشر", "العاشره"]]
    /// «أولا: سالم», «الثاني - فهد», «البنت الأولى: غلا» count like 1. 2. 3.
    static func ordinal(_ s: String) -> (number: Int, rest: String)? {
        guard s.hasPrefix("ا") || s.hasPrefix("أ") || s.hasPrefix("ث") || s.hasPrefix("ر") || s.hasPrefix("خ") || s.hasPrefix("س") || s.hasPrefix("ت") || s.hasPrefix("ع") else { return nil }
        let parts = s.split(maxSplits: 2, omittingEmptySubsequences: true) { !($0.isLetter || $0.unicodeScalars.allSatisfy { Letters.isArabicVowelMark($0.value) }) }.map { Letters.fold(String($0)) }
        guard let f = parts.first else { return nil }
        func behind(_ words: Int) -> Substring { var r = s[...]; for _ in 0..<words { r = r.drop { !$0.isLetter }.drop { $0.isLetter || $0.unicodeScalars.allSatisfy { Letters.isArabicVowelMark($0.value) } } }; return r }
        func names(_ r: Substring) -> String? { let n = String(r.drop { " :-–—.،)/".contains($0) }); return n.contains(where: \.isLetter) ? n : nil }
        if let i = first.firstIndex(of: f), let n = names(behind(1)) { return (i + 1, n) }
        let who = ["الابن", "الولد", "البنت"].contains(f); guard let w = who ? parts.dropFirst().first : f, let i = nth.firstIndex(where: { $0.contains(w) }) else { return nil }
        let r = behind(who ? 2 : 1); guard let sign = r.first(where: { $0 != " " }), ":-–—".contains(sign), let n = names(r) else { return nil }
        return (i + 1, who ? String(s.prefix { $0.isLetter }) + " " + n : n)
    }
    enum Next { case name, label, other }
    /// Is the next line made of names, or does it begin with «الأولاد», «عياله»?
    static func next(_ lines: [Substring], _ heads: [WhatsApp.Head], after i: Int) -> Next {
        guard let n = lines[(i + 1)...].prefix(3).firstIndex(where: { !$0.allSatisfy(\.isWhitespace) }), n < heads.count else { return .other }
        let s: String; switch heads[n] { case .none: s = String(lines[n].prefix(80)); case .message(_, let r): s = String(r.prefix(80)); case .system: return .other }
        let w = Letters.words(Mark(s).rest); guard let f = w.first else { return .other }
        if let k = Words.kids[f] ?? (f.first == "و" ? Words.kids[String(f.dropFirst())] : nil) { return k.form == .construct && w.count > 1 ? .other : .label }
        return s.contains(":") || w.contains { Words.kids[$0] != nil || Words.prose.contains($0) } ? .other : .name
    }
    /// The mark of a line as it is meant. `alone`: is this mark the first thing of the list, with nobody above?
    func meant(_ m: Mark, _ s: String, _ line: Int, alone: (Mark.Style) -> Bool) -> (mark: Mark, ask: Bool) {
        if m.style == .none || m.style == .number, let o = ListMarks.ordinal(m.rest) { var k = m; k.style = .number; k.path = [o.number]; k.rest = o.rest; return (k, false) }
        guard let c = changes[line] else { return (m, false) }
        var m = m; if c.whole { m.style = .none; m.path = []; m.rest = String(s.drop(while: { !$0.isLetter })); return (m, false) }
        m.style = c.style ?? m.style
        guard let o = c.outer, !alone(o) else { return (m, false) }
        if !c.ask { m.style = o }
        return (m, c.ask)
    }
}
