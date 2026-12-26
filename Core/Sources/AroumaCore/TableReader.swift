import Foundation

/// Finds out what the columns of a list mean and reads its names. The sheets of a workbook are read one after the other.
struct TableReader {
    enum Role: Hashable {
        /// `nameAt`: «الاسم الثاني». `child`, `daughter`: 1 = his children, 2 = his grandchildren.
        case name, nameAt(Int), father, grandfather(Int), id, fatherID, mother, sex, late, birth, death, note, generation(Int), child(Int), daughter(Int)
        /// Understood, but nothing for the tree (telephone, town, family); a spouse; the number of his generation; a heading nobody knows.
        case ignore, family, wife, level, unknown
        var title: Text3? {
            switch self {
            case .name: return Text3(ar: "الاسم", tr: "isim", en: "name")
            case .father: return Text3(ar: "الأب", tr: "baba", en: "father")
            case .grandfather(let n): return n == 2 ? Text3(ar: "الجد", tr: "dede", en: "grandfather") : Text3(ar: "جد الأب", tr: "büyük dede", en: "great-grandfather")
            case .id: return Text3(ar: "الرقم", tr: "numara", en: "number")
            case .fatherID: return Text3(ar: "رقم الأب", tr: "baba numarası", en: "father’s number")
            case .mother: return Text3(ar: "الأم", tr: "anne", en: "mother")
            case .sex: return Text3(ar: "الجنس", tr: "cinsiyet", en: "sex")
            case .late, .death: return Text3(ar: "الوفاة", tr: "vefat", en: "death")
            case .birth: return Text3(ar: "الميلاد", tr: "doğum", en: "birth")
            case .note: return Text3(ar: "ملاحظات", tr: "notlar", en: "notes")
            case .generation(let n): return Text3(ar: Grammar.generation(n, .ar), tr: Grammar.generation(n, .tr), en: Grammar.generation(n, .en))
            case .child(let n): return n == 1 ? Text3(ar: "الأبناء", tr: "çocuklar", en: "children") : n == 2 ? Text3(ar: "الأحفاد", tr: "torunlar", en: "grandchildren") : Text3(ar: "أبناء الأحفاد", tr: "torun çocukları", en: "great-grandchildren")
            case .daughter(let n): return n == 1 ? Text3(ar: "البنات", tr: "kızlar", en: "daughters") : Text3(ar: "الحفيدات", tr: "kız torunlar", en: "granddaughters")
            case .nameAt, .ignore, .family, .wife, .level, .unknown: return nil
            }
        }
        var isGeneration: Bool { if case .generation = self { return true }; return false }
        var isGrandfather: Bool { if case .grandfather = self { return true }; return false }
        var isDaughter: Bool { if case .daughter = self { return true }; return false }
        var isPerson: Bool { if case .nameAt = self { return true }; return self == .name || age != nil || isGeneration }
        /// Steps down from the father of a row; nil for everything that says nothing about it.
        var age: Int? { switch self { case .grandfather(let n): return 1 - n; case .father: return 0; case .child(let n), .daughter(let n): return n; default: return nil } }
    }
    typealias Mention = TextReader.Mention

    static func read(_ t: Table, family: Family, spaced: SpacedNames = .ask) -> ImportReading {
        var reader = TextReader(family: family, spaced: spaced), columns: [Text3] = [], open: [ImportReading.Either] = [], first: [Int] = [], links: [Link] = []
        reader.internSingles = true
        // every sheet with names; notes and statistics are only mentioned
        let all = t.sheets.indices.filter { !t.sheets[$0].hidden }, some = all.isEmpty ? Array(t.sheets.indices) : all
        var good = some.count == 1 ? some : some.filter { TableReader(t.sheets[$0].rows, reader).holdsNames() }
        if good.isEmpty, let big = some.max(by: { t.sheets[$0].rows.count < t.sheets[$1].rows.count }) { good = [big] }
        for (k, s) in t.sheets.enumerated() {
            guard good.contains(k) else { reader.line = s.rows.first?.line ?? 0; reader.skip(Text3(ar: "الورقة «\(s.name)»", tr: "“\(s.name)” sayfası", en: "Sheet “\(s.name)”")[family.language], s.hidden ? .hidden : .notNames); continue }
            first.append(reader.reading.entries.count)
            var r = TableReader(s.rows, reader); r.run(); reader = r.reader; if r.fathersFirst { reader.reading.fathersFirst = true }; columns += r.columns; open += r.open; links += r.links
        }
        reader.finish(); reader.reading.isTable = true; reader.reading.either = open
        let top = founder(links, reader.reading.entries); if first.count > 1 || !top.isEmpty { join(&reader.reading, first, top) }
        var seen = Set<Text3>(); reader.reading.columns = columns.filter { seen.insert($0).inserted }
        return reader.reading
    }
    private var rows: [Table.Row], reader: TextReader
    private var width = 0, heading: [String] = [], roles: [Role] = [], columns: [Text3] = []
    /// Children who can belong to more than one of the people of their row.
    private var open: [ImportReading.Either] = []
    /// Who was read as whose son, with the grandfather if the row knows him.
    private typealias Link = (child: String, father: String, grandfather: String?)
    private var links: [Link] = []
    init(_ rows: [Table.Row], _ reader: TextReader) {
        self.reader = reader; width = rows.map(\.cells.count).max() ?? 0
        self.rows = rows.filter { !$0.cells.allSatisfy(\.isEmpty) }.map { r in (r.line, r.cells.map { $0.contains("\n") ? TableReader.flat($0, reader) : $0 }) }
    }
    /// A cell of several lines: names below each other are several people, everything else is a text that was too long for its column.
    private static func flat(_ s: String, _ reader: TextReader) -> String {
        let p = s.split(separator: "\n").map(String.init)
        let names = p.filter { l in let w = Letters.words(l); return w.count < 5 && !Words.sonJoin.contains(w.first ?? "") && reader.mentions(l).first.map { reader.known($0.key) || reader.known(String($0.key.prefix { $0 != " " })) } ?? false }
        return p.joined(separator: names.count * 2 > p.count && !p.contains { Words.sonJoin.contains(Letters.words($0).first ?? "") } ? Letters.hasArabic(s) ? "، " : ", " : " ")
    }

