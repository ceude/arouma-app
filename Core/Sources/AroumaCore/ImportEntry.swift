import Foundation

/// One name as it was read from a text or a table, before it has its place in the tree.
public struct ImportEntry: Codable, Hashable, Sendable, Identifiable {
    public var id: Int
    public var name: String
    /// Only mentioned as somebody's father (heading, lineage), not listed itself.
    public var isReference: Bool
    public var sex: Sex?
    public var passedAway: Bool
    public var birth: LifeDate?
    public var death: LifeDate?
    public var note: String
    public var mother: String?
    /// Id of the father's entry.
    public var father: Int?
    /// «أحفاد خالد: فهد»: id of the entry خالد as long as nobody has said whose son فهد is. -1: whoever the list is about.
    public var grandfather: Int?
    /// Id of the father whose children were listed just before a name without a father: the first guess.
    public var near: Int?
    /// Line of the text or row of the table, 1 = first. 0: unknown.
    public var line: Int
    /// The person of the tree this entry certainly means.
    public var person: Person.ID?

    public init(id: Int, name: String, isReference: Bool = false, sex: Sex? = nil, passedAway: Bool = false, birth: LifeDate? = nil, death: LifeDate? = nil, note: String = "", mother: String? = nil, father: Int? = nil, line: Int, person: Person.ID? = nil) {
        self.id = id; self.name = name; self.isReference = isReference; self.sex = sex; self.passedAway = passedAway; self.birth = birth; self.death = death
        self.note = note; self.mother = mother; self.father = father; self.line = line; self.person = person
    }
    enum CodingKeys: String, CodingKey { case id, name, isReference = "ref", sex, passedAway = "late", birth, death, note, mother, father, line, person, grandfather, near }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(Int.self, forKey: .id), name: try c.decode(String.self, forKey: .name), isReference: try c.decodeIfPresent(Bool.self, forKey: .isReference) ?? false, sex: try? c.decodeIfPresent(Sex.self, forKey: .sex),
                  passedAway: try c.decodeIfPresent(Bool.self, forKey: .passedAway) ?? false, birth: try? c.decodeIfPresent(LifeDate.self, forKey: .birth), death: try? c.decodeIfPresent(LifeDate.self, forKey: .death), note: try c.decodeIfPresent(String.self, forKey: .note) ?? "",
                  mother: try c.decodeIfPresent(String.self, forKey: .mother), father: try c.decodeIfPresent(Int.self, forKey: .father), line: try c.decodeIfPresent(Int.self, forKey: .line) ?? 0, person: try c.decodeIfPresent(Int.self, forKey: .person))
        grandfather = try c.decodeIfPresent(Int.self, forKey: .grandfather); near = try c.decodeIfPresent(Int.self, forKey: .near)
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); if isReference { try c.encode(true, forKey: .isReference) }; try c.encodeIfPresent(sex, forKey: .sex); if passedAway { try c.encode(true, forKey: .passedAway) }
        try c.encodeIfPresent(birth, forKey: .birth); try c.encodeIfPresent(death, forKey: .death); if !note.isEmpty { try c.encode(note, forKey: .note) }; try c.encodeIfPresent(mother, forKey: .mother); try c.encodeIfPresent(father, forKey: .father)
        try c.encode(line, forKey: .line); try c.encodeIfPresent(person, forKey: .person); try c.encodeIfPresent(grandfather, forKey: .grandfather); try c.encodeIfPresent(near, forKey: .near)
    }
}

