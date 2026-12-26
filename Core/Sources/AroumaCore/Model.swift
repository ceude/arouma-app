import Foundation

public enum Sex: String, Codable, Sendable { case male = "m", female = "f" }

/// One person of the family. The place in the tree is `father` + `order`; both are changed only through `FamilyEditor`.
public struct Person: Identifiable, Hashable, Sendable {
    public typealias ID = Int
    public let id: ID
    public var name: String
    /// The name in Arabic letters, confirmed by the user (only needed when `name` is written in Latin letters).
    public var spelling: String?
    public var sex: Sex
    public internal(set) var father: ID?
    /// Place among the brothers and sisters, eldest first.
    public internal(set) var order: Int
    public var passedAway: Bool
    public var birth: LifeDate?
    public var death: LifeDate?
    public var mother: String?
    /// Private note, never printed.
    public var note: String
    /// «ليس له أبناء» was said: nobody asks for his children again. Files of older versions do not have it.
    public var childless = false

    public init(id: ID, name: String, spelling: String? = nil, sex: Sex = .male, father: ID? = nil, order: Int = 0, passedAway: Bool = false, birth: LifeDate? = nil, death: LifeDate? = nil, mother: String? = nil, note: String = "") {
        self.id = id; self.name = name; self.spelling = spelling; self.sex = sex; self.father = father; self.order = order
        self.passedAway = passedAway; self.birth = birth; self.death = death; self.mother = mother; self.note = note
    }
    /// The name as it stands on an artwork in these letters.
    public func name(in script: Script) -> String { script == .arab && !Letters.hasArabic(name) ? spelling ?? name : name }
}

extension Person: Codable {
    enum CodingKeys: String, CodingKey { case id, name, spelling, sex, father, order, late, birth, death, mother, note, childless }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(Int.self, forKey: .id), name: try c.decode(String.self, forKey: .name), spelling: try c.decodeIfPresent(String.self, forKey: .spelling),
                  sex: (try? c.decodeIfPresent(Sex.self, forKey: .sex)) ?? .male, father: try c.decodeIfPresent(Int.self, forKey: .father), order: try c.decodeIfPresent(Int.self, forKey: .order) ?? 0,
                  passedAway: try c.decodeIfPresent(Bool.self, forKey: .late) ?? false, birth: try? c.decodeIfPresent(LifeDate.self, forKey: .birth), death: try? c.decodeIfPresent(LifeDate.self, forKey: .death),
                  mother: try c.decodeIfPresent(String.self, forKey: .mother), note: try c.decodeIfPresent(String.self, forKey: .note) ?? "")
        childless = (try? c.decodeIfPresent(Bool.self, forKey: .childless)) ?? false
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); try c.encodeIfPresent(spelling, forKey: .spelling)
        if sex == .female { try c.encode(sex, forKey: .sex) }
        try c.encodeIfPresent(father, forKey: .father); try c.encode(order, forKey: .order)
        if passedAway { try c.encode(true, forKey: .late) }
        try c.encodeIfPresent(birth, forKey: .birth); try c.encodeIfPresent(death, forKey: .death); try c.encodeIfPresent(mother, forKey: .mother)
        if !note.isEmpty { try c.encode(note, forKey: .note) }
        if childless { try c.encode(true, forKey: .childless) }
    }
}

/// How daughters appear on the copy for the guests' room. Asked in Arabic only, see `DaughterRule`.
public enum DaughterChoice: String, Codable, CaseIterable, Sendable {
    case names, count, hidden
    public var title: Text3 {
        switch self {
        case .names: return Text3(ar: "أسماؤهن مع إخوتهن", tr: "İsimleri kardeşleriyle birlikte", en: "Their names, beside their brothers")
        case .count: return Text3(ar: "عددهن فقط: «وله ابنتان»", tr: "Yalnız sayıları: “2 kızı var”", en: "Only their number: “2 daughters”")
        case .hidden: return Text3(ar: "أسماء الأبناء فقط، دون ذكر البنات", tr: "Yalnız oğulların isimleri", en: "Sons’ names only")
        }
    }
}

/// What the owner of the tree set for one artwork.
public struct ArtSettings: Codable, Hashable, Sendable {
    /// Ids of the ornaments that are switched off, see `Artwork.ornaments`.
    public var off: Set<String> = []
    /// Chosen paper, id of `Paper`.
    public var paper: String?
    public init(off: Set<String> = [], paper: String? = nil) { self.off = off; self.paper = paper }
    enum CodingKeys: String, CodingKey { case off, paper }
    public init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); off = try c.decodeIfPresent(Set<String>.self, forKey: .off) ?? []; paper = try c.decodeIfPresent(String.self, forKey: .paper) }
    public func encode(to e: Encoder) throws { var c = e.container(keyedBy: CodingKeys.self); if !off.isEmpty { try c.encode(off.sorted(), forKey: .off) }; try c.encodeIfPresent(paper, forKey: .paper) }
}