    // MARK: headings
    private static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    private static let sons = set("الابن ابن الأبناء أبناء الولد ولد الأولاد أولاد العيال عيال الأنجال أنجال الذرية البنين البنون oğul oğullar oğulları oğlu çocuk çocuğu çocuklar çocukları evlat evlatlar evlatları son sons child children kids boys")
    private static let girls = set("البنت بنت البنات بنات الابنة ابنة الابنات kızı kızlar kızları daughter daughters girls")
    private static let grandsons = set("الحفيد حفيد الأحفاد أحفاد الحفدة حفدة torun torunu torunlar torunları grandson grandsons grandchild grandchildren"), granddaughters = set("الحفيدة حفيدة الحفيدات حفيدات granddaughter granddaughters")
    private static let fathers = set("الأب الوالد والد والده أبوه اب الوالدين والديه baba babası babanın velisi father fathers parent dad"), forefathers = set("الجد جد جده المؤسس dede dedesi dedenin grandfather grandfathers grandpa")
    private static let counts = set("المجموع مجموع الإجمالي إجمالي العدد عدد toplam toplamı total sum")
    private static let other = set("هاتف الهاتف جوال الجوال الهوية tel telefon phone mobile gsm tc email mail الايميل البريد العنوان adres address المدينة şehir city الدولة السكن الجنسية المهنة الوظيفة العمل العمر السن الصورة التوقيع عدد sayısı adedi count meslek mesleği iş işi yaş yaşı job occupation age ülke country imza الاجتماعية medeni marital")
    static func role(_ cell: String) -> Role? {
        // «الرقم التسلسلي للأب», "Babasının adı", "Çocuk1"
        let w = words(cell), s = Set(w); if w.isEmpty || w.count > 6 { return nil }
        func has(_ a: String...) -> Bool { a.contains { s.contains(Letters.fold($0)) } }
        func starts(_ a: String...) -> Bool { a.contains { p in let q = Letters.fold(p); return w.contains { $0.hasPrefix(q) } } }
        if !s.isDisjoint(with: other) { return .ignore }
        // "D.Tarihi", "Ö. Yılı"
        if w.count == 2, ["tarihi", "tarih", "yili", "yil", "tar"].contains(w[1]) { if ["d", "dog"].contains(w[0]) { return .birth }; if w[0] == "o" { return .death } }
        let number = has("رقم", "الرقم", "كود", "الكود", "رمز", "الرمز", "معرف", "المعرف", "ترقيم", "الترقيم", "تسلسل", "التسلسل", "المسلسل", "مسلسل", "id", "no", "nr", "numara", "numarasi", "kod", "kodu", "code", "ref", "kimlik")
        if has("الزوجه", "زوجه", "زوج", "ازواج", "زوجته", "الزوج", "الزوجات", "زوجات", "الحرم", "esi", "karisi", "wife", "spouse", "husband") { return .wife }
        if has("الام", "ام", "الوالده", "والدته", "امه", "anne", "annesi", "mother") || w == ["ana"] || has("ana") && has("ad", "adi", "isim", "ismi") { return .mother }          // «Ana Adı» in e-Devlet
        if has("رب", "reisi", "household") || has("ولي") && has("امر", "الامر") { return .father }                                    // «رب الأسرة»
        // whose word is it? «أبناء الأحفاد» begins with the children, "torunun oğlu" ends with them
        let step = generation(w), great = w.filter { $0 == "great" }.count, arabic = Letters.hasArabic(cell), order = arabic ? w : w.reversed()
        let his = w.first { Words.kids[$0]?.form == .possessive }.flatMap { Words.kids[$0] }          // «أولاده», «ذريته», «أنجب»
        func isGirl(_ x: String) -> Bool { girls.contains(x) || granddaughters.contains(x) }
        let kin = order.first { sons.contains($0) || grandsons.contains($0) || isGirl($0) || fathers.contains($0) || forefathers.contains($0) }
        // «ابن من», "Kimin oğlu": the cell names the father
        if let k = kin, sons.contains(k) || isGirl(k), has("kimin", "whose", "مين", "منو") || arabic && w.last == "من" || w.last == "of" { return .father }
        if let k = kin, fathers.contains(k), has("kimin", "kimlerin", "whose", "مين", "منو") { return .child(1) }                  // "Kimin babası"
        if let k = kin, fathers.contains(k) || forefathers.contains(k) {
            let old = w.filter(forefathers.contains).count, by = has("ابو", "ابي")                                      // «أبو الجد»
            let men = (cell.contains("(") || cell.contains("/") ? 1 : w.filter(fathers.contains).count) + (by ? 1 : 0)                  // «والد الوالد»
            if old == 0 { return men > 1 ? number ? .ignore : .grandfather(men) : number ? .fatherID : .father }
            if number { return .ignore }
            let more = by || has("والد") && !has("الاب") || has("جد") && has("الاب", "الوالد") || has("babasi", "baba", "father", "fathers")
            return .grandfather(2 * old + (more ? 1 : 0) + great + (has("buyuk", "الاكبر", "الكبير") ? 1 : 0) + max(0, (step ?? 1) - 1))
        }
        let bare = w.filter { Int($0) == nil }                                                                         // "1. kız"
        if kin != nil || his != nil || [["erkek"], ["kiz"], ["الذكور"], ["الاناث"]].contains(bare) {
            let steps = w.map { sons.contains($0) || girls.contains($0) ? 1 : grandsons.contains($0) || granddaughters.contains($0) || Words.kids[$0].map { $0.grand && $0.form == .possessive } ?? false ? 2 : 0 }, both = has("و", "ve", "and", "or", "erkek") && has("و", "ve", "and", "or", "kiz") || w.contains { $0.hasPrefix("وال") }
            let n = max(1, both ? steps.max()! : steps.reduce(great, +)), girl = !both && (kin.map(isGirl) ?? (his?.sex == .female) || has("kiz", "الاناث"))
            return girl ? .daughter(n) : .child(n)
        }
        if has("مكان", "محل", "yeri", "place"), !has("تاريخ", "tarihi", "date") { return .ignore }
        if starts("الوفاه", "وفاه", "وفاته", "vefat", "olum", "death", "died") { return .death }
        if has("متوفي", "المتوفي", "المتوفين", "الحاله", "حاله", "حي", "ميت", "durum", "durumu", "status", "rahmetli", "deceased", "alive", "late", "merhum") { return .late }
        if starts("الميلاد", "ميلاد", "الولاده", "ولاده", "مواليد", "dogum", "birth", "born") { return .birth }
        if has("الجنس", "النوع", "cinsiyet", "cinsiyeti", "sex", "gender") { return .sex }
        if starts("ملاحظ", "الملاحظ", "notlar", "notes", "remark", "aciklama", "comment") || w == ["not"] || w == ["note"] { return .note }
        if has("الجيل", "جيل", "kusak", "nesil", "generation", "gen") { return step.map { .generation($0) } ?? .level }
        if has("المستوي", "مستوي", "الطبقه", "الدرجه", "seviye", "level", "ج"), let n = step { return .generation(n) }
        if w.count == 1, w[0].first == "ج", let n = Int(w[0].dropFirst()), (1...30).contains(n) { return .generation(n) }          // «ج1»
        if has("العايله", "اللقب", "القبيله", "الفخذ", "العشيره", "soyad", "soyadi", "soyisim", "surname", "family", "last"), !has("ad", "adi", "isim", "name", "الاسم") || has("last", "family") { return .family }
        if has("الاسم", "اسم", "الاسماء", "اسماء", "isim", "ismi", "isimler", "ad", "adi", "name", "names", "person", "kisi", "الشخص") { return number && !has("الاسم", "isim", "name") ? .id : step.map { $0 > 1 ? .nameAt($0) : .name } ?? (has("middle") ? .nameAt(2) : .name) }
        if number || w == ["م"] || w == ["ت"] || w == ["sira"] || w == ["s"] || w == ["العدد"] { return .id }
        if w.count == 1, Int(w[0]) == nil, let n = step { return .nameAt(n) }                                                          // «الاسم | الثاني | الثالث»
        return nil
    }
    /// The words of a heading: «للأب» is «الأب», "babasının" is "babası", and a number stands apart from its word.
    private static func words(_ cell: String) -> [String] {
        var t = "", last: Character?
        for c in Letters.plain(cell) { if let l = last, l.isLetter && c.isNumber || l.isNumber && c.isLetter { t.append(" ") }; t.append(c); last = c }
        return Letters.words(t).map { $0.hasPrefix("لل") && $0.count > 3 ? "ال" + $0.dropFirst(2) : $0.count > 5 && ["nin", "nun"].contains($0.suffix(3)) ? String($0.dropLast(3)) : $0 }
    }
    static func generation(_ w: [String]) -> Int? {
        for x in w { if let n = Int(x), (1...30).contains(n) { return n } }
        for (i, l) in [["الاول", "الاولي", "birinci", "ilk", "first"], ["الثاني", "الثانيه", "ikinci", "second"], ["الثالث", "الثالثه", "ucuncu", "third"], ["الرابع", "الرابعه", "dorduncu", "fourth"], ["الخامس", "الخامسه", "besinci", "fifth"], ["السادس", "السادسه", "altinci", "sixth"], ["السابع", "السابعه", "yedinci", "seventh"], ["الثامن", "الثامنه", "sekizinci", "eighth"], ["التاسع", "التاسعه", "dokuzuncu", "ninth"], ["العاشر", "العاشره", "onuncu", "tenth"]].enumerated() where w.contains(where: l.contains) { return i + 1 }
        return nil
    }
    /// The heading: the first line in which at least two cells have a known meaning, or the only column is called "name". A single
    /// known word is enough if no other cell of the line is a name («المسؤول | الأبناء»).
    private mutating func findHeading() {
        func fits(_ r: Table.Row, sure: Bool) -> [Role?]? {
            let g = r.cells.map(TableReader.role), known = g.compactMap { $0 }.count, filled = r.cells.filter { !$0.isEmpty }.count
            if sure { return known >= 2 && (known * 2 >= filled || known >= 3) || known == 1 && filled == 1 && g.contains(.name) ? g : nil }
            return known == 1 && filled > 1 && g.contains { r in r == .name || r?.age != nil } && !r.cells.contains(where: isName) ? g : nil
        }
        for sure in [true, false] { for (i, r) in rows.prefix(sure ? 15 : 4).enumerated() {
            // «Ata | Evlatlar»: one word is a title and stands above names, although the other one could be a name
            func stands(_ k: Int) -> Bool { TableReader.role(r.cells[k])?.age ?? -1 >= 0 && r.cells.filter(isName).count < 2 && !isName(r.cells[k]) && rows.count > 1 && rows.dropFirst().allSatisfy { !$0.cells.indices.contains(k) || TableReader.role($0.cells[k]) == nil } }
            guard let g = fits(r, sure: sure) ?? (!sure && i == 0 && r.cells.filter { !$0.isEmpty }.count > 1 && r.cells.indices.contains(where: stands) ? r.cells.map(TableReader.role) : nil) else { continue }
            heading = r.cells; roles = g.map { $0 ?? .unknown } + Array(repeating: .unknown, count: width - r.cells.count)
            for t in rows[..<i] { reader.line = t.line; reader.skip(t.cells.joined(separator: " "), .notNames) }
            line = r.line; rows.removeFirst(i + 1); return
        } }
    }
    /// The line of the heading.
    private var line = 0
    private func title(_ i: Int) -> String { heading.indices.contains(i) ? heading[i] : "" }
    private func isKnown(_ key: String) -> Bool { reader.known(key) || key.split(separator: " ").first.map { reader.known(String($0)) } ?? false }
    private func isName(_ s: String) -> Bool { reader.mentions(s).first.map { isKnown($0.key) } ?? false }
    /// Is this a sheet of names? It has a heading we know, or known names in many of its cells.
    func holdsNames() -> Bool {
        var t = self; t.findHeading(); if t.roles.contains(where: { $0 == .name || $0.age != nil || $0.isGeneration }) { return true }
        let c = rows.prefix(100).flatMap(\.cells).filter(Letters.hasLetter); return c.filter(isName).count * 5 >= c.count * 2 && !c.isEmpty
    }

    // MARK: reading
    private enum Layout { case lines, numbers, people, generations, families(carry: Bool), steps }
    private var layout = Layout.people
    private var fathersFirst: Bool { switch layout { case .families, .generations: return true; default: return roles.firstIndex(of: .father).map { f in roles.firstIndex(of: .name).map { f < $0 } ?? true } ?? false } }
    /// Columns of one generation each, the oldest first (`generations`, `families`). An empty one: a generation is missing between two columns.
    private var levels: [[Int]] = []

