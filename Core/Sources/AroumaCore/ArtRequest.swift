import Foundation

/// The owner's rule about daughters, in this one place.
///
/// Only the Arabic app asks how daughters appear (by name, only their number, not at all). In Turkish and English nothing is asked: daughters who were entered simply appear.
/// The copy for the home always shows every name.
public enum DaughterRule {
    /// Does this app show the question at all?
    public static func asks(_ app: Language) -> Bool { app == .ar }
    /// Must the question be shown before this family gets its artwork?
    public static func mustAsk(_ f: Family, app: Language) -> Bool { asks(app) && f.hasDaughters && f.daughters == nil }
    /// Two copies (guests' room and home) exist only where the answer makes them differ.
    public static func hasTwoCopies(_ f: Family, app: Language) -> Bool { asks(app) && f.hasDaughters && f.daughters != .names }
    /// How daughters appear. Nil: the question is still open.
    public static func treatment(_ f: Family, app: Language, copy: ArtRequest.Copy) -> DaughterChoice? {
        guard asks(app), copy == .majlis, f.hasDaughters else { return .names }
        return f.daughters
    }
    /// Children of daughters, sons among them, who stand on the copy for the house only. The pages name them before anything is printed.
    public static func leftOff(_ f: Family, app: Language) -> [Person] {
        hasTwoCopies(f, app: app) && f.daughters != nil ? ArtRequest.leftOff(f).descendants : []
    }
}

/// Everything the engine needs for one sheet, as its JSON text.
public struct ArtRequest: Sendable {
    /// «نسخة المجلس» follows the answer about daughters, «نسخة البيت» shows every name.
    public enum Copy: String, Codable, Sendable { case majlis, home
        public var title: Text3 { self == .majlis ? Text3(ar: "نسخة المجلس", tr: "Baş köşe nüshası", en: "Copy for guests") : Text3(ar: "نسخة البيت", tr: "Ev nüshası", en: "Copy for the home") }
    }
    public enum Problem: Error, Equatable { case empty, daughtersNotAnswered, unknownPerson
        public func text(_ l: Language) -> String {
            switch self {
            case .empty: return Text3(ar: "أضف الأسماء أولًا، ثم اختر لوحتك.", tr: "Önce isimleri ekleyin, sonra tablonuzu seçin.", en: "Add the names first, then choose your artwork.")[l]
            case .daughtersNotAnswered: return Text3(ar: "كيف تظهر البنات في نسخة المجلس؟", tr: "Kızların isimleri tabloda nasıl görünsün?", en: "How should daughters appear on the copy for guests?")[l]
            case .unknownPerson: return Text3(ar: "هذا الاسم لم يعد في الشجرة.", tr: "Bu isim artık ağaçta yok.", en: "This name is no longer in the tree.")[l]
            }
        }
    }
    /// The request for `ar_open`.
    public let json: String
    /// The engine numbers the names 0, 1, 2 … breadth first; this gives the person back.
    public let people: [Person.ID]
    /// Daughters (and everybody below them) who do not stand on this copy.
    public let notShown: [Person.ID]
    /// Names that still have no confirmed spelling in Arabic letters; a proposal is used for the preview.
    public let unconfirmed: [Person.ID]
    /// Who does not stand on the copy for guests because of the answer about daughters: the daughters, and the sons and daughters below them, whom nobody expects to miss. Cheap enough for every tap on the page "daughters".
    public struct LeftOff: Hashable, Sendable {
        public let daughters: [Person], descendants: [Person]
        public var isEmpty: Bool { daughters.isEmpty && descendants.isEmpty }
        public var count: Int { daughters.count + descendants.count }
    }
    /// `choice`: the answer that is looked at; nil: the one the family gave. Empty for `.names`, and where nothing was answered yet.
    public static func leftOff(_ f: Family, choice: DaughterChoice? = nil) -> LeftOff {
        guard let c = choice ?? f.daughters, c != .names, let r = f.root else { return LeftOff(daughters: [], descendants: []) }
        var level = [r], girls: [Person] = [], below: [Person] = []
        while !level.isEmpty { var next: [Person] = []; for q in level { for k in f.children(of: q.id) { if k.sex == .female { girls.append(k); below += f.branch(k.id).dropFirst() } else { next.append(k) } } }; level = next }
        return LeftOff(daughters: girls, descendants: below)
    }
    /// Two requests with the same key can share one placement (result of `ar_layout_json`).
    public let placementKey: String
    /// Names on the sheet.
    public var count: Int { people.count }
    public func person(engineID: Int) -> Person.ID? { people.indices.contains(engineID) ? people[engineID] : nil }