/// A line that could not be used, with the reason. Shown to the user, never dropped in silence.
public struct SkippedLine: Hashable, Sendable, Identifiable {
    public enum Reason: Sendable { case notNames, wife, empty, noName, tooMuch, column, hidden
        /// There are names, but not who is whose child; somebody of the mother's side; somebody whose place the text does not say.
        case unclear, mothersSide, noPlace
        public var text: Text3 {
            switch self {
            case .notNames, .empty, .noName: return Text3(ar: "لم نجد فيه اسمًا", tr: "İsim bulunamadı", en: "No name found")
            case .wife: return Text3(ar: "زوج أو زوجة، لا يُكتب في الشجرة", tr: "Eş, ağaca yazılmaz", en: "A spouse, not written in the tree")
            case .tooMuch: return Text3(ar: "أطول مما نستطيع قراءته مرة واحدة", tr: "Bir seferde okunamayacak kadar uzun", en: "Too long to read at once")
            case .column: return Text3(ar: "لم نعرف صلة هذه الأسماء بالباقين. اكتب فوق العمود: الاسم أو الأب أو الأبناء", tr: "Bu isimlerin diğerleriyle bağı anlaşılamadı. Sütunun üstüne İsim, Baba ya da Çocuklar yazın", en: "We could not tell how these names belong to the others. Write Name, Father or Children above the column")
            case .hidden: return Text3(ar: "ورقة مخفية لم نقرأها", tr: "Gizli sayfa, okunmadı", en: "A hidden sheet, not read")
            case .unclear: return Text3(ar: "لم نفهم هذا السطر", tr: "Bu satırı anlayamadık", en: "We could not make sense of this line")
            case .mothersSide: return Text3(ar: "من جهة الأم أو من عائلة أخرى، والشجرة لذرية الأب", tr: "Anne tarafı ya da başka bir aile; ağaç baba soyunu gösterir", en: "Mother’s side or another family; the tree follows the father’s line")
            case .noPlace: return Text3(ar: "لا يتبيّن من أبوه", tr: "Kimin çocuğu olduğu anlaşılmıyor", en: "Not clear whose child this is")
            }
        }
    }
    public let line: Int
    public let text: String
    public let reason: Reason
    /// Two columns can be left out in one line.
    public var id: String { "\(line) \(text)" }
}

/// Everything a reader found.
public struct ImportReading: Sendable {
    public var entries: [ImportEntry] = []
    public var skipped: [SkippedLine] = []
    /// Ids of people who were taken for daughters because of their name only.
    public var assumedDaughters: Set<Int> = []
    /// Ids whose name is used for sons and daughters alike; they were taken as sons.
    public var unclearSex: Set<Int> = []
    /// Lines like «سعد راشد ناصر», which can be a lineage, several brothers or one name.
    public var spacedLines: [Int] = []
    public var spacedExample: String = ""
    /// Those lines as single entries, until the question is answered.
    var unread: [ImportEntry] = []
    /// Numbers such as 1.2.3 that stood before the names (entry id: number).
    var numbers: [Int: String] = [:]
    /// Which columns of a table were understood, e.g. «الاسم، الأب، الوفاة».
    public var columns: [Text3] = []
    public var isTable = false
    /// The fathers stand in front of their sons: such a table is read from the top down, unless that is impossible.
    var fathersFirst = false
    /// The generation written beside a name (entry id: number).
    var steps: [Int: Int] = [:]
    /// Headings of the columns that hold names and were not used. Each of them is in `skipped`, too.
    public var unusedColumns: [String] = []
    /// Names that stand side by side in a numbered or marked list without a father: entry id → number of the list.
    var peers: [Int: Int] = [:]
    /// Men whose children were announced («أبناء ناصر: …»), unlike forefathers who are only named inside a lineage.
    var headings: Set<Int> = []
    /// People listed with their own lineage («حميد بن خلفان»): perhaps a second mention of somebody listed before.
    var restated: Set<Int> = []
    /// «ابوي سعود» after «عمي خالد عياله سعود»: somebody else with the same name, no second mention.
    var others: Set<Int> = []
    /// Headings about somebody who stands in the list just above: the father of the heading → his entry in the list.
    var meant: [Int: Int] = [:]
    /// Tables: the place among the brothers as it is written in the father's row.
    var rank: [Int: Int] = [:]
    /// «آل خليفه» behind the lineages, or «شجرة عائلة الفارس» above them.
    public internal(set) var familyName: String?
    /// Children of one of two people: «وعنده بنتان» below a list of brothers may mean the last of them or their father.
    var either: [Either] = []
    struct Either: Sendable { var children: [Int], fathers: [Int]
        /// Why it is open, as a question: «الرقم 3 مكتوب لاثنين: زيد وسعد. أيهما أبوه؟»
        var reason: Text3?
        /// Nothing else in the list can tell, so it is always asked.
        var open = false
        /// «البنات: …» below a list of sons: the father's, if no more sons follow.
        var girls = false
        /// «الأولاد: …» below a list with marks: the last one's, if the list goes on after it.
        var marked = false, goesOn = false
        /// "Ali - Zehra" on one line of the list: his sister or his wife.
        var spouse = false
    }
}