    mutating func run() {
        guard width > 0 else { return }
        if childrenBelowTheirFather() { return }
        findHeading()
        let own = heading.map { Letters.words($0) }
        rows = rows.filter { r in
            if !own.isEmpty, r.cells.count >= own.lastIndex(where: { !$0.isEmpty }) ?? 0, zip(r.cells, own).allSatisfy({ Letters.words($0) == $1 }) { return false }                  // heading repeated on every printed page
            guard let f = r.cells.first(where: { !$0.isEmpty }) else { return false }
            let w = Letters.words(f), rest = r.cells.filter { !$0.isEmpty }.dropFirst()
            // «المجموع الكلي | 12»: a word that counts, beside nothing but numbers
            if !w.allSatisfy(reader.known), w.contains(where: TableReader.counts.contains), rest.allSatisfy({ $0.first!.isNumber || !Letters.hasLetter($0) }) { reader.line = r.line; reader.skip(r.cells.joined(separator: " "), .notNames); return false }
            // «فرع محمد», "Ahmet kolu" alone in its row: a heading, the columns say who belongs where
            if rest.isEmpty, roles.isEmpty ? width > 1 : roles.filter(\.isPerson).count > 1, w.count > 1, Words.kids[w[0]]?.form == .construct || Words.title.contains(w[0]) || Words.titleEnd.contains(w.last!) || ["kolu", "dali", "branch"].contains(w.last!) { reader.line = r.line; reader.skip(f, .notNames); return false }
            // «ملاحظة: يوجد نقص في فرع زيد»
            if ["ملاحظه", "ملاحظات", "ملحوظه", "تنبيه", "not", "notlar", "note", "notes"].contains(w.first ?? "") && w.count > 1 && (f.contains(":") || r.cells.filter { !$0.isEmpty }.count == 1) { reader.line = r.line; reader.skip(r.cells.joined(separator: " "), .notNames); return false }
            return true
        }
        repeatAbove()
        // a line above a table without headings that is no name we know. Above an empty cell it is the father of what follows
        while roles.isEmpty, width > 1, rows.count > 2, let r = rows.first, let f = r.cells.filter({ !$0.isEmpty }).only, !isName(f), rows[1].cells.first?.isEmpty == false, rows[1].cells.filter({ !$0.isEmpty }).count > 1 { reader.line = r.line; reader.skip(f, .notNames); rows.removeFirst() }
        if roles.isEmpty { guess(); cutSurname() } else { fathersWords(); cutSurname(); settle() }
        if let i = roles.firstIndex(of: .name) { lineages = holdsLineages(i) }
        cutFamilies()
        switch layout {
        case .lines: byLine()
        case .numbers: byNumber()
        case .people: byPerson()
        case .generations: byGeneration()
        case .families(let carry): byFamily(carry: carry)
        case .steps: byStep()
        }
        let g = roles.filter(\.isGeneration).count
        columns = g > 3 ? [Text3(ar: Grammar.count(g, .generation, .ar), tr: Grammar.count(g, .generation, .tr), en: Grammar.count(g, .generation, .en))] : roles.compactMap(\.title)
        reportColumns()
    }
    /// A column that holds names and was not used is never passed over in silence.
    private mutating func reportColumns() {
        for i in roles.indices where roles[i] == .unknown || roles[i] == .wife {
            let c = column(i); guard c.names * 2 > c.filled || heading.isEmpty && !c.keys.isEmpty, c.filled > 0 else { continue }
            let n = title(i), l = reader.family.language, some = Array(rows.compactMap { $0.cells.indices.contains(i) && !$0.cells[i].isEmpty ? $0.cells[i] : nil }.prefix(4))
            let t = n.isEmpty ? Text3(ar: "العمود \(i + 1)", tr: "\(i + 1). sütun", en: "Column \(i + 1)")[l] : Text3(ar: "عمود «\(n)»", tr: "“\(n)” sütunu", en: "Column “\(n)”")[l]
            reader.line = line > 0 ? line : rows.first?.line ?? 0
            reader.skip(t + ": " + some.prefix(3).joined(separator: l == .ar ? "، " : ", ") + (some.count > 3 ? " …" : ""), roles[i] == .wife ? .wife : .column); reader.reading.unusedColumns.append(n.isEmpty ? t : n)
        }
    }
    /// What a column holds, from its first rows.
    private struct Column { var filled = 0, names = 0, several = 0, keys: Set<String> = []; var holdsNames: Bool { filled > 0 && names * 2 > filled } }
    private func column(_ i: Int) -> Column {
        var c = Column()
        for r in rows.prefix(2000) where r.cells.indices.contains(i) && !r.cells[i].isEmpty {
            c.filled += 1; guard has(r.cells, i) else { continue }
            let m = reader.mentions(r.cells[i]); if let f = m.first { c.keys.insert(f.key); if isKnown(f.key) { c.names += 1 } }; if m.count > 1 { c.several += 1 }
        }
        return c
    }
    /// «لا يوجد», "unknown", or no letters at all.
    private static func isNothing(_ s: String) -> Bool { !Letters.hasLetter(s) || ["لا يوجد", "لايوجد", "لا احد", "غير معروف", "غير معروفه", "غير معلوم", "مجهول", "لا يعرف", "لم يذكر", "yok", "bilinmiyor", "belli degil", "unknown", "none", "null", "nan", "n a"].contains(Letters.words(s).joined(separator: " ")) }
    private func has(_ r: [String], _ i: Int) -> Bool { r.indices.contains(i) && !TableReader.isNothing(r[i]) }
    /// A ditto mark (" // =) means the cell above.
    private mutating func repeatAbove() {
        var above = [String](repeating: "", count: width)
        for k in rows.indices { for i in rows[k].cells.indices where !rows[k].cells[i].isEmpty {
            let s = rows[k].cells[i], signs = s.filter { !$0.isWhitespace && $0 != "ـ" && $0 != "-" }
            if !["", "/", "'", "’"].contains(signs) && signs.allSatisfy({ "\"″”“״〃=/'’".contains($0) }) || ["نفسه", "نفس السابق", "كما سبق", "مثل السابق", "ayni", "same", "ditto"].contains(Letters.words(s).joined(separator: " ")) { rows[k].cells[i] = above[i] }
            above[i] = rows[k].cells[i]
        } }
    }
    /// «أبناء سالم | أبناء حمد» as headings: every column holds the children of one man.
    private mutating func childrenBelowTheirFather() -> Bool {
        for (i, r) in rows.prefix(5).enumerated() {
            let f = r.cells.map { c -> Mention? in let w = c.split(separator: " ", maxSplits: 1).map(String.init); guard w.count == 2, let k = Words.kids[Letters.fold(w[0])], k.form == .construct, !k.grand, isName(w[1]) else { return nil }; return father(w[1]) }
            guard f.compactMap({ $0 }).count > 1, f.compactMap({ $0 }).count == r.cells.filter({ !$0.isEmpty }).count else { continue }
            for t in rows[..<i] { reader.line = t.line; reader.skip(t.cells.joined(separator: " "), .notNames) }
            for x in rows[(i + 1)...] { reader.line = x.line; for (k, c) in x.cells.enumerated() where has(x.cells, k) {
                guard k < f.count, let p = f[k] else { reader.skip(c, .noName); continue }
                for var m in kids(c, below: p, plural: true) { m.up = [p] + p.up; reader.add(m, below: nil) }
            } }
            columns = [Role.father.title!, Role.child(1).title!]; return true
        }
        return false
    }

    /// Gives every column its meaning: from its heading, its place beside the others, and what it holds.
    private mutating func settle() {
        func all(_ f: (Role) -> Bool) -> [Int] { roles.indices.filter { f(roles[$0]) } }
        // one heading above several columns (a merged cell): those without one belong to it
        for i in roles.indices.dropFirst() where roles[i] == .unknown && title(i).isEmpty && column(i).holdsNames { if let a = roles[i - 1].age, a > 0 { roles[i] = roles[i - 1] } }
        // «الأول | الثاني | الثالث»: from the oldest down, or from the man up?
        let numbered = all { if case .nameAt = $0 { return true }; return false }
        if !roles.contains(.name), roles.contains(where: \.isGeneration) { for i in numbered { if case .nameAt(let n) = roles[i] { roles[i] = .generation(n) } } }          // «الجيل الأول | الثاني»
        if !roles.contains(.name), numbered.count > 1 {
            let down = column(numbered[0]).keys.count < column(numbered.last!).keys.count
            for i in numbered { if case .nameAt(let n) = roles[i], down || n == 1 { roles[i] = down ? .generation(n) : .name } }
        }
        // «الاسم الثاني» is the father, «الاسم الثالث» the grandfather. In Latin letters a second name is often his own.
        for i in numbered { if case .nameAt(let n) = roles[i] {
            let up: Role = n == 2 ? .father : .grandfather(n - 1), c = column(i)
            let climbs = Letters.hasArabic(title(i)) || roles.firstIndex(of: .name).map { !column($0).keys.isDisjoint(with: c.keys) } ?? false
            roles[i] = !roles.contains(.name) || roles.contains(up) || !climbs ? .unknown : c.filled > 1 && c.keys.count == 1 && isFamily(c.keys.first!) ? .family : up
        } }
        // «الجد الأول | الجد الثاني | الأب»: people count from the oldest or from the nearest one; the place beside the father tells
        let old = all(\.isGrandfather)
        if old.count > 1, old.contains(where: { TableReader.generation(Letters.words(title($0))) != nil }), let a = roles.firstIndex(of: .father) ?? roles.firstIndex(of: .name) ?? all({ $0.age ?? 0 > 0 }).first {
            for (n, i) in old.sorted(by: { abs($0 - a) < abs($1 - a) }).enumerated() { roles[i] = .grandfather(n + 2) }
        }
        giveOwners(); if let l = roles.firstIndex(of: .level) { roles[l] = .ignore; if roles.contains(.name), !roles.contains(where: { $0.age != nil || $0 == .fatherID }), countsSteps(l) { level = l; layout = .steps; return }; level = l; counted = rows.allSatisfy { step($0) != nil } }
        var seen = Set<Role>()
        for i in roles.indices where owner[i] == nil { switch roles[i] { case .child, .daughter, .generation, .ignore, .family, .wife, .unknown: break; default: if !seen.insert(roles[i]).inserted { roles[i] = .unknown } } }

        var ofRow = false
        if let n = roles.firstIndex(of: .name) {
            for i in all(\.isGeneration) { roles[i] = .unknown }
            // «الاسم | ابن»: whose son he is
            if !roles.contains(.father), !roles.contains(.fatherID), let i = roles.indices.first(where: { roles[$0] == .child(1) && ["ابن", "ولد"].contains(Letters.words(title($0)).joined()) }) { roles[i] = .father }
            let up = roles.contains(.father) || roles.contains(.fatherID)
            if !up { for i in all(\.isGrandfather) { roles[i] = .unknown } }
            // «الاسم | الأبناء»: the man of the row is the father
            if !up, !all({ $0.age ?? 0 > 0 }).isEmpty { roles[n] = .father; ofRow = true } else { for i in all({ $0.age ?? 0 > 1 }) { roles[i] = .unknown } }
        } else {
            let kin = all { $0.age != nil || $0.isGeneration }, young = kin.filter { roles[$0].age ?? 0 > 0 }, new = all { $0 == .unknown }.filter { column($0).holdsNames }
            if kin.isEmpty { if let i = new.first ?? all({ $0 == .unknown }).first { roles[i] = .name } }
            else if young.isEmpty, !kin.contains(where: { roles[$0].isGeneration }), let i = new.first ?? (kin.count == 1 ? all { $0 == .unknown }.first : nil) { roles[i] = .name }
            else if young.count == kin.count, let i = new.first(where: { column($0).several == 0 }) { roles[i] = .father }          // «المسؤول | الأبناء»
            else if kin.count == 1 { roles[kin[0]] = .name }
        }
        if !roles.contains(.name) { order(); fathersInfo = ofRow; return }
        if roles.contains(.id), roles.contains(.fatherID) || showsPlaces(roles.firstIndex(of: .id)!) { layout = .numbers }
        else if roles.allSatisfy({ [.name, .ignore, .family, .wife, .unknown].contains($0) }) { layout = .lines } else { layout = .people }
    }
    /// «الأب | الميلاد | الابن | الميلاد»: such a column belongs to the person left of it. Its number → the column of the person. All others belong to the person the row is about.
    private var owner: [Int: Int] = [:]
    private mutating func giveOwners() {
        let people = roles.indices.filter { roles[$0].isPerson }; guard people.count > 1 else { return }
        for f in [Role.birth, .death, .late, .sex, .note] {
            let at = roles.indices.filter { roles[$0] == f }; guard let a = at.first, let b = at.last else { continue }
            guard people.contains(where: { a < $0 && $0 < b }) || !roles.contains(.name) && people.contains(where: { a < $0 }) && people.contains(where: { $0 < a }) else { continue }
            for i in at { if let p = a < people[0] ? people.first(where: { $0 > i }) : people.last(where: { $0 < i }) { owner[i] = p } }
        }
    }
    /// The rows of a column that names the father in words («ابن سالم», "Mehmet'in kızı"), whatever its heading is, are made his name. `girls`: lines of daughters.
    private var girls: Set<Int> = []
    private mutating func fathersWords() {
        func father(_ s: String) -> (name: String, girl: Bool)? {
            let c = s.split(separator: " ").map(String.init), w = c.map { Letters.key($0) }; guard c.count > 1 else { return nil }
            let first = Words.sonJoin.contains(w[0]) || w[0] == "ابن", girl = Words.daughterJoin.contains(w[0]) || w[0] == "ابنه"
            if first || girl { let n = c.dropFirst().joined(separator: " "); return isName(n) ? (n, girl) : nil }
            guard ["oglu", "kizi", "cocugu"].contains(w.last!) else { return nil }
            var n = c.dropLast().joined(separator: " "); if let a = n.lastIndex(where: { "'’".contains($0) }) { n = String(n[..<a]) }
            return isName(n) ? (n, w.last == "kizi") : nil
        }
        guard roles.contains(.name), !roles.contains(.fatherID), let i = roles.firstIndex(of: .father) ?? roles.firstIndex(of: .unknown) else { return }
        // «الاسم | الأب» with «سالم | », «حمد | 1»: his number, or the number of his line
        if roles[i] == .father, case let n = rows.compactMap({ $0.cells.indices.contains(i) && !$0.cells[i].isEmpty ? Int(Letters.plain($0.cells[i])) : nil }), !n.isEmpty, n.count == rows.filter({ $0.cells.indices.contains(i) && !$0.cells[i].isEmpty }).count {
            if !roles.contains(.id) { guard n.contains(1), n.max()! <= rows.count else { return }; for k in rows.indices { rows[k].cells += Array(repeating: "", count: width - rows[k].cells.count) + ["\(k + 1)"] }; width += 1; roles.append(.id); heading += Array(repeating: "", count: width - heading.count) }
            roles[i] = .fatherID; return
        }
        for i in roles[i] == .father ? [i] : roles.indices.filter({ roles[$0] == .unknown }) {
            let all = rows.indices.filter { has(rows[$0].cells, i) }, said = all.filter { father(rows[$0].cells[i]) != nil }; guard !said.isEmpty, said.count * 2 >= all.count else { continue }
            for k in all where Letters.words(rows[k].cells[i]).contains(where: Words.wife.contains) { reader.line = rows[k].line; reader.skip(rows[k].cells.joined(separator: " "), .wife); rows[k].cells = [] }          // «زوجة سالم»
            defer { rows.removeAll { $0.cells.isEmpty } }
            for k in said { let f = father(rows[k].cells[i])!; rows[k].cells[i] = f.name; if f.girl { girls.insert(rows[k].line) } }
            if roles[i] == .unknown { for k in all where !said.contains(k) && !rows[k].cells.isEmpty && !isName(rows[k].cells[i]) { rows[k].cells[i] = "" }; roles[i] = .father }          // «الجد», "kurucu" beside the oldest one
            return
        }
    }
    /// Birth, death and notes of a row are about the father, not about his children.
    private var fathersInfo = false

