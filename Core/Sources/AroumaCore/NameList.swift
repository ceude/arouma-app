import Foundation

/// The names branch by branch: for checking in the app, for the elders of the family as a message, and as an Excel file.
public enum NameList {
    /// «أبناء ناصر بن حمد»: راشد، خالد، …
    public struct Section: Identifiable, Hashable, Sendable {
        public let id: Person.ID
        public let title: String
        public let people: [Person]
    }
    /// One block per father, eldest line first.
    public static func sections(_ f: Family, branch: Person.ID? = nil, _ l: Language) -> [Section] {
        guard let r = branch ?? f.rootID else { return [] }
        return f.branch(r).compactMap { p in let c = f.children(of: p.id); return c.isEmpty ? nil : Section(id: p.id, title: Lineage.childrenHeading(of: p.id, in: f, l), people: c) }
    }
    /// «300 اسم · 5 أجيال»
    public static func headline(_ f: Family, _ l: Language) -> String { Grammar.count(f.count, .name, l) + " · " + Grammar.count(f.generations, .generation, l) }
    /// «فرع ناصر، 78 اسمًا»
    public static func branchHeadline(_ id: Person.ID, in f: Family, _ l: Language) -> String { Lineage.branchName(f[id]?.name ?? "", l) + Text3(ar: "، ", tr: ", ", en: ", ")[l] + Grammar.count(f.branchCount(id), .name, l) }

    /// The list for the elders. It can be pasted back into the app.
    /// «الفهيد» alone would be read as a person when the message is pasted somewhere: «شجرة الفهيد», "Çınar soyağacı".
    private static func heading(_ t: String) -> String {
        let w = Letters.words(t); guard Letters.hasLetter(t), !w.contains(where: { ["ال", "عايله", "عائله", "اسره", "شجره", "بنو", "بني", "قبيله", "ailesi", "soyagaci", "sulalesi", "family", "tree"].contains($0) }) else { return Letters.hasLetter(t) ? t : "" }
        return Letters.hasArabic(t) ? "شجرة " + t : t + " ailesi"
    }
    public static func message(_ f: Family, branch: Person.ID? = nil, _ l: Language) -> String {
        guard let r = branch ?? f.rootID else { return "" }
        let late = Text3(ar: "رحمه الله", tr: "rahmetli", en: "deceased")[l], lateF = Text3(ar: "رحمها الله", tr: "rahmetli", en: "deceased")[l], comma = l == .ar ? "، " : ", "
        func name(_ p: Person) -> String { p.name + (p.passedAway ? " (\(p.sex == .male ? late : lateF))" : "") }
        let title = branch == nil ? heading(f.title) : branchHeadline(r, in: f, l)
        var o = title.isEmpty ? [] : ["*\(title)*", ""]
        if let p = f[r], p.passedAway || f.childIDs(of: r).isEmpty { o.append(name(p)) }
        for s in sections(f, branch: r, l) { o.append("*\(s.title)*: " + s.people.map(name).joined(separator: comma)) }
        return o.joined(separator: "\n")
    }
    /// The person whose children are asked for next: the next brother, then the next generation. Nil when everybody has been asked.
    /// `app`: language of the app, nil the one of the family. In Arabic only the sons lead on; elsewhere the daughters of a generation follow its sons, because their children belong to the tree as well.
    public static func next(after id: Person.ID, in f: Family, app: Language? = nil) -> Person? {
        let a = row(f, app); guard let i = a.firstIndex(where: { $0.id == id }) else { return nil }
        return a[(i + 1)...].first { asks($0, f, app) }
    }
    /// Where entering names goes on ("continue"): the first father of an older generation who still has no children and of whom nobody said so. Nil: everybody was asked; the page then opens the oldest ancestor.
    public static func open(in f: Family, app: Language? = nil) -> Person? {
        guard let r = f.rootID else { return nil }; let last = f.generations, a = f.walk(r).filter { asks($0, f, app) && f.generation(of: $0.id) < last }
        return a.first { $0.sex == .male } ?? a.first
    }
    /// Is this person still to be asked for children? No: he has some, «ليس له أبناء» was pressed (`FamilyEditor.setChildless`), or his note says so («مات صغيرًا»).
    private static func asks(_ p: Person, _ f: Family, _ app: Language?) -> Bool {
        guard !p.childless, p.sex == .male || (app ?? f.language) != .ar, f.childIDs(of: p.id).isEmpty else { return false }
        if p.note.isEmpty { return true }
        let w = Letters.words(p.note); return !Words.childless.contains { c in w.indices.contains { $0 + c.count <= w.count && Array(w[$0..<($0 + c.count)]) == c } }
    }
    /// Everybody, generation by generation; outside Arabic the sons of a generation before its daughters.
    private static func row(_ f: Family, _ app: Language?) -> [Person] {
        guard (app ?? f.language) != .ar, let r = f.root else { return f.allPeople }
        var o: [Person] = [], level = [r]
        while !level.isEmpty { o += level.filter { $0.sex == .male } + level.filter { $0.sex == .female }; level = level.flatMap { f.children(of: $0.id) } }
        return o
    }