    /// - Parameters:
    ///   - app: language of the app (decides about daughters only)
    ///   - wall: the wide wall painting, drawn in the manner of the illuminated sheet
    ///   - top: only the branch of this person
    ///   - date: day that is written on the sheet
    public init(_ f: Family, art: ArtID, app: Language, copy: Copy = .majlis, wall: Bool = false, top: Person.ID? = nil, date: Date = Date(), zone: TimeZone = .current, seed: Int = 0) throws {
        guard let r = top ?? f.rootID else { throw Problem.empty }
        guard let root = f[r] else { throw Problem.unknownPerson }
        guard let mode = DaughterRule.treatment(f, app: app, copy: copy) else { throw Problem.daughtersNotAnswered }
        let a = Artwork.of(art), set = f.artworks[art] ?? ArtSettings(), known = Set(a.ornaments.map(\.id)), off = set.off.intersection(known)
        let lines: Language = f.script == .arab ? .ar : f.language == .ar ? .en : f.language      // language of the printed lines
        let digits: Digits = lines == .ar ? .arabic : .western

        // who stands on the sheet
        var order = [root], shown: [Int: [Person]] = [:], notes: [Int: String] = [:], gone: [Int] = [], i = 0
        while i < order.count {
            let p = order[i]; i += 1
            var k: [Person] = [], girls = 0
            for q in f.children(of: p.id) { if q.sex == .female && mode != .names { girls += 1; gone += f.branch(q.id).map(\.id) } else { k.append(q) } }
            var note = mode == .count ? Grammar.daughtersNote(girls, father: p.sex, lines, digits: digits) : ""
            if f.showMothers, let m = p.mother.map(Letters.clean), !m.isEmpty { note += (note.isEmpty ? "" : lines == .ar ? "، " : ", ") + Text3(ar: (p.sex == .male ? "أمه " : "أمها ") + m, tr: "Annesi " + m, en: "Mother: " + m)[lines] }
            if !note.isEmpty { notes[p.id] = note }
            shown[p.id] = k; order += k
        }

        // spelling
        var unspelled: [Int] = []
        func written(_ p: Person) -> String {
            let name = Letters.inKnownLetters(p.name)
            guard f.script == .arab, !Letters.hasArabic(name) else { return Letters.clean(name) }
            if let s = p.spelling, !s.isEmpty { return Letters.clean(s) }
            unspelled.append(p.id); return ArabicSpelling.propose(name, f.language).first ?? name
        }
        func inScript(_ t: String, _ spelled: String?) -> String { let s = Letters.inKnownLetters(t); return f.script == .arab && !Letters.hasArabic(s) && !s.isEmpty ? (spelled?.isEmpty == false ? spelled! : ArabicSpelling.proposeFull(s, f.language)) : Letters.clean(s) }

        // the tree, without recursion: a very deep family must not end the program
        var body = "", stack: [(Int, Int)] = []          // person's place in `order`, next child
        let number = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1.id, $0) })
        func begin(_ p: Person) {
            body += "{\"id\":\(number[p.id]!),\"name\":\(JSONText.quote(written(p))),\"sex\":\"\(p.sex.rawValue)\",\"late\":\(p.passedAway)"
            if let n = notes[p.id] { body += ",\"note\":\(JSONText.quote(n))" }
            body += ",\"kids\":["
            stack.append((number[p.id]!, 0))
        }
        begin(root)
        while let (n, c) = stack.last {
            let k = shown[order[n].id]!
            if c < k.count { stack[stack.count - 1].1 += 1; if c > 0 { body += "," }; begin(k[c]) } else { body += "]}"; stack.removeLast() }
        }

        // the lines
        let founder = r == f.rootID ? f.script == .arab && !f.founder.isEmpty && !Letters.hasArabic(f.founder) && (f.founderSpelling ?? "").isEmpty ? ArabicSpelling.plate(of: f) : inScript(f.founder.isEmpty ? root.name : f.founder, f.founderSpelling) : {
            let up = [root] + f.ancestors(of: r).prefix(2); return Lineage.join(up.map(written), sexes: up.map(\.sex), lines)
        }()
        var offWords = Set(a.ornaments.filter { off.contains($0.id) }.map(\.engine))
        var dua = "", verse = "", source = ""
        switch f.phrase.kind {
        case .dua: dua = f.phrase.text?.arabic ?? ""
        case .hadith: dua = f.phrase.text.map { "\($0.arabic) (\($0.source))" } ?? ""                    // a hadith never stands without its source
        case .poem: dua = Phrase.poemLine(f.phrase.first, f.phrase.second); let p = Letters.clean(f.phrase.poet); if !dua.isEmpty, !p.isEmpty { dua += " (\(p))" }
        case .verse: verse = f.phrase.text?.arabic ?? ""; source = f.phrase.text?.source ?? ""            // on the palm at the top, on the others where the prayer would stand
        case .none: break
        }
        if off.contains("dua") { dua = ""; if art != .nakhla { verse = ""; source = "" } }
        // the lines on the sheet are Arabic, so are the numbers in their sources
        if [.hadith, .verse].contains(f.phrase.kind) { dua = ArtRequest.easternDigits(dua); source = ArtRequest.easternDigits(source) }
        if art == .nakhla {
            if !verse.isEmpty { offWords.remove("verse") }        // the Quran verse takes the place of the poem of the palm
            else if !off.contains("bayt") { verse = PhraseTexts.palm.first + "\n" + PhraseTexts.palm.second; source = PhraseTexts.palm.poet }
        }
        let anyLate = order.dropFirst().contains { $0.passedAway }          // the founder's plate has its own words
        let countLine = off.contains("count") ? "" : ArtRequest.countLine(founder: founder, sex: root.sex, names: order.count, date: date, zone: zone, lines)
        let lateLine = anyLate && !off.contains("late") ? a.lateLine[lines] : ""
        let mothers = order.contains { p in p.sex == .female && shown[p.id]!.contains { !shown[$0.id]!.isEmpty } }
        let guide = art == .nakhla && !off.contains("guide") ? (mothers ? Artwork.palmGuideMothers : Artwork.palmGuide)[lines] : ""
        let name = wall && art == .mahtut ? "mural" : art.rawValue
        let title = inScript(f.title, f.titleSpelling), turkish = lines == .tr          // capital İ and I on the woven sheet
        var w = "{\"art\":\(JSONText.quote(name)),\"script\":\"\(f.script.rawValue)\",\"title\":\(JSONText.quote(title)),\"founder\":\(JSONText.quote(founder))"
        w += ",\"founder_note\":\(JSONText.quote(root.passedAway ? (root.sex == .male ? "رحمه الله" : "رحمها الله") : ""))"
        for (k, v) in [("dua", dua), ("verse", verse), ("verse_source", source), ("count", countLine), ("late_line", lateLine), ("guide_line", guide)] { w += ",\"\(k)\":\(JSONText.quote(v))" }
        w += ",\"off\":[" + offWords.sorted().map(JSONText.quote).joined(separator: ",") + "],\"turkish\":\(turkish),\"seed\":\(seed)}"

        json = "{\"family\":" + body + ",\"wishes\":" + w + "}"
        people = order.map(\.id); notShown = gone; unconfirmed = unspelled
        placementKey = JSONText.hash("\(name)|\(f.script.rawValue)|\(seed)|\(turkish)|\(title)|\(founder)|" + offWords.sorted().joined(separator: ",") + "|" + body)
    }

    private static func easternDigits(_ s: String) -> String { String(s.map { c in c.isASCII ? c.wholeNumberValue.map { Character(UnicodeScalar(0x660 + UInt32($0))!) } ?? c : c }) }

    /// «شجرة حمد بن راشد وذريته، فيها ٣٠٠ اسم، حُرِّرت في رجب ١٤٤٨هـ», "Hamdi Çınar ve soyu, 300 isim. Recep 1448, Aralık 2026"
    public static func countLine(founder: String, sex: Sex = .male, names n: Int, date: Date, zone: TimeZone = .current, _ l: Language) -> String {
        let (h, g) = Hijri.both(date, in: zone)
        switch l {
        case .ar: return "شجرة \(Grammar.afterNoun(founder)) \(sex == .male ? "وذريته" : "وذريتها")، فيها \(Grammar.count(n, .name, .ar, digits: .arabic))، حُرِّرت في \(Hijri.monthAfterIn(h.month!)) \(Digits.arabic.string(h.year))هـ"
        case .tr: return "\(founder) ve soyu, \(n) isim. \(Hijri.monthName(h.month!, .tr)) \(h.year), \(Hijri.gregorianMonthName(g.month!, .tr)) \(g.year)"
        case .en: return "\(founder) and \(sex == .male ? "his" : "her") descendants, \(Grammar.count(n, .name, .en)). \(Hijri.monthName(h.month!, .en)) \(h.year), \(Hijri.gregorianMonthName(g.month!, .en)) \(g.year)"
        }
    }
}

enum JSONText {
    static func quote(_ s: String) -> String {
        var o = "\""
        for c in s.unicodeScalars {
            switch c {
            case "\"": o += "\\\""
            case "\\": o += "\\\\"
            case "\n": o += "\\n"
            case "\t": o += "\\t"
            default: if c.value < 0x20 { o += String(format: "\\u%04x", c.value) } else { o.unicodeScalars.append(c) }
            }
        }
        return o + "\""
    }
    /// FNV-1a, 64 bit.
    static func hash(_ s: String) -> String { var h: UInt64 = 0xcbf29ce484222325; for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }; return String(h, radix: 16) }
}