    /// Puts columns of relatives into the order of their generations, whatever mix of words stands above them.
    private mutating func order() {
        if owner.isEmpty { giveOwners() }
        var kin = roles.indices.filter { roles[$0].age != nil || roles[$0].isGeneration }
        let ages = kin.compactMap { roles[$0].age }; var youngFirst = false
        func between(_ a: Int, _ b: Int) -> Int? { (min(a, b) + 1..<max(a, b)).first { roles[$0] == .unknown && column($0).holdsNames } }
        if ages.isEmpty {
            func number(_ i: Int) -> Int { if case .generation(let n) = roles[i] { return n }; return 0 }
            kin.sort { (number($0), $0) < (number($1), $1) }
            for i in kin {
                if let l = levels.last?.last, number(l) == number(i) { levels[levels.count - 1].append(i); continue }
                if let l = levels.last?.last { for n in number(l) + 1..<max(number(l) + 1, number(i)) { if let x = between(l, i), !levels.contains([x]) { roles[x] = .generation(n); levels.append([x]) } else { levels.append([]) } } }
                levels.append([i])
            }
            layout = .generations; return
        }
        if zip(ages, ages.dropFirst()).contains(where: >) {
            if zip(ages, ages.dropFirst()).contains(where: <) { kin = kin.filter { roles[$0].age != nil }.sorted { (roles[$0].age!, $0) < (roles[$1].age!, $1) } } else { kin.reverse(); youngFirst = true }
        }
        var last: (column: Int, age: Int?)?
        for i in kin {
            let a = roles[i].age
            if let l = last, let a, a == l.age { levels[levels.count - 1].append(i); continue }
            // «الأب | الأحفاد»: their fathers are missing, and nobody is hung one step too high
            if let l = last, let a, a > 1 { for _ in 0..<max(0, l.age ?? 1 > 0 ? a - (l.age ?? a - 1) - 1 : a - levels.count) { if let x = between(l.column, i), !levels.contains([x]) { roles[x] = .child(a - 1); levels.append([x]) } else { levels.append([]) } } }
            levels.append([i]); last = (i, a)
        }
        layout = levels.count > 2 && !rowsArePeople(youngFirst) ? .generations : .families(carry: levels.count == 2 && !youngFirst)
    }
    /// One line per person («اسم الابن | اسم الأب | اسم الجد»), or one column per generation? In the first case a father and his son of
    /// one line stand once more in other lines, one step further.
    private func rowsArePeople(_ youngFirst: Bool) -> Bool {
        // «الجد | الأبناء | الأحفاد» goes down from one man, whatever the names are
        if !youngFirst, roles.contains(where: { $0.isGeneration || $0.age ?? 0 > 1 }) { return false }
        let n = levels.count; var low = Set<String>(), high = Set<String>(), tops = Set<String>(), lone = 0, filled = 0
        for r in rows {
            let k = levels[(n - 3)...].map { l in l.first { has(r.cells, $0) }.flatMap { reader.mentions(r.cells[$0]).first?.key } }
            if let a = k[0] { tops.insert(a); if let b = k[1] { high.insert(a + "|" + b) } }
            if let c = k[2] { filled += 1; if let b = k[1] { low.insert(b + "|" + c) } else { lone += 1 } }
        }
        let twice = high.intersection(low).count
        return youngFirst ? lone * 3 <= filled || twice > 0 : twice * 2 >= high.count && twice > 0 && tops.count > 1
    }

    /// No headings: the contents tell.
    private mutating func guess() {
        roles = Array(repeating: .unknown, count: width)
        struct Column { var filled = 0, letters = 0, numbers = 0, dates = 0, dead = 0, several = 0, known = 0, remarks = 0, keys: Set<String> = [], values: Set<String> = [] }
        var c = Array(repeating: Column(), count: width)
        for r in rows.prefix(3000) { for (i, x) in r.cells.enumerated() where !x.isEmpty {
            c[i].filled += 1; let p = Letters.plain(x)
            if Letters.hasLetter(p), LifeDate.parse(p) == nil || Letters.words(p).count > 3 { c[i].letters += 1; let k = Letters.key(p), m = reader.mentions(x); c[i].keys.insert(k); if TableReader.isLate(p) != nil, m.isEmpty { c[i].dead += 1 }; if m.count > 1, m.allSatisfy({ isKnown($0.key) }) { c[i].several += 1 }; if isName(x) { c[i].known += 1 } else if SpokenRemarks.isRemark(reader.tokenizer.tokens(p).filter { $0.isWord }, reader.known) { c[i].remarks += 1 } }
            else if TableReader.place(p) != nil { if let y = Int(p.trimmingCharacters(in: .whitespaces)), (1250...1500).contains(y) || (1750...2050).contains(y) { c[i].dates += 1 }; c[i].numbers += 1; c[i].values.insert(p.trimmingCharacters(in: .whitespaces)) } else if LifeDate.parse(p) != nil { c[i].dates += 1 }
        } }
        for i in c.indices where c[i].filled > 0 { if c[i].dead * 2 > c[i].filled { roles[i] = .late } else if c[i].remarks * 2 > c[i].letters { roles[i] = .ignore } }          // his town, his job
        var names = c.indices.filter { c[$0].letters * 2 > c[$0].filled && roles[$0] == .unknown }
        // words that are no names and stand in no other column, beside two columns of names
        let sure = names.filter { i in c[i].known * 2 >= c[i].letters || names.contains { $0 != i && !c[$0].keys.isDisjoint(with: c[i].keys) } }; if sure.count > 1 { names = sure }
        let numbers = c.indices.filter { c[$0].numbers * 10 >= c[$0].filled * 9 && c[$0].numbers > 1 }
        guard let first = names.first else { return }
        // number and father's number, or numbers like 1.2.3
        for a in numbers where c[a].values.count == c[a].filled {
            if let b = numbers.first(where: { $0 != a && c[$0].values.count < c[$0].filled + 1 && c[$0].values.filter(c[a].values.contains).count * 10 >= c[$0].values.count * 8 && c[$0].filled <= c[a].filled && !(c[$0].values == c[a].values) }) { roles[a] = .id; roles[b] = .fatherID; roles[first] = .name; layout = .numbers; return }
        }
        if let a = numbers.first(where: showsPlaces) { roles[a] = .id; roles[first] = .name; layout = .numbers; dates(c.map(\.dates)); return }
        if names.count == 1 { roles[first] = .name; dates(c.map(\.dates)); layout = roles.contains { $0 != .name && $0 != .unknown && $0 != .ignore } ? .people : .lines; return }
        // cells with several names hold children; the column with single names beside them is their father
        let many = names.filter { c[$0].several > 0 }, one = names.filter { c[$0].several == 0 }
        if !many.isEmpty, !one.isEmpty, one.max()! < many.min()! || one.min()! > many.max()! {
            let up = one.max()! < many.min()! ? one : one.reversed()
            for (n, i) in up.enumerated() { let k = up.count - n; roles[i] = k == 1 ? .father : .grandfather(k) }
            for i in many { roles[i] = .child(1) }
            order(); return
        }
        func key(_ r: Table.Row, _ i: Int) -> String? { i < r.cells.count && !r.cells[i].isEmpty ? Letters.key(r.cells[i]) : nil }
        func pair(_ r: Table.Row, _ a: Int, _ b: Int) -> String? { key(r, a).flatMap { x in key(r, b).map { x + "|" + $0 } } }
        let some = rows.prefix(3000), single = some.filter { r in names.filter { key(r, $0) != nil }.count == 1 }.count
        let a = c[names[0]].keys.count, b = c[names[1]].keys.count
        // an empty cell in front of names: the same man as above
        let steps = some.contains { r in key(r, names[0]) == nil && names.contains { key(r, $0) != nil } }
        dates(c.map(\.dates))
        if names.count == 2, single == 0 && a < b || steps && single < some.count { roles[names[0]] = .father; roles[names[1]] = .child(1); order(); return }
        var people = !(single * 10 > some.count * 7 || steps || a < b && !(names.count == 2 && some.count < 4 && single == 0))
        if names.count > 2 {
            // one line per man: what stands beside him about his father («راشد | ناصر») stands in the father's own line one step further
            let up = Set(some.compactMap { pair($0, names[0], names[1]) }), down = Set(some.compactMap { pair($0, names[1], names[2]) })
            let far = some.compactMap { pair($0, names[1], names[2]) }, near = some.compactMap { pair($0, names[0], names[1]) }, x = far.filter(up.contains).count, y = near.filter(down.contains).count
            // two men with the same father and the same name are one man
            let twice = near.count - up.count, son = names[names.count - 1], ends = some.filter { key($0, son) != nil }
            if y > x, y * 2 >= near.count, c[names[0]].keys.count > 1 { roles[names[0]] = .grandfather(2); roles[names[1]] = .father; roles[names[2]] = .name; layout = .people; return }
            if x > y, x * 2 >= far.count, !steps { people = true } else if people, twice > 0, Set(ends.map { r in names.map { key(r, $0) ?? "" } }).count == ends.count, a < c[names[names.count - 1]].keys.count { people = false }
        }
        guard people else { for (n, i) in names.enumerated() { roles[i] = .generation(n + 1) }; order(); return }
        roles[names[0]] = .name; roles[names[1]] = .father
        // a third column holds his grandfather if the father's own line does not say otherwise. If it does, that is another man of this name, provided the column holds names that come back
        // among the people beside it; a town or a surname does not
        var known: [String: Set<String>] = [:]; for r in some { if let n = key(r, names[0]), let f = key(r, names[1]) { known[n, default: []].insert(f) } }
        for (n, i) in names.dropFirst(2).prefix(4).enumerated() {
            let before = names[n + 1], said = some.compactMap { r -> Bool? in key(r, before).flatMap { known[$0] }.flatMap { f in key(r, i).map(f.contains) } }, women = c[i].keys.filter(KnownNames.isFemale).count
            let men = c[i].known * 4 >= c[i].letters * 3 && names.contains { $0 < i && !c[$0].keys.isDisjoint(with: c[i].keys) }
            if !men && said.filter({ !$0 }).count * 2 > said.count || women * 2 > c[i].keys.count { break }
            roles[i] = .grandfather(n + 2)
        }
    }
    private mutating func dates(_ d: [Int]) {
        let i = d.indices.filter { d[$0] > 0 && roles[$0] == .unknown }; guard let a = i.first else { return }
        // names between two of them: each is the birth of the one beside it
        if i.count > 1, (a..<i.last!).contains(where: { d[$0] == 0 && roles[$0] == .unknown && column($0).holdsNames }) { for k in i { roles[k] = .birth }; return }
        roles[a] = .birth; if i.count == 2 { roles[i[1]] = .death }
    }