    /// The columns of the exported file, in the three languages. `TableReader` knows all of them.
    static let columns = [Text3(ar: "الرقم", tr: "No", en: "No"), Text3(ar: "الاسم", tr: "İsim", en: "Name"), Text3(ar: "رقم الأب", tr: "Baba no", en: "Father no"), Text3(ar: "الأب", tr: "Baba", en: "Father"), Text3(ar: "الجد", tr: "Dede", en: "Grandfather"),
                          Text3(ar: "الجنس", tr: "Cinsiyet", en: "Sex"), Text3(ar: "الحالة", tr: "Durum", en: "Status"), Text3(ar: "الميلاد", tr: "Doğum", en: "Birth"), Text3(ar: "الوفاة", tr: "Vefat", en: "Death"), Text3(ar: "الأم", tr: "Anne", en: "Mother"), Text3(ar: "ملاحظات", tr: "Notlar", en: "Notes")]
    static func rows(_ f: Family, _ l: Language) -> [[String]] {
        guard let r = f.rootID else { return [] }
        let list = f.walk(r), number = Dictionary(uniqueKeysWithValues: list.enumerated().map { ($1.id, $0 + 1) })
        return [columns.map { $0[l] }] + list.map { p in
            let q = f.father(of: p.id), g = q.flatMap { f.father(of: $0.id) }
            return [String(number[p.id]!), p.name, q.map { String(number[$0.id]!) } ?? "", q?.name ?? "", g?.name ?? "", p.sex == .male ? Text3(ar: "ذكر", tr: "Erkek", en: "Male")[l] : Text3(ar: "أنثى", tr: "Kız", en: "Female")[l],
                    p.passedAway ? Text3(ar: "متوفّى", tr: "Rahmetli", en: "Deceased")[l] : "", p.birth?.text(l) ?? "", p.death?.text(l) ?? "", p.mother ?? "", p.note]
        }
    }
    /// «تصدير الأسماء إلى Excel»: one file with every name. Reading it again gives the same tree.
    public static func workbook(_ f: Family, _ l: Language) -> Data {
        func esc(_ s: String) -> String { String(String.UnicodeScalarView(s.unicodeScalars.filter { $0.value >= 0x20 })).replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;") }
        let head = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n", main = "http://schemas.openxmlformats.org/spreadsheetml/2006/main", rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships", pack = "http://schemas.openxmlformats.org/package/2006/relationships", kind = "application/vnd.openxmlformats-officedocument.spreadsheetml."
        var s = head + "<worksheet xmlns=\"\(main)\"><sheetViews><sheetView\(l == .ar ? " rightToLeft=\"1\"" : "") workbookViewId=\"0\"><pane ySplit=\"1\" topLeftCell=\"A2\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews><cols><col min=\"1\" max=\"1\" width=\"8\" customWidth=\"1\"/><col min=\"2\" max=\"11\" width=\"18\" customWidth=\"1\"/></cols><sheetData>"
        for (i, r) in rows(f, l).enumerated() {
            s += "<row r=\"\(i + 1)\">"
            for (c, v) in r.enumerated() where !v.isEmpty {
                let at = "\(Character(Unicode.Scalar(65 + UInt8(c))))\(i + 1)"
                s += (c == 0 || c == 2) && i > 0 ? "<c r=\"\(at)\"><v>\(v)</v></c>" : "<c r=\"\(at)\" s=\"\(i == 0 ? 1 : 0)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">\(esc(v))</t></is></c>"
            }
            s += "</row>"
        }
        s += "</sheetData></worksheet>"
        var z = ZipWriter()
        z.add("[Content_Types].xml", head + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"\(kind)sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"\(kind)worksheet+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"\(kind)styles+xml\"/></Types>")
        z.add("_rels/.rels", head + "<Relationships xmlns=\"\(pack)\"><Relationship Id=\"rId1\" Type=\"\(rel)/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
        z.add("xl/workbook.xml", head + "<workbook xmlns=\"\(main)\" xmlns:r=\"\(rel)\"><sheets><sheet name=\"\(Text3(ar: "الأسماء", tr: "İsimler", en: "Names")[l])\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>")
        z.add("xl/_rels/workbook.xml.rels", head + "<Relationships xmlns=\"\(pack)\"><Relationship Id=\"rId1\" Type=\"\(rel)/worksheet\" Target=\"worksheets/sheet1.xml\"/><Relationship Id=\"rId2\" Type=\"\(rel)/styles\" Target=\"styles.xml\"/></Relationships>")
        z.add("xl/styles.xml", head + "<styleSheet xmlns=\"\(main)\"><fonts count=\"2\"><font><sz val=\"12\"/><name val=\"Arial\"/></font><font><b/><sz val=\"12\"/><name val=\"Arial\"/></font></fonts><fills count=\"2\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill></fills><borders count=\"1\"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs><cellXfs count=\"2\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/><xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/></cellXfs></styleSheet>")
        z.add("xl/worksheets/sheet1.xml", s)
        return z.data()
    }
    public static func workbookName(_ f: Family, _ l: Language) -> String { FamilyFile.safeName(f.title.isEmpty ? f.founder : f.title) + " - " + Text3(ar: "الأسماء", tr: "isimler", en: "names")[l] + ".xlsx" }
}

/// Names in Latin letters whose spelling in Arabic letters the family still has to confirm. One line per name, however many people carry it.
public struct SpellingItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// Most likely first. Two or more that are equally common: the page asks which one.
    public let proposals: [String]
    /// Present in the dictionary; otherwise only built by rule and worth a closer look.
    public let isKnown: Bool
    public let people: [Person.ID]
    /// The two largest writings on the wall are confirmed like a name. They stand in `people` under these numbers, which no person ever has.
    public enum Place { public static let title = -1_000_001, plate = -1_000_002 }