/// A family: names, places, wishes. A value: copy it freely, change it through `FamilyEditor`.
public struct Family: Identifiable, Hashable, Sendable {
    /// Version of the stored form. Raise it together with a step in `Migration.steps`.
    public static let currentVersion = 1
    public static let maxPeople = 50_000

    public internal(set) var id: UUID
    /// «آل وارف», "Çınar Ailesi": as it stands on the artwork.
    public internal(set) var title: String
    /// Title in Arabic letters when the names are Turkish and the artwork is in Arabic letters.
    public internal(set) var titleSpelling: String?
    /// Full name of the oldest ancestor as it stands on his plate: «حمد بن راشد».
    public internal(set) var founder: String
    public internal(set) var founderSpelling: String?
    public internal(set) var language: Language
    public internal(set) var script: Script
    public internal(set) var me: Person.ID?
    /// Nil: not answered yet.
    public internal(set) var daughters: DaughterChoice?
    public internal(set) var phrase: Phrase
    /// Print the mothers' names in small letters under their children's names. Off unless the family wants it.
    public internal(set) var showMothers = false
    public internal(set) var artworks: [ArtID: ArtSettings]
    /// State of the branches that were sent to relatives.
    public internal(set) var branches: [BranchShare]
    /// Set when this is not a family of one's own but a branch that a relative sent to be completed.
    public internal(set) var origin: BranchOrigin?
    /// Lines of an import that still wait for an answer. Nothing that was read is ever thrown away.
    public internal(set) var pending: [ImportEntry]
    public internal(set) var created: Date
    public internal(set) var changed: Date
    public internal(set) var rootID: Person.ID?
    var nextID: Int
    private(set) var people: [Person.ID: Person] = [:]
    private(set) var kids: [Person.ID: [Person.ID]] = [:]