    // MARK: cells
    /// «متوفى», "sağ", "x", "yes", ✓ … nil when the cell says nothing about it. `marks`: the column is called «متوفى».
    static func isLate(_ s: String, marks: Bool = false) -> Bool? {
        let w = Letters.words(s)
        if w.isEmpty { return s.contains { "✓✔√☑✅+†".contains($0) } ? true : s.contains { "✗✘❌☐".contains($0) } ? false : nil }
        let j = w.joined(separator: " ")
        if ["حي", "حيه", "علي قيد الحياه", "لا", "sag", "yasiyor", "hayatta", "hayir", "no", "alive", "living", "false", "0"].contains(j) || (w.contains("قيد") && w.contains("الحياه")) { return false }
        if ["نعم", "x", "evet", "yes", "true", "1", "ميت", "ميته", "متوفي", "متوفيه", "متوفاه"].contains(j) || marks && ["م", "ت", "و", "v", "d"].contains(j) { return true }
        for p in Words.deadOne + Words.deadBefore where w.count >= p.count && w.indices.contains(where: { $0 + p.count <= w.count && Array(w[$0..<($0 + p.count)]) == p }) { return true }
        return nil
    }
    private func cell(_ r: [String], _ role: Role, of p: Int? = nil) -> String { roles.indices.first { roles[$0] == role && owner[$0] == p }.flatMap { r.indices.contains($0) ? r[$0] : nil } ?? "" }

    /// What the other columns of a row say about the person. `of`: only those that belong to the person of this column.
    private func complete(_ m: inout Mention, _ r: [String], of p: Int? = nil) {
        if p != nil, owner.isEmpty { return }
        let late = cell(r, .late, of: p), death = cell(r, .death, of: p), birth = cell(r, .birth, of: p), sex = Letters.words(cell(r, .sex, of: p)).first ?? ""
        let marks = roles.firstIndex(of: .late).map { i in Letters.words(title(i)).contains { ["متوفي", "المتوفي", "deceased", "rahmetli", "merhum"].contains($0) } } ?? false
        if TableReader.isLate(late, marks: marks) == true { m.dead = true }
        if let d = LifeDate.parse(death) { m.death = d; m.dead = true } else if TableReader.isLate(death) == true { m.dead = true } else if TableReader.isLate(death) == nil, !TableReader.isNothing(death) { m.add(note: death) }
        if let d = LifeDate.parse(late) { m.death = m.death ?? d; m.dead = true }
        if let b = LifeDate.parse(birth) { m.birth = b }
        if Words.girlMark.contains(sex) || ["انثي", "بنت", "bayan", "kadin", "k"].contains(sex) { m.sex = .female } else if Words.boyMark.contains(sex) || ["ذكر", "bay", "e"].contains(sex) { m.sex = .male }
        if p == nil { if girls.contains(reader.line) { m.sex = m.sex ?? .female }; m.mother = mother(r) ?? m.mother }
        remark(Letters.clean(cell(r, .note, of: p)), &m)
    }
    private func mother(_ r: [String]) -> String? { let m = Letters.clean(cell(r, .mother)); return Letters.hasLetter(m) && !TableReader.isNothing(m) ? m : nil }
    /// «توفي رحمه الله عام 1420» in the notes says it about him, «توفي والده» about somebody else.
    private func remark(_ s: String, _ m: inout Mention) {
        guard !s.isEmpty else { return }
        let others = TableReader.set("والده والدته أبوه أمه أبيه زوجته زوجها الزوجة ابنه ابنته ابن بنت أخوه أخته أخيه جده جدته عمه خاله أولاده أبناؤه babası annesi eşi oğlu kızı kardeşi dedesi father mother wife husband son daughter brother sister")
        var only = true, said = false
        for p in reader.tokenizer.tokens(Letters.plain(s)).split(whereSeparator: { t in if case .comma = t.kind { return true }; if case .stop = t.kind { return true }; return t.isDash }) {
            if p.contains(where: { $0.isWord && others.contains($0.key) }) { only = false; continue }
            for t in p { switch t.kind {
                case .dead(.one, _): m.dead = true; said = true
                case .remark(dead: true): m.dead = true; only = false
                case .died(let d): m.dead = true; m.death = m.death ?? d; said = true
                case .date(let d): if said { m.death = m.death ?? d } else { only = false }
                case .word: if !Words.dateFill.contains(t.key) { only = false }
                default: break
            } }
        }
        if !only || !said { m.add(note: s) }
    }
    /// The one person a cell of names speaks of.
    private mutating func person(_ s: String, fatherKey: String? = nil) -> Mention? {
        for c in reader.chunks(reader.tokenizer.tokens(TextReader.Mark(Letters.plain(s)).rest)) {
            switch c {
            case .person(let p), .sibling(let p): return p
            case .spaced(let u):
                // «سعد راشد» beside the father «راشد»
                if let f = fatherKey, u.count > 1, Letters.key(u[1]) == f { return Mention(name: u[0]) }
                if fatherKey != nil { return Mention(name: u.joined(separator: " ")) }
                switch reader.spaced {
                case .lineage: return Mention(name: u[0], up: u.dropFirst().map { Mention(name: $0) })
                case .oneName: return Mention(name: u.joined(separator: " "))
                case .siblings: return nil
                case .ask: reader.unread(u, nil); return nil
                }
            default: continue
            }
        }
        return nil
    }
    /// A man named as somebody's father: «سالم راشد علي» is سالم with his father and grandfather, unless the list has a man of this double name.
    private mutating func father(_ s: String) -> Mention? {
        if let u = units(s), u.count > 1, Letters.hasArabic(s), !own.contains(Letters.key(u.joined(separator: " "))), u.count > 2 || own.contains(Letters.key(u[0])) || !KnownNames.isDouble(Letters.key(u[0]), Letters.key(u[1])), isKnown(Letters.key(u[0])), isKnown(Letters.key(u[1])) { return person(written(s), fatherKey: "") }
        return person(s, fatherKey: "")
    }
    /// The names of the list as they stand in their cells.
    private lazy var own: Set<String> = { guard let i = roles.firstIndex(of: .name) else { return [] }; return Set(rows.compactMap { $0.cells.indices.contains(i) ? Letters.key($0.cells[i]) : nil }) }()
    /// Everybody a cell of children names. «حمد سالم» beside the father سالم is one son; «حمد زيد سعد» may be three.
    private mutating func kids(_ s: String, below f: Mention?, plural: Bool, father e: Int? = nil) -> [Mention] {
        if let u = units(s), u.count > 1, u.count > 4 || plural && u.allSatisfy({ isKnown(Letters.key($0)) }) {
            if let f, Letters.key(u[1]) == f.key { return [Mention(name: u[0])] }
            if reader.spaced == .siblings { return u.map { Mention(name: $0) } }
            if reader.spaced == .ask, u.count > 2 || !KnownNames.isDouble(Letters.key(u[0]), Letters.key(u[1])) { reader.unread(u, e ?? f.map { reader.father($0) }); return [] }
        }
        return reader.mentions(s)
    }