    /// First the name of the family and the plate of the oldest ancestor, then every name. A plate that is nothing but his name needs no line of its own.
    public static func open(in f: Family) -> [SpellingItem] {
        guard f.script == .arab else { return [] }
        func latin(_ s: String, _ spelled: String?) -> Bool { Letters.hasLetter(s) && !Letters.hasArabic(s) && (spelled ?? "").isEmpty }
        var o: [SpellingItem] = []
        if latin(f.title, f.titleSpelling) { o.append(SpellingItem(id: "title", name: f.title, proposals: [ArabicSpelling.proposeFull(f.title, f.language)], isKnown: ArabicSpelling.isKnown(f.title), people: [Place.title])) }
        if latin(f.founder, f.founderSpelling), Letters.clean(f.founder) != f.root?.name { o.append(SpellingItem(id: "plate", name: f.founder, proposals: [ArabicSpelling.plate(of: f)], isKnown: ArabicSpelling.isKnown(f.founder), people: [Place.plate])) }
        // «Hacı Mehmet» and «Mehmet» are two lines
        var order: [String] = [], people: [String: [Person.ID]] = [:], name: [String: String] = [:]
        for p in f.allPeople where latin(p.name, p.spelling) { let k = Letters.words(p.name).prefix { Letters.titles.contains($0) }.joined(separator: " ") + " " + Letters.key(p.name); if people[k] == nil { order.append(k); name[k] = p.name }; people[k, default: []].append(p.id) }
        return o + order.map { SpellingItem(id: $0, name: name[$0]!, proposals: ArabicSpelling.propose(name[$0]!, f.language), isKnown: ArabicSpelling.isKnown(name[$0]!), people: people[$0]!) }
    }
    /// What to hand to `FamilyEditor.confirmSpellings` when the user agrees with a spelling.
    public func confirmed(_ s: String) -> [Person.ID: String] { Dictionary(uniqueKeysWithValues: people.map { ($0, s) }) }
}