    /// A new tree with its oldest ancestor. «حمد بن راشد» becomes the person «حمد»; the full name goes on the plate.
    /// `founderPassedAway`: what was ticked. Nil: he is alive unless the text says otherwise («المرحوم حمد»).
    public init(title: String, founder: String, language: Language, script: Script? = nil, founderPassedAway: Bool? = nil, now: Date = Date()) {
        let t = Letters.cased(Letters.clean(title), language), n = FounderName(Letters.cased(Letters.clean(founder), language), title: t, language)
        id = UUID(); self.title = t; self.founder = n.plate; self.language = language
        self.script = script ?? (language == .ar || Letters.hasArabic(founder) ? .arab : .latn)
        phrase = Phrase.standard; artworks = [:]; branches = []; pending = []; created = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)); changed = created; nextID = 1
        if !n.name.isEmpty { put(n.person(1, passedAway: founderPassedAway ?? false)); rootID = 1; nextID = 2 }
    }

    // MARK: reading
    public var count: Int { people.count }
    public var isEmpty: Bool { people.isEmpty }
    public var root: Person? { rootID.flatMap { people[$0] } }
    public subscript(_ id: Person.ID) -> Person? { people[id] }
    public func contains(_ id: Person.ID) -> Bool { people[id] != nil }
    public func childIDs(of id: Person.ID) -> [Person.ID] { kids[id] ?? [] }
    public func children(of id: Person.ID) -> [Person] { (kids[id] ?? []).compactMap { people[$0] } }
    public func father(of id: Person.ID) -> Person? { people[id]?.father.flatMap { people[$0] } }
    /// Father, grandfather, … up to the oldest ancestor.
    public func ancestors(of id: Person.ID) -> [Person] {
        var o: [Person] = [], c = people[id]?.father
        while let i = c, let p = people[i], o.count <= people.count { o.append(p); c = p.father }
        return o
    }
    public func isAncestor(_ a: Person.ID, of id: Person.ID) -> Bool {
        var c = people[id]?.father, n = 0
        while let i = c, n <= people.count { if i == a { return true }; c = people[i]?.father; n += 1 }
        return false
    }
    /// The person and everybody below, breadth first (the order the engine uses).
    public func branch(_ id: Person.ID) -> [Person] {
        guard let p = people[id] else { return [] }
        var o = [p], i = 0
        while i < o.count { for k in kids[o[i].id] ?? [] { if let q = people[k] { o.append(q) } }; i += 1 }
        return o
    }
    /// The person and everybody below, father before his children, eldest line first (the order of a written list).
    public func walk(_ id: Person.ID) -> [Person] {
        var o: [Person] = [], stack = [id]
        while let i = stack.popLast(), let p = people[i] { o.append(p); stack.append(contentsOf: (kids[i] ?? []).reversed()) }
        return o
    }
    /// Names in a branch, the person included.
    public func branchCount(_ id: Person.ID) -> Int { var n = 0, s = [id]; while let i = s.popLast() { if people[i] != nil { n += 1 }; s.append(contentsOf: kids[i] ?? []) }; return n }
    public var allPeople: [Person] { rootID.map(branch) ?? [] }
    /// 1 for the oldest ancestor.
    public func generation(of id: Person.ID) -> Int { ancestors(of: id).count + 1 }
    public var generations: Int {
        guard let r = rootID else { return 0 }
        var level = [r], n = 0
        while !level.isEmpty { n += 1; level = level.flatMap { kids[$0] ?? [] } }
        return n
    }
    /// The son of the oldest ancestor whose branch the person belongs to.
    public func mainBranch(of id: Person.ID) -> Person? {
        guard var p = people[id], p.id != rootID else { return nil }
        while let f = p.father, f != rootID, let q = people[f] { p = q }
        return p
    }
    public var hasDaughters: Bool { people.values.contains { $0.sex == .female && $0.id != rootID } }

    // MARK: writing (inside the core only)
    mutating func put(_ p: Person) {
        let old = people[p.id]
        if let o = old, let f = o.father, f != p.father || o.order != p.order { kids[f]?.removeAll { $0 == p.id }; if kids[f]?.isEmpty == true { kids[f] = nil } }
        people[p.id] = p
        if let f = p.father, old == nil || old!.father != f || old!.order != p.order {
            var a = kids[f] ?? []
            let i = a.firstIndex { let q = people[$0]!; return (q.order, q.id) > (p.order, p.id) } ?? a.count
            a.insert(p.id, at: i); kids[f] = a
        }
    }
    mutating func remove(_ id: Person.ID) {
        guard let p = people.removeValue(forKey: id) else { return }
        if let f = p.father { kids[f]?.removeAll { $0 == id }; if kids[f]?.isEmpty == true { kids[f] = nil } }
    }
    /// Many people at once (loading, large imports): the children lists are built in one go.
    mutating func putAll(_ list: [Person]) {
        people.reserveCapacity(people.count + list.count)
        for p in list { people[p.id] = p }
        kids = [:]
        for p in people.values { if let f = p.father { kids[f, default: []].append(p.id) } }
        for f in kids.keys { kids[f]!.sort { let a = people[$0]!, b = people[$1]!; return (a.order, a.id) < (b.order, b.id) } }
    }
    mutating func newID() -> Int { while people[nextID] != nil { nextID += 1 }; nextID += 1; return nextID - 1 }

    /// Everything except the people; used for undo.
    struct Meta: Hashable, Sendable {
        var title: String, titleSpelling: String?, founder: String, founderSpelling: String?, language: Language, script: Script, me: Int?, daughters: DaughterChoice?, phrase: Phrase, showMothers: Bool
        var artworks: [ArtID: ArtSettings], branches: [BranchShare], pending: [ImportEntry], rootID: Int?
    }
    var meta: Meta {
        get { Meta(title: title, titleSpelling: titleSpelling, founder: founder, founderSpelling: founderSpelling, language: language, script: script, me: me, daughters: daughters, phrase: phrase, showMothers: showMothers, artworks: artworks, branches: branches, pending: pending, rootID: rootID) }
        set { title = newValue.title; titleSpelling = newValue.titleSpelling; founder = newValue.founder; founderSpelling = newValue.founderSpelling; language = newValue.language; script = newValue.script; me = newValue.me; daughters = newValue.daughters
            phrase = newValue.phrase; showMothers = newValue.showMothers; artworks = newValue.artworks; branches = newValue.branches; pending = newValue.pending; rootID = newValue.rootID }
    }
}

extension Family: Codable {
    enum CodingKeys: String, CodingKey { case version, id, title, titleSpelling, founder, founderSpelling, language, script, me, daughters, phrase, showMothers, artworks, branches, origin, pending, created, changed, root, nextID, people }