    /// «Ad Soyad | Baba Adı»: the fathers stand without the name of the family, which most people of the list carry. If they stand with it, too, nothing is cut.
    private mutating func cutSurname() {
        guard let c = roles.firstIndex(of: .name) else { return }
        func text(_ r: Table.Row, _ i: Int) -> [Substring] { r.cells.indices.contains(i) ? r.cells[i].split(separator: " ") : [] }
        func end(_ w: [Substring]) -> String? { w.count > 1 ? Letters.key(String(w.last!)) : nil }
        let last = Dictionary(grouping: rows.compactMap { end(text($0, c)) }) { $0 }.max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }
        guard let l = last, l.value.count > 1, l.value.count * 2 > rows.count, !Letters.hasArabic(l.key) else { return }
        let others = roles.indices.filter { roles[$0].isPerson && $0 != c }, up = rows.flatMap { r in others.flatMap { i in r.cells.indices.contains(i) ? r.cells[i].split { ",;،".contains($0) }.map { $0.split(separator: " ") } : [] } }.filter { !$0.isEmpty }
        let short = Set(rows.compactMap { r -> String? in let w = text(r, c); return end(w) == l.key ? Letters.key(w.dropLast().joined(separator: " ")) : nil })
        guard Letters.words(title(c)).contains(where: { $0.hasPrefix("soy") }) || up.contains(where: { short.contains(Letters.key($0.joined(separator: " "))) }), up.isEmpty || up.contains(where: { end($0) != l.key }) else { return }
        for k in rows.indices { for i in [c] + others { let w = text(rows[k], i); if end(w) == l.key { rows[k].cells[i] = w.dropLast().joined(separator: " ") } } }
    }

    // MARK: lineages without «بن»
    /// Does the column of names hold whole lineages («راكان بدر حمد سالم راشد»)? Decided once, for lines of any length.
    private var lineages = false, families: Set<String> = []
    /// The names of a cell that have nothing between them, or nil if there is a sign or a word like «بن».
    private func units(_ s: String) -> [String]? {
        var o: [[String]] = [], join = false
        for t in reader.tokenizer.tokens(TextReader.Mark(Letters.plain(s)).rest) {
            if t.isSeparator || t.isColon || t.isArrow || t.isWord && (Words.sonJoin.contains(t.key) || Words.daughterJoin.contains(t.key) || Words.conj.contains(t.key) || Words.kids[t.key] != nil && t.key != "بيت") { return nil }
            guard t.isWord else { continue }
            if t.key == "ال", !o.isEmpty { break }                                   // «آل فهيد»
            if join || ["الدين", "الله", "الاسلام", "الزهراء"].contains(t.key) && !o.isEmpty { o[o.count - 1].append(t.text) } else { o.append([t.text]) }
            join = ["عبد", "ابو", "ابي", "ام", "ذو"].contains(t.key) || Letters.titles.contains(t.key) && o.last!.count == 1
        }
        return o.map { $0.joined(separator: " ") }
    }
    private func isFamily(_ key: String) -> Bool { key.hasPrefix("ال") && key.count > 4 && !reader.known(key) }
    private mutating func holdsLineages(_ c: Int) -> Bool {
        if reader.spaced == .siblings || reader.spaced == .oneName { return false }
        let all = rows.compactMap { r in r.cells.indices.contains(c) ? units(r.cells[c])?.map { Letters.key($0) } : nil }.filter { $0.count > 1 }
        families = Set(Dictionary(all.map { ($0.last!, 1) }, uniquingKeysWith: +).filter { $1 > 1 && isFamily($0) }.keys)
        let word = Letters.words(title(c)), u = all.map { families.contains($0.last!) ? Array($0.dropLast()) : $0 }, long = u.filter { $0.count > 2 }
        if reader.spaced == .lineage { return true }
        if word.contains(where: { ["الثنائي", "ثنائي", "الثلاثي", "ثلاثي", "الرباعي", "رباعي", "الخماسي", "خماسي", "السداسي", "سداسي"].contains($0) }) { return !all.isEmpty }
        // the fathers of one line begin another line, or brothers share them
        let starts = Set(u.filter { $0.count > 1 }.map { $0[0] + "|" + $0[1] }), tails = Dictionary(long.map { ($0[1] + "|" + $0[2], 1) }, uniquingKeysWith: +)
        let good = long.filter { x in let t = x[1] + "|" + x[2]; return starts.contains(t) && (Letters.hasArabic(x[0]) || x.allSatisfy(reader.known)) || tails[t]! > 1 && Letters.hasArabic(x[0]) }
        return !long.isEmpty && good.count * 2 >= long.count
    }
    /// «عبدالله الرويضان» in the first row and only «عبدالله» wherever he is a father: the family is no part of the name.
    private mutating func cutFamilies() {
        guard !lineages, let c = roles.firstIndex(of: .name) else { return }
        var used = Set<String>()
        for r in rows { for i in r.cells.indices where i < roles.count && (i == c || roles[i] == .father || roles[i].isGrandfather) { let t = reader.tokenizer.tokens(r.cells[i]), k = t.lastIndex { $0.isWord && Words.sonJoin.contains($0.key) } ?? (i == c ? nil : -1); if let k { var n = t[(k + 1)...].filter(\.isWord).map(\.text); if k >= 0, n.count > 1, isFamily(Letters.key(n.last!)) { n.removeLast() }; used.insert(Letters.key(n.joined(separator: " "))) } } }
        for k in rows.indices where rows[k].cells.indices.contains(c) {
            let s = Letters.clean(Letters.plain(rows[k].cells[c])), w = s.split(separator: " ")
            guard w.count > 1, let last = w.last, isFamily(Letters.key(String(last))) else { continue }
            let rest = w.dropLast().joined(separator: " "), whole = Letters.key(s), short = Letters.key(rest)
            if !used.contains(whole), used.contains(short) || reader.tokenizer.tokens(rest).contains(where: { $0.isWord && Words.sonJoin.contains($0.key) }) { rows[k].cells[c] = rest }
        }
    }
    /// The same cell with «بن» between the names and without the family that the whole column carries.
    private func written(_ s0: String) -> String {
        guard let u = units(s0), u.count > 1 else { return s0 }
        let s = Letters.clean(Letters.plain(s0)), join = Letters.hasArabic(s0) ? "بن " : "bin "
        var o = "", from = s.startIndex
        for (i, n) in u.enumerated() {
            guard let r = s.range(of: n, range: from..<s.endIndex) else { return s0 }
            let k = Letters.key(n), last = i == u.count - 1
            o += s[from..<r.lowerBound]
            if i == 0 || last && !families.contains(k) && (isFamily(k) || k.hasPrefix("ابو") || k.hasPrefix("ام ")) { o += n } else if !last || !families.contains(k) { o += join + n }
            from = r.upperBound
        }
        return o + s[from...]
    }

    // MARK: layouts
    /// One column of names is read like a text, with all it may contain.
    private mutating func byLine() {
        let c = roles.firstIndex(of: .name)!
        var text: [String] = [], number: [Int] = []
        for r in rows where r.cells.indices.contains(c) {
            // more names than a text line may have without a sign: only the answer tells
            if !lineages, let u = units(r.cells[c]), u.count > 4, u.filter({ isKnown(Letters.key($0)) }).count * 5 >= u.count * 4, reader.spaced == .ask { reader.line = r.line; reader.unread(u, nil); continue }
            text.append(lineages ? written(r.cells[c]) : reader.spaced == .siblings ? units(r.cells[c]).map { $0.count > 4 ? $0.joined(separator: "، ") : r.cells[c] } ?? r.cells[c] : r.cells[c]); number.append(r.line)
        }
        var o = TextReader.read(text.joined(separator: "\n"), family: reader.family, spaced: reader.spaced)
        func at(_ l: Int) -> Int { l > 0 && l <= number.count ? number[l - 1] : l }
        for i in o.entries.indices { o.entries[i].line = at(o.entries[i].line) }
        for i in o.unread.indices { o.unread[i].line = at(o.unread[i].line) }
        o.spacedLines = o.spacedLines.map(at); o.skipped = o.skipped.map { SkippedLine(line: at($0.line), text: $0.text, reason: $0.reason) }
        open += reader.append(o)
    }
    /// 1.2.3 or 1-2-3 → [1, 2, 3]
    private static func place(_ s: String) -> [Int]? {
        let p = Letters.plain(s).split(omittingEmptySubsequences: false) { ".-/_".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces) }
        let n = (p.last == "" ? p.dropLast() : p[...]).map { $0.utf8.count <= 9 ? Int($0) : nil }; return n.isEmpty || n.contains(where: { $0 == nil }) ? nil : n.map { $0! }
    }
    /// Numbers that show the place in the tree: nearly every 1.2.3 has its 1.2.
    private func showsPlaces(_ i: Int) -> Bool {
        let p = rows.compactMap { $0.cells.indices.contains(i) ? TableReader.place($0.cells[i]) : nil }, have = Set(p), deep = p.filter { $0.count > 1 }
        return !deep.isEmpty && deep.filter { have.contains(Array($0.dropLast())) }.count * 5 >= deep.count * 4
    }
    private mutating func byNumber() {
        let places = !roles.contains(.fatherID)
        func code(_ s: String) -> String { places ? TableReader.place(s)?.map(String.init).joined(separator: ".") ?? "" : Letters.plain(s).trimmingCharacters(in: .whitespaces).lowercased() }
        var at: [String: [Int]] = [:], link: [(entry: Int, father: String, name: String)] = [], before: [String: Int] = [:]
        for r in rows {
            reader.line = r.line
            let c = cell(r.cells, .name), names = several(c) ?? person(lineages ? written(c) : c, fatherKey: "").map { [$0] } ?? []
            if names.isEmpty { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            var id = code(cell(r.cells, .id)), up = code(cell(r.cells, .fatherID))
            if places, let p = TableReader.place(id) {
                up = p.dropLast().map(String.init).joined(separator: ".")
                // Excel turns 1.10 into 1.1: after 1.9 it is the tenth
                if at[id] != nil, let b = before[up], b + 1 == p.last! * 10 { id = up + ".\(b + 1)" }
                before[up] = TableReader.place(id)!.last!
            }
            for var m in names {
                if names.count == 1 { complete(&m, r.cells) }; m.up = []
                let e = reader.store(m, father: nil, reference: false)
                if !id.isEmpty { at[id, default: []].append(e) }
                link.append((e, up, cell(r.cells, .father)))
            }
        }
        var absent: [(entry: Int, number: String)] = []
        for (e, f, name) in link {
            reader.line = reader.reading.entries[e].line
            var p = (at[f] ?? []).filter { $0 != e }
            // the same number twice: a father's name beside it can tell, and a line that was copied whole is one man
            if p.count > 1, TableReader.isNothing(name) == false, let q = father(name) { let fit = p.filter { Letters.key(reader.reading.entries[$0].name) == q.key }; if !fit.isEmpty { p = fit } }
            if p.count > 1, Set(p.map { i in Letters.key(reader.reading.entries[i].name) + "|" + (link.first { $0.entry == i }?.father ?? "") }).count == 1 { p = [p[0]] }
            if let q = p.only { reader.reading.entries[e].father = q }
            else if p.count > 1 {
                let n = p.map { reader.reading.entries[$0].name }, two = n.count == 2
                open.append(.init(children: [e], fathers: p, reason: Text3(ar: "الرقم \(f) مكتوب \(two ? "لاثنين" : "لأكثر من شخص"): \(Grammar.list(n, .ar)). \(two ? "أيهما" : "أيهم") أبوه؟", tr: "\(f) numarası \(two ? "iki" : "birden çok") kişiye yazılmış: \(Grammar.list(n, .tr)). Babası hangisi?", en: "Number \(f) is written for \(two ? "two" : "several") people: \(Grammar.list(n, .en)). Which one is the father?")))
            } else if !TableReader.isNothing(name), let q = father(name) { reader.reading.entries[e].father = reader.father(q) }
            else if let n = TableReader.place(f), n != [0], at[f] == nil { absent.append((e, f)) }
        }
        // a number was written, but nobody carries it. The oldest one of all may have such a number, too
        if reader.reading.entries.filter({ $0.father == nil && !$0.isReference }).count > 1 { for x in absent {
            open.append(.init(children: [x.entry], fathers: [], reason: Text3(ar: "الرقم \(x.number) غير موجود في الجدول. من أبوه؟", tr: "Tabloda \(x.number) numaralı kimse yok. Babası kim?", en: "Nobody in the table has the number \(x.number). Who is the father?"), open: true))
        } }
    }
    /// «حمد، زيد» in a cell for one name: brothers. Nil: the cell names one person.
    private func several(_ s: String) -> [Mention]? {
        guard reader.tokenizer.tokens(s).contains(where: { t in if case .comma = t.kind { return true }; return t.isWord && (Words.conj.contains(t.key) || t.key.first == "و") }) else { return nil }
        let m = reader.mentions(s); return m.count > 1 && m.allSatisfy { isKnown($0.key) } ? m : nil
    }

    /// «الجيل | الاسم»: 1, 2, 3, 3, 2 … Everybody stands below the last man one step above him. If all of one generation come before the next one, the numbers do not tell whose sons they are.
    private var level = 0, counted = false
    private func step(_ r: Table.Row) -> Int? { r.cells.indices.contains(level) ? TableReader.generation(Letters.words(r.cells[level])) : nil }
    private func countsSteps(_ l: Int) -> Bool { var t = self; t.level = l; let n = rows.map(t.step); return !n.contains(nil) && zip(n, n.dropFirst()).allSatisfy { $1! <= $0! + 1 } && Set(n).count > 1 }
    private mutating func byStep() {
        let n = rows.map { step($0)! }, down = zip(n, n.dropFirst()).contains(where: >); var men: [Int: [Int]] = [:]
        for (r, s) in zip(rows, n) {
            reader.line = r.line; let c = cell(r.cells, .name)
            guard var m = person(c, fatherKey: "") else { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            complete(&m, r.cells); let up = men[s - 1] ?? [], f = down ? up.suffix(1) : up[...]
            let e = m.up.isEmpty ? reader.store(m, father: f.count == 1 ? f.first : nil, reference: false) : reader.add(m, below: nil)
            if m.up.isEmpty, f.count > 1 { open.append(.init(children: [e], fathers: Array(f))) }; men[s, default: []].append(e)
        }
    }
    /// One line per person, with his father and grandfather or with his whole lineage.
    private mutating func byPerson() {
        let hasFather = roles.contains(.father), young = roles.indices.filter { roles[$0].age == 1 }.sorted { !roles[$0].isDaughter && roles[$1].isDaughter }
        // children who have a line of their own are not added a second time
        var listed = Set<String>()
        if !young.isEmpty { for r in rows { let f = cell(r.cells, .father); if !TableReader.isNothing(f), let p = father(f), let m = reader.mentions(cell(r.cells, .name)).first { listed.insert(p.key + "|" + m.key) } } }
        // «سالم | حمد وزيد وسعد»: the order of the brothers, whichever row each of them has himself
        var order: [String: Int] = [:], twice = Set<String>()
        for r in rows {
            reader.line = r.line
            let fatherCell = cell(r.cells, .father), father = TableReader.isNothing(fatherCell) ? nil : father(fatherCell)
            let nameCell = cell(r.cells, .name), before = reader.reading.unread.count
            var names = (several(nameCell) ?? []).map { var m = $0; m.mother = m.mother ?? mother(r.cells); return m }
            if names.isEmpty {
                let whole = lineages || father.map { f in units(nameCell).map { $0.count > 2 && Letters.key($0[1]) == f.key } ?? false } ?? false
                guard var m = person(whole ? written(nameCell) : nameCell, fatherKey: father?.key ?? (hasFather && !fatherCell.isEmpty ? "" : nil)) else { if reader.reading.unread.count == before { reader.skip(r.cells.joined(separator: " "), .noName) }; continue }
                complete(&m, r.cells); complete(&m, r.cells, of: roles.firstIndex(of: .name)); names = [m]
            }
            for var m in names {
                if var f = father {
                    var up = f.up; f.up = []
                    if up.isEmpty { for n in 2...30 { let g = cell(r.cells, .grandfather(n)); guard !TableReader.isNothing(g), let p = self.father(g) else { break }; up.append(p); up += p.up; if !p.up.isEmpty { break } } }
                    if up.isEmpty, m.up.first?.key == f.key { up = Array(m.up.dropFirst()) }
                    m.up = [f] + up; links.append((m.key, f.key, up.first?.key))
                }
                let e = reader.add(m, below: nil); if counted { reader.reading.steps[e] = step(r) }; if let f = reader.reading.entries[e].father, var x = father { complete(&x, r.cells, of: roles.firstIndex(of: .father)); reader.merge(x, into: f) }
                guard names.count == 1 else { continue }
                var me = m; me.up = []
                for i in young where has(r.cells, i) { for var k in kids(r.cells[i], below: me, plural: true) {
                    if order.updateValue(order.count, forKey: m.key + "|" + k.key) != nil { twice.insert(m.key) }
                    if listed.contains(m.key + "|" + k.key) { continue }
                    k.up = [Mention(name: m.name)] + m.up; if roles[i].isDaughter { k.sex = .female }; reader.add(k, below: nil)
                } }
            }
        }
        for x in reader.reading.entries where !x.isReference { if let f = x.father, case let k = Letters.key(reader.reading.entries[f].name), !twice.contains(k), let n = order[k + "|" + Letters.key(x.name)] { reader.reading.rank[x.id] = n } }
    }

    /// Every line names a father (and perhaps his father) with one or more of his children. `carry`: a father is written once, his children stand on the lines below him, too.
    private mutating func byFamily(carry: Bool) {
        let end = levels.count - 1; var last: [Mention] = [], alone: [(line: Int, person: Mention)] = []
        for r in rows {
            reader.line = r.line
            func columns(_ k: Int) -> [Int] { levels[k].filter { has(r.cells, $0) }.sorted { !roles[$0].isDaughter && roles[$1].isDaughter } }
            guard let k = levels.indices.last(where: { !columns($0).isEmpty }) else { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            var up: [Mention] = [], doubt: [Mention] = []
            for j in (0..<k).reversed() {
                guard let c = columns(j).first else { break }
                if j == k - 1, let m = several(r.cells[c]) { doubt = m; continue }
                guard let p = father(r.cells[c]) else { break }; up.append(p); if !p.up.isEmpty { up[up.count - 1].up = []; up += p.up; break }
            }
            if carry, k == end, columns(0).isEmpty { up = last }
            if !owner.isEmpty, doubt.isEmpty { for (n, j) in (0..<k).reversed().enumerated() where n < up.count { if let c = columns(j).first { var f = up[n]; f.up = []; complete(&f, r.cells, of: c); up[n].dead = f.dead; var x = up[n]; x.up = Array(up.dropFirst(n + 1)); let e = reader.father(x); reader.merge(f, into: e) } } }
            if fathersInfo, !up.isEmpty, k == end, !columns(end - 1).isEmpty { var f = up[0]; complete(&f, r.cells); let line = f; up[0].dead = f.dead; let e = reader.father({ var x = up[0]; x.up = Array(up.dropFirst()); return x }()); reader.merge(line, into: e) }
            last = up
            guard k == end else {
                // a man without children: perhaps he stands among the children of another line
                for c in columns(k) { for var m in several(r.cells[c]) ?? father(r.cells[c]).map({ [$0] }) ?? [] { if !up.isEmpty { m.up = up }; if fathersInfo { complete(&m, r.cells) }; complete(&m, r.cells, of: c); alone.append((r.line, m)); var me = m; me.up = []; last = [me] + m.up } }
                continue
            }
            let above = doubt.map { d in var x = d; x.up = up; return reader.father(x) }, before = reader.reading.unread.count
            var all: [Mention] = []
            for c in columns(k) {
                var own = kids(r.cells[c], below: up.first.map { var x = $0; x.up = Array(up.dropFirst()); return x }, plural: true)
                for i in own.indices { if roles[c].isDaughter { own[i].sex = .female }; if !fathersInfo { own[i].mother = own[i].mother ?? mother(r.cells) } }
                if own.count == 1 { complete(&own[0], r.cells, of: c) }; all += own
            }
            if all.isEmpty, reader.reading.unread.count == before { reader.skip(r.cells.joined(separator: " "), .noName); if let f = up.first { var x = f; x.up = Array(up.dropFirst()); alone.append((r.line, x)) } }
            var made: [Int] = []
            for var m in all { if !up.isEmpty || !doubt.isEmpty { m.up = doubt.isEmpty ? up : [] }; if let f = m.up.first { links.append((m.key, f.key, m.up.dropFirst().first?.key)) }; if all.count == 1, !fathersInfo { complete(&m, r.cells) }; made.append(reader.add(m, below: nil)) }
            if !above.isEmpty, !made.isEmpty { open.append(.init(children: made, fathers: above, reason: TableReader.which(doubt.map(\.name), made.count))) }
        }
        guard !alone.isEmpty else { return }
        let e = reader.reading.entries; var there = Set<String>()
        for x in e where !x.isReference { let k = Letters.key(x.name); there.insert(k); if let f = x.father { there.insert(Letters.key(e[f].name) + "|" + k) } }
        for (l, m) in alone {
            reader.line = l
            if there.contains((m.up.first.map { $0.key + "|" } ?? "") + m.key) { let f = reader.father(m); reader.merge(m, into: f) } else { reader.add(m, below: nil); there.insert(m.key) }
        }
    }
    /// The question about children who stand beside several men.
    private static func which(_ n: [String], _ children: Int) -> Text3 {
        let two = n.count == 2, many = children > 1
        return Text3(ar: "بجانبه\(many ? "م" : "") في السطر \(two ? "اسمان" : "عدة أسماء"): \(Grammar.list(n, .ar)). \(two ? "أيهما" : "أيهم") \(many ? "أبوهم" : "أبوه")؟", tr: "Satırda yan\(many ? "ların" : "ın")da \(two ? "iki" : "birkaç") isim var: \(Grammar.list(n, .tr)). \(many ? "Babaları" : "Babası") hangisi?", en: "The row has \(two ? "two" : "several") names beside \(many ? "them" : "this one"): \(Grammar.list(n, .en)). Which one is the father?")
    }

    private mutating func byGeneration() {
        /// The men of each generation the younger ones hang on; more than one if a cell named several.
        var path = [[Int]](repeating: [], count: levels.count), made: [String: (entry: Int, ends: Bool)] = [:], level: [[Int]] = Array(repeating: [], count: levels.count)
        var missing: [(child: Int, level: Int, grandfather: Int?)] = []
        for r in rows {
            reader.line = r.line
            let filled = levels.indices.filter { levels[$0].contains { has(r.cells, $0) } }
            guard let last = filled.last else { reader.skip(r.cells.joined(separator: " "), .noName); continue }
            for k in filled {
                // «سالم | | ماجد»: the row names his grandfather and leaves the father open. A row that begins with him goes on below the last one.
                let gap = k > 0 && !filled.contains(k - 1) && filled[0] < k, up = k > 0 && !gap ? path[k - 1] : []; var men: [Int] = [], women: [Int] = [], doubt: [Int] = []
                for i in levels[k] where has(r.cells, i) {
                    let before = reader.reading.unread.count, names = kids(r.cells[i], below: up.only.map { Mention(name: reader.reading.entries[$0].name) }, plural: roles[i].age ?? 0 > 0, father: up.only)
                    if names.isEmpty { if k == last, reader.reading.unread.count == before { reader.skip(r.cells[i], .noName) }; continue }
                    for m0 in names {
                        var m = m0; m.up = []; if roles[i].isDaughter { m.sex = .female }; if names.count == 1 { complete(&m, r.cells, of: i) }
                        // nobody is hung on a grandfather because the cell of the father is empty
                        let id = "\(k)\(up)|\(m.key)", old = made[id].flatMap { up.isEmpty && k > 0 && !path[k].contains($0.entry) ? nil : $0 }
                        let e: Int
                        if let old, k != last || !old.ends { e = old.entry; if k == last { made[id]!.ends = true; complete(&m, r.cells) }; if k == last || !owner.isEmpty { reader.merge(m, into: e) } }
                        else {
                            if k == last { complete(&m, r.cells) }
                            e = reader.store(m, father: up.only, reference: false); made[id] = (e, k == last); if up.count > 1 { doubt.append(e) } else if gap { missing.append((e, k - 1, k > 1 && filled.contains(k - 2) ? path[k - 2].only : nil)) }
                        }
                        if roles[i].isDaughter { women.append(e) } else { men.append(e) }
                    }
                }
                level[k] += men.filter { !level[k].contains($0) }
                if !doubt.isEmpty { open.append(.init(children: doubt, fathers: up, reason: TableReader.which(up.map { reader.reading.entries[$0].name }, doubt.count))) }
                let now = men.isEmpty ? women : men; if now.isEmpty { continue }
                if path[k] != now { for j in k..<path.count { path[j] = [] }; path[k] = now }
            }
        }
        for m in missing { let f = level[m.level].filter { m.grandfather == nil || reader.reading.entries[$0].father == m.grandfather }; if f.count < 20 { open.append(.init(children: [m.child], fathers: f)) } }
    }

    // MARK: the whole workbook
    /// Every row knows its grandfather, only the sons of one man do not: he is the oldest, and not a grandson of the same name.
    /// - Returns: his mentions and the entry that stands for him.
    private static func founder(_ links: [Link], _ e: [ImportEntry]) -> [Int: Int] {
        let bare = links.filter { $0.grandfather == nil }, sons = Set(bare.map(\.child))
        guard let f = Array(Set(bare.map(\.father))).only, links.contains(where: { $0.grandfather == f && sons.contains($0.father) }) else { return [:] }
        let same = e.filter { Letters.key($0.name) == f }, own = same.filter { !$0.isReference && $0.father == nil }, named = same.filter { $0.isReference && $0.father == nil }
        guard own.count < 2, own.count == 1 || same.contains(where: { !$0.isReference }), let t = own.first ?? named.first else { return [:] }
        return Dictionary(uniqueKeysWithValues: named.map { ($0.id, t.id) })
    }
    /// Somebody who stands on two sheets (the grandfather at the top of each, a branch once more on a sheet of its own) is one person.
    private static func join(_ r: inout ImportReading, _ first: [Int], _ top: [Int: Int]) {
        for (a, b) in top where a == b { r.entries[a].isReference = false }
        let e = r.entries, key = e.map { Letters.key($0.name) }
        func sheet(_ i: Int) -> Int { first.lastIndex { $0 <= i } ?? 0 }
        // one oldest man on every sheet, always of the same name: he is the oldest of all
        var settled = Set(top.values), oldest: [Int: Int] = [:]
        let begins = Dictionary(grouping: e.indices.filter { e[$0].father == nil && !e[$0].isReference && top[$0] == nil }, by: sheet)
        if first.count > 1, begins.count == first.count, begins.values.allSatisfy({ $0.count == 1 }), Set(begins.values.map { key[$0[0]] }).count == 1 { let t = begins[0]![0]; for i in begins.values { settled.insert(i[0]); if i[0] != t { oldest[i[0]] = t } } }
        /// Names that agree from here upwards, 0 if they contradict; `whole`: both lines lead to the same listed forefather.
        func common(_ a: Int, _ b: Int) -> (n: Int, whole: Bool) {
            var x: Int? = a, y: Int? = b, n = 0, p = a, q = b
            while let i = x, let j = y, n < 40 { if key[i] != key[j] { return (0, false) }; n += 1; p = i; q = j; x = e[i].father; y = e[j].father }
            if x != nil && settled.contains(q) || y != nil && settled.contains(p) { return (0, false) }          // above the oldest there is nobody
            return (n, x == nil && y == nil && !e[p].isReference && !e[q].isReference)
        }
        func above(_ a: Int, _ b: Int) -> Bool { var x = e[b].father, n = 0; while let i = x, n < 60 { if i == a || pair[i] == a { return true }; x = e[i].father; n += 1 }; return false }
        var byName: [String: [Int]] = [:], pair = top.filter { $0.key != $0.value }.merging(oldest) { a, _ in a }, weak: [Int: Int] = [:]
        for i in e.indices where !e[i].isReference && !settled.contains(i) { byName[key[i], default: []].append(i) }
        // the oldest of each sheet first, then everybody below them
        for (b, s) in e.indices.filter({ !e[$0].isReference && !settled.contains($0) }).sorted(by: { (e[$0].father == nil ? 0 : 1, $0) < (e[$1].father == nil ? 0 : 1, $1) }).map({ ($0, sheet($0)) }) where s > 0 {
            var fit = byName[key[b]]!.filter { sheet($0) < s && common($0, b).n > 0 && !above($0, b) && !above(b, $0) }; if fit.isEmpty { continue }
            if e[b].father == nil, fit.count > 1 { let tops = fit.filter { e[$0].father == nil }; if tops.count == 1 { fit = tops } }
            let mine = byName[key[b]]!.filter { sheet($0) == s && common($0, b).n > 0 }.count
            guard let a = fit.only, mine == 1 || e[b].father == nil && e[a].father == nil else { if e[b].father == nil { r.entries[b].isReference = true }; continue }          // which of them? a question
            let c = common(a, b)
            // «خالد | علي | خالد» on both, but there are two علي بن خالد
            func isOpen(_ f: Int) -> Bool { e[f].isReference && Set((byName[key[f]] ?? []).filter { common($0, f).n > 1 }.map { pair[$0] ?? $0 }).count > 1 }
            if c.whole || c.n > 2 && !isOpen(e[b].father!) && !isOpen(e[a].father!) || e[a].father == nil || e[b].father == nil { pair[b] = a } else { weak[b] = a }
        }
        // «محمد بن عبدالله» on two sheets may be two cousins, unless the whole sheet is a copy
        for s in first.indices { let w = weak.filter { sheet($0.key) == s }, n = e.indices.filter { !e[$0].isReference && sheet($0) == s }.count; if (w.count + pair.keys.filter { sheet($0) == s }.count) * 5 >= n * 3 { pair.merge(w) { a, _ in a } } }
        if pair.isEmpty { return }
        func to(_ i: Int) -> Int { var x = i; while let y = pair[x] { x = y }; return x }
        for (b, a0) in pair.sorted(by: { $0.key < $1.key }) {
            let a = to(a0), x = r.entries[b]
            r.entries[a].passedAway = r.entries[a].passedAway || x.passedAway; r.entries[a].birth = r.entries[a].birth ?? x.birth; r.entries[a].death = r.entries[a].death ?? x.death; r.entries[a].mother = r.entries[a].mother ?? x.mother; r.entries[a].sex = r.entries[a].sex ?? x.sex
            if !x.note.isEmpty, x.note != r.entries[a].note { r.entries[a].note = Letters.noted(r.entries[a].note, x.note) }
            // «زيد» at the top of his sheet, and among the sons of سالم on another one
            if r.entries[a].father == nil, let f = x.father { var y: Int? = to(f), ring = false; while let i = y { if i == a { ring = true; break }; y = r.entries[i].father.map(to) }; if !ring { r.entries[a].father = f } }
        }
        r.entries = r.entries.filter { pair[$0.id] == nil }.map { var x = $0; x.father = x.father.map(to); return x }
        r.assumedDaughters = Set(r.assumedDaughters.map(to)); r.unclearSex = Set(r.unclearSex.map(to))
        for i in r.unread.indices { r.unread[i].father = r.unread[i].father.map(to) }
        for i in r.either.indices { r.either[i].children = r.either[i].children.map(to); r.either[i].fathers = r.either[i].fathers.map(to) }
    }
}

extension TextReader {
    /// All people a cell names.
    func mentions(_ s: String) -> [Mention] {
        chunks(tokenizer.tokens(Mark(Letters.plain(s)).rest)).flatMap { c -> [Mention] in switch c { case .person(let p), .sibling(let p): return [p]; case .spaced(let u): return [Mention(name: u.joined(separator: " "))]; default: return [] } }
    }
    mutating func father(_ p: Mention) -> Int { reference(p, p.up[...]) }
    mutating func merge(_ m: Mention, into e: Int) {
        if m.dead { reading.entries[e].passedAway = true }
        reading.entries[e].birth = reading.entries[e].birth ?? m.birth; reading.entries[e].death = reading.entries[e].death ?? m.death; reading.entries[e].mother = reading.entries[e].mother ?? m.mother
        if reading.entries[e].sex == nil { reading.entries[e].sex = m.sex }; if reading.entries[e].note.isEmpty { reading.entries[e].note = m.note }
    }
    /// Takes over what was read as a text of its own. Gives back its open choices of a father, which are already sorted out.
    mutating func append(_ o: ImportReading) -> [ImportReading.Either] {
        let n = reading.entries.count, u = reading.unread.count, l = (reading.peers.values.max() ?? 0) + 1
        reading.entries += o.entries.map { var x = $0; x.id += n; x.father = x.father.map { $0 + n }; return x }
        reading.unread += o.unread.enumerated().map { var x = $1; x.id = 1_000_000 + u + $0; x.father = x.father.map { $0 + n }; return x }
        reading.skipped += o.skipped; reading.spacedLines += o.spacedLines; if reading.spacedExample.isEmpty { reading.spacedExample = o.spacedExample }
        reading.assumedDaughters.formUnion(o.assumedDaughters.map { $0 + n }); reading.unclearSex.formUnion(o.unclearSex.map { $0 + n })
        reading.headings.formUnion(o.headings.map { $0 + n }); reading.restated.formUnion(o.restated.map { $0 + n }); reading.others.formUnion(o.others.map { $0 + n })
        for (i, x) in o.numbers { reading.numbers[i + n] = x }; for (i, x) in o.peers { reading.peers[i + n] = x + l }; for (i, x) in o.rank { reading.rank[i + n] = x }
        return o.either.map { .init(children: $0.children.map { $0 + n }, fathers: $0.fathers.map { $0 + n }, reason: $0.reason) }
    }
}