    /// Reads any stored form up to the current version. Damaged links are mended: a person whose father is unknown, or who would be his own ancestor, is kept and waits in `pending`.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        let v = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard v <= Family.currentVersion else { throw FileProblem.newerVersion }
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        titleSpelling = try c.decodeIfPresent(String.self, forKey: .titleSpelling)
        founder = try c.decodeIfPresent(String.self, forKey: .founder) ?? ""
        founderSpelling = try c.decodeIfPresent(String.self, forKey: .founderSpelling)
        language = (try? c.decodeIfPresent(Language.self, forKey: .language)) ?? .ar
        script = (try? c.decodeIfPresent(Script.self, forKey: .script)) ?? .arab
        me = try c.decodeIfPresent(Int.self, forKey: .me)
        daughters = try? c.decodeIfPresent(DaughterChoice.self, forKey: .daughters)
        phrase = (try? c.decodeIfPresent(Phrase.self, forKey: .phrase)) ?? .standard
        showMothers = try c.decodeIfPresent(Bool.self, forKey: .showMothers) ?? false
        artworks = [:]
        for (k, s) in try c.decodeIfPresent([String: ArtSettings].self, forKey: .artworks) ?? [:] { if let a = ArtID(rawValue: k) { artworks[a] = s } }
        branches = try c.decodeIfPresent([BranchShare].self, forKey: .branches) ?? []
        origin = try c.decodeIfPresent(BranchOrigin.self, forKey: .origin)
        pending = try c.decodeIfPresent([ImportEntry].self, forKey: .pending) ?? []
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? Date(timeIntervalSince1970: 0)
        changed = try c.decodeIfPresent(Date.self, forKey: .changed) ?? created
        let list = try c.decodeIfPresent([Person].self, forKey: .people) ?? []
        guard list.count <= Family.maxPeople else { throw FileProblem.tooBig }
        nextID = 1; rootID = try c.decodeIfPresent(Int.self, forKey: .root)
        nextID = max(try c.decodeIfPresent(Int.self, forKey: .nextID) ?? 1, 1)
        load(list)
    }

    /// Builds the tree from a list and puts aside whoever has no place in it.
    mutating func load(_ list: [Person]) {
        var byID: [Int: Person] = [:]; var twice: [Person] = []
        for p in list { if byID[p.id] == nil { byID[p.id] = p } else { twice.append(p) } }
        if rootID == nil || byID[rootID!] == nil { rootID = list.first { $0.father == nil || byID[$0.father!] == nil }?.id ?? list.first?.id }
        if let r = rootID, byID[r]?.father != nil { byID[r]!.father = nil }
        people = [:]; kids = [:]; putAll(Array(byID.values))
        if let r = rootID {
            let reached = Set(branch(r).map(\.id))
            if reached.count < byID.count || !twice.isEmpty {
                let lost = list.filter { !reached.contains($0.id) } + twice
                for p in lost { people[p.id] = reached.contains(p.id) ? people[p.id] : nil }
                putAll([]); setAside(lost, names: byID)
            }
        }
        if let m = me, people[m] == nil { me = nil }
    }
    private mutating func setAside(_ lost: [Person], names: [Int: Person]) {
        var next = (pending.map(\.id).max() ?? -1) + 1; var at: [Int: Int] = [:]
        for p in lost where at[p.id] == nil { at[p.id] = next; next += 1 }
        for p in lost {
            var up: Int?
            if let f = p.father, let i = at[f], i < at[p.id]! { up = i }          // only links to an earlier line, so no ring can remain
            else if let f = p.father, let q = names[f], people[f] != nil {          // the father is in the tree: name him
                pending.append(ImportEntry(id: next, name: q.name, isReference: true, line: 0, person: f)); up = next; next += 1
            }
            pending.append(ImportEntry(id: at[p.id]!, name: p.name, sex: p.sex, passedAway: p.passedAway, birth: p.birth, death: p.death, note: p.note, mother: p.mother, father: up, line: 0))
        }
        pending.sort { $0.id < $1.id }
    }

    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(Family.currentVersion, forKey: .version); try c.encode(id, forKey: .id); try c.encode(title, forKey: .title); try c.encodeIfPresent(titleSpelling, forKey: .titleSpelling)
        try c.encode(founder, forKey: .founder); try c.encodeIfPresent(founderSpelling, forKey: .founderSpelling); try c.encode(language, forKey: .language); try c.encode(script, forKey: .script)
        try c.encodeIfPresent(me, forKey: .me); try c.encodeIfPresent(daughters, forKey: .daughters); try c.encode(phrase, forKey: .phrase); if showMothers { try c.encode(true, forKey: .showMothers) }
        try c.encode(Dictionary(uniqueKeysWithValues: artworks.map { ($0.key.rawValue, $0.value) }), forKey: .artworks)
        if !branches.isEmpty { try c.encode(branches, forKey: .branches) }
        try c.encodeIfPresent(origin, forKey: .origin)
        if !pending.isEmpty { try c.encode(pending, forKey: .pending) }
        try c.encode(created, forKey: .created); try c.encode(changed, forKey: .changed); try c.encodeIfPresent(rootID, forKey: .root); try c.encode(nextID, forKey: .nextID); try c.encode(allPeople, forKey: .people)
    }
}
