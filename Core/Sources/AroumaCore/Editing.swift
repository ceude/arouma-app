import Foundation

public enum EditProblem: Error, Equatable {
    case unknownPerson, emptyName, underOwnDescendant, sameLine, isRoot, rootNeedsHeir, tooManyPeople
    public func text(_ l: Language) -> String {
        switch self {
        case .unknownPerson: return Text3(ar: "هذا الاسم لم يعد في الشجرة.", tr: "Bu isim artık ağaçta yok.", en: "This name is no longer in the tree.")[l]
        case .emptyName: return Text3(ar: "اكتب الاسم أولًا.", tr: "Önce ismi yazın.", en: "Write the name first.")[l]
        case .underOwnDescendant: return Text3(ar: "لا يمكن نقله تحت أحد أبنائه أو أحفاده.", tr: "Kendi çocuğunun ya da torununun altına taşınamaz.", en: "A person cannot be moved below their own child or grandchild.")[l]
        case .sameLine: return Text3(ar: "أحدهما من آباء الآخر، فلا يُدمجان.", tr: "Biri diğerinin atası, birleştirilemez.", en: "One is an ancestor of the other, so they cannot be merged.")[l]
        case .isRoot: return Text3(ar: "هو أقدم جدّ في الشجرة، فلا يُنقل.", tr: "Ağacın en eski dedesi taşınamaz.", en: "The oldest ancestor of the tree cannot be moved.")[l]
        case .rootNeedsHeir: return Text3(ar: "له أكثر من ابن، فلا يُحذف وحده.", tr: "Birden çok çocuğu var, tek başına silinemez.", en: "He has several children, so he cannot be removed on his own.")[l]
        case .tooManyPeople: return Text3(ar: "بلغت الشجرة أكبر عدد من الأسماء.", tr: "Ağaç en yüksek isim sayısına ulaştı.", en: "The tree has reached the largest number of names.")[l]
        }
    }
}

/// What an edit did, for the line «نُقل فهد ومعه 3 أسماء · تراجع».
public struct EditNote: Hashable, Sendable {
    public enum Kind: Sendable { case add, rename, change, move, order, merge, delete, settings, importNames, branch }
    public let kind: Kind
    public let name: String
    public let sex: Sex
    /// Further names that were touched (below the person).
    public let others: Int
    public func text(_ l: Language) -> String {
        let f = sex == .female
        func also(_ ar: String, _ tr: String, _ en: String) -> String {
            switch l {
            case .ar: return "\(ar) \(name)" + (others > 0 ? " \(f ? "ومعها" : "ومعه") \(Grammar.count(others, .name, .ar))" : "")
            case .tr: return (others > 0 ? "\(name) ve \(others) isim " : "\(name) ") + tr
            case .en: return (others > 0 ? "\(name) and \(Grammar.count(others, .name, .en)) " : "\(name) ") + en
            }
        }
        switch kind {
        case .add: return also(f ? "أُضيفت" : "أُضيف", "eklendi", "added")
        case .rename: return Text3(ar: "صُحّح الاسم: \(name)", tr: "İsim düzeltildi: \(name)", en: "Name corrected: \(name)")[l]
        case .change: return Text3(ar: "حُفظ التعديل: \(name)", tr: "Kaydedildi: \(name)", en: "Saved: \(name)")[l]
        case .move: return also(f ? "نُقلت" : "نُقل", "taşındı", "moved")
        case .order: return Text3(ar: "تغيّر ترتيب الأبناء", tr: "Çocukların sırası değişti", en: "Order of the children changed")[l]
        case .merge: return Text3(ar: "دُمج الاسمان: \(name)", tr: "\(name) birleştirildi", en: "\(name) merged")[l]
        case .delete: return also(f ? "حُذفت" : "حُذف", "silindi", "removed")
        case .settings: return Text3(ar: "حُفظ التعديل", tr: "Kaydedildi", en: "Saved")[l]
        case .importNames: return others == 0 ? Text3(ar: "حُفظ التعديل", tr: "Kaydedildi", en: "Saved")[l] : Text3(ar: "\((3...10).contains(others % 100) ? "أُضيفت" : "أُضيف") \(Grammar.count(others, .name, .ar))", tr: "\(others) isim eklendi", en: "\(Grammar.count(others, .name, .en)) added")[l]
        case .branch: return Text3(ar: "اعتُمد فرع \(name)", tr: "\(Turkish.genitive(name)) dalı onaylandı", en: "\(name)’s branch approved")[l]
        }
    }
}

/// The only way to change a family. Every command can be undone.
public struct FamilyEditor: Sendable {
    public private(set) var family: Family
    struct Step: Sendable { let note: EditNote; var people: [Person.ID: (old: Person?, new: Person?)]; let oldMeta: Family.Meta, newMeta: Family.Meta }
    private var done: [Step] = [], undone: [Step] = []
    private var touched: [Person.ID: Person?] = [:]
    public static let maxSteps = 200

    public init(_ family: Family) { self.family = family }
    public var canUndo: Bool { !done.isEmpty }
    public var canRedo: Bool { !undone.isEmpty }
    public var lastNote: EditNote? { done.last?.note }

    // MARK: groundwork
    private mutating func put(_ p: Person) { if touched[p.id] == nil { touched[p.id] = .some(family[p.id]) }; family.put(p) }
    private mutating func drop(_ id: Person.ID) { if touched[id] == nil { touched[id] = .some(family[id]) }; family.remove(id) }
    /// Runs one command. If it fails nothing has changed.
    @discardableResult mutating func perform<T>(_ note: (T) -> EditNote, _ work: (inout FamilyEditor) throws -> T) throws -> T {
        let before = family; touched = [:]
        do {
            let r = try work(&self)
            guard family.count <= Family.maxPeople else { throw EditProblem.tooManyPeople }
            var people: [Person.ID: (old: Person?, new: Person?)] = [:]
            for (id, old) in touched where old != family[id] { people[id] = (old, family[id]) }
            touched = [:]
            if !people.isEmpty || before.meta != family.meta {
                family.changed = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
                done.append(Step(note: note(r), people: people, oldMeta: before.meta, newMeta: family.meta)); undone = []
                if done.count > FamilyEditor.maxSteps { done.removeFirst() }
            }
            return r
        } catch { family = before; touched = [:]; throw error }
    }
    private mutating func play(_ s: Step, back: Bool) {
        for (id, v) in s.people { if (back ? v.old : v.new) == nil { family.remove(id) } }
        for (_, v) in s.people { if let p = back ? v.old : v.new { family.put(p) } }
        family.meta = back ? s.oldMeta : s.newMeta
        family.changed = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    }
    /// Several commands that were given with one touch are taken back with one touch.
    public mutating func together<R>(_ work: (inout FamilyEditor) throws -> R) rethrows -> R {
        let earlier = done; done = []
        defer {
            if done.count > 1, let a = done.first, let z = done.last {
                var people = a.people
                for s in done.dropFirst() { for (id, v) in s.people { people[id] = (people[id].map { $0.old } ?? v.old, v.new) } }
                let n = done.map(\.note), added = n.allSatisfy { $0.kind == .add }
                done = [Step(note: added ? EditNote(kind: .add, name: a.note.name, sex: a.note.sex, others: n.count - 1) : n.last { $0.kind != .settings } ?? z.note, people: people.filter { $0.value.old != $0.value.new }, oldMeta: a.oldMeta, newMeta: z.newMeta)]
            }
            done = Array((earlier + done).suffix(FamilyEditor.maxSteps))
        }
        return try work(&self)
    }
    @discardableResult public mutating func undo() -> EditNote? { guard let s = done.popLast() else { return nil }; play(s, back: true); undone.append(s); return s.note }
    @discardableResult public mutating func redo() -> EditNote? { guard let s = undone.popLast() else { return nil }; play(s, back: false); done.append(s); return s.note }

    private func need(_ id: Person.ID) throws -> Person { guard let p = family[id] else { throw EditProblem.unknownPerson }; return p }
    private func proper(_ name: String) throws -> String { let n = Letters.cased(Letters.clean(name), family.language); guard Letters.hasLetter(n) else { throw EditProblem.emptyName }; return n }
    private func note(_ k: EditNote.Kind, _ p: Person, _ others: Int = 0) -> EditNote { EditNote(kind: k, name: p.name, sex: p.sex, others: others) }
    /// Children get the numbers 0, 1, 2 … in this order.
    private mutating func number(_ ids: [Person.ID]) { for (i, k) in ids.enumerated() { if var p = family[k], p.order != i { p.order = i; put(p) } } }

    // MARK: people
    /// Adds a son or daughter; without `at` as the youngest.
    @discardableResult public mutating func add(_ name: String, sex: Sex = .male, to father: Person.ID, at place: Int? = nil, passedAway: Bool = false, birth: LifeDate? = nil, death: LifeDate? = nil, spelling: String? = nil) throws -> Person.ID {
        let n = try proper(name); _ = try need(father)
        return try perform({ [f = sex] _ in EditNote(kind: .add, name: n, sex: f, others: 0) }) { e in
            e.insert(Person(id: e.family.newID(), name: n, spelling: spelling, sex: sex, passedAway: passedAway || death != nil, birth: birth, death: death), under: father, at: place)
        }
    }
    /// Adds what was typed on the page "add names".
    @discardableResult public mutating func add(_ t: TypedName, sex: Sex, passedAway: Bool = false, to father: Person.ID) throws -> Person.ID {
        let n = try proper(t.name); _ = try need(father)
        return try perform({ _ in EditNote(kind: .add, name: n, sex: sex, others: 0) }) { e in
            e.insert(Person(id: e.family.newID(), name: n, sex: sex, passedAway: passedAway || t.passedAway, birth: t.birth, death: t.death, mother: t.mother, note: t.note), under: father)
        }
    }
    /// Adds without a step of its own.
    @discardableResult mutating func insert(_ p: Person, under father: Person.ID, at place: Int? = nil) -> Person.ID {
        var p = p; var ids = family.childIDs(of: father); p.father = father
        if let i = place, i < ids.count { ids.insert(p.id, at: max(0, i)); p.order = Int.max / 2; put(p); number(ids) } else { p.order = (ids.last.flatMap { family[$0]?.order } ?? -1) + 1; put(p) }
        return p.id
    }
    /// A forefather who became known later is put above the oldest ancestor. `fullName` is what stands on his plate: «راشد بن سعود».
    @discardableResult public mutating func addAncestor(_ fullName: String, passedAway: Bool = true) throws -> Person.ID {
        let full = try proper(fullName), n = Lineage.firstName(of: full, title: family.title)
        return try perform({ _ in EditNote(kind: .add, name: n, sex: .male, others: 0) }) { e in
            let id = e.family.newID(); let old = e.family.root
            e.put(Person(id: id, name: n, passedAway: passedAway))
            if var r = old { r.father = id; r.order = 0; e.put(r) }
            e.family.rootID = id; e.family.founder = full; e.family.founderSpelling = nil
            return id
        }
    }
    public mutating func rename(_ id: Person.ID, to name: String, spelling: String? = nil) throws {
        let n = try proper(name), old = try need(id)
        try perform({ _ in EditNote(kind: .rename, name: n, sex: old.sex, others: 0) }) { e in
            var p = old; p.name = n; if let s = spelling { p.spelling = Letters.clean(s) } else if Letters.key(n) != Letters.key(old.name) { p.spelling = nil }
            e.put(p)
            // the plate of the oldest ancestor follows his name: «حمد بن راشد» → «محمد بن راشد»
            if id == e.family.rootID, n != old.name { let f = e.family.founder; if f == old.name || f.hasPrefix(old.name + " ") { e.family.founder = n + f.dropFirst(old.name.count) } else if f.isEmpty { e.family.founder = n } }
        }
    }
    /// Everything about one person except the place in the tree. The page "edit" saves through this in one step.
    public mutating func change(_ id: Person.ID, _ edit: (inout Person) -> Void) throws {
        let old = try need(id); var p = old; edit(&p); p.name = try proper(p.name); p.father = old.father; p.order = old.order
        p.spelling = p.spelling.map(Letters.clean).flatMap { $0.isEmpty ? nil : $0 }; p.mother = p.mother.map(Letters.clean).flatMap { $0.isEmpty ? nil : $0 }
        try perform({ [q = p] _ in EditNote(kind: q.name != old.name ? .rename : .change, name: q.name, sex: q.sex, others: 0) }) { $0.put(p) }
    }
    public mutating func setPassedAway(_ id: Person.ID, _ on: Bool, death: LifeDate? = nil) throws { try change(id) { $0.passedAway = on; $0.death = on ? death ?? $0.death : nil } }
    public mutating func setSpelling(_ id: Person.ID, _ s: String?) throws { try change(id) { $0.spelling = s } }

    /// Moves a person with everybody below to another father. Never below himself.
    public mutating func move(_ id: Person.ID, to father: Person.ID, at place: Int? = nil) throws {
        let p = try need(id); _ = try need(father)
        if id == family.rootID { throw EditProblem.isRoot }
        if id == father || family.isAncestor(id, of: father) { throw EditProblem.underOwnDescendant }
        if p.father == father { if let i = place { try reorder(id, to: i) }; return }
        let below = family.branchCount(id) - 1
        try perform({ [n = note(.move, p, below)] _ in n }) { e in
            let from = p.father!; e.insert(p, under: father, at: place); e.number(e.family.childIDs(of: from))
        }
    }
    /// New place among the brothers and sisters, 0 = eldest.
    public mutating func reorder(_ id: Person.ID, to place: Int) throws {
        let p = try need(id); guard let f = p.father else { throw EditProblem.isRoot }
        var ids = family.childIDs(of: f); ids.removeAll { $0 == id }; ids.insert(id, at: min(max(0, place), ids.count))
        try perform({ [n = note(.order, p)] _ in n }) { $0.number(ids) }
    }
    public mutating func reorder(childrenOf father: Person.ID, _ order: [Person.ID]) throws {
        let f = try need(father), have = family.childIDs(of: father), wanted = order.filter(Set(have).contains)
        var seen = Set<Int>(); let ids = (wanted + have).filter { seen.insert($0).inserted }
        try perform({ [n = note(.order, f)] _ in n }) { $0.number(ids) }
    }
    /// Two entries for one person become one. `other` disappears; what only he had (children, dates, spelling, note) goes to `id`. Children with the same name are merged too, so a branch that was typed twice becomes one.
    public mutating func merge(_ other: Person.ID, into id: Person.ID) throws {
        let p = try need(id); _ = try need(other)
        if id == other { return }
        if family.isAncestor(other, of: id) || family.isAncestor(id, of: other) { throw EditProblem.sameLine }
        try perform({ [n = note(.merge, p)] _ in n }) { $0.mergeWithout(other, into: id) }
    }
    mutating func mergeWithout(_ first: Person.ID, into target: Person.ID) {
        var work = [(first, target)], i = 0
        while i < work.count {
            let (o, k) = work[i]; i += 1
            guard let a = family[o], var b = family[k] else { continue }
            b.passedAway = b.passedAway || a.passedAway; b.spelling = b.spelling ?? a.spelling; b.birth = b.birth ?? a.birth; b.death = b.death ?? a.death; b.mother = b.mother ?? a.mother
            if !a.note.isEmpty, !b.note.contains(a.note) { b.note += (b.note.isEmpty ? "" : "\n") + a.note }
            put(b)
            let have = Dictionary(family.children(of: k).map { (Letters.key($0.name) + $0.sex.rawValue, $0.id) }, uniquingKeysWith: { x, _ in x })
            for c in family.children(of: o) { if let same = have[Letters.key(c.name) + c.sex.rawValue] { work.append((c.id, same)) } else { insert(c, under: k) } }
            if family.me == o { family.me = k }
            for j in family.branches.indices where family.branches[j].person == o { family.branches[j].person = k }
        }
        for (o, _) in work.reversed() { drop(o) }
    }
    public enum BelowRule: Sendable { case deleteAll, keepChildren }
    /// Deletes a person. `.keepChildren`: the children move up to the grandfather, into the place of the deleted one.
    public mutating func delete(_ id: Person.ID, _ rule: BelowRule) throws {
        let p = try need(id), kids = family.children(of: id)
        if id == family.rootID, rule == .keepChildren, kids.count > 1 { throw EditProblem.rootNeedsHeir }
        let below = rule == .deleteAll ? family.branchCount(id) - 1 : 0
        try perform({ [n = note(.delete, p, below)] _ in n }) { e in
            if rule == .keepChildren {
                if let f = p.father {
                    var ids = e.family.childIDs(of: f); let at = ids.firstIndex(of: id)!
                    ids.replaceSubrange(at...at, with: kids.map(\.id))
                    for var k in kids { k.father = f; k.order = Int.max / 2; e.put(k) }
                    e.drop(id); e.number(ids)
                } else { if var k = kids.first { k.father = nil; k.order = 0; e.put(k); e.family.founder = k.name; e.family.founderSpelling = nil }; e.family.rootID = kids.first?.id; e.drop(id) }
            } else {
                let gone = e.family.branch(id).map(\.id)
                for g in gone.reversed() { e.drop(g) }
                if id == e.family.rootID { e.family.rootID = nil }
                if let f = p.father { e.number(e.family.childIDs(of: f)) }
            }
            if let m = e.family.me, e.family[m] == nil { e.family.me = nil }
            let left = e.family; e.family.branches = left.branches.filter { left.contains($0.person) }
        }
    }

    // MARK: the family
    private mutating func settings(_ edit: (inout Family) -> Void) { let t = family.title; _ = try? perform({ (_: Void) in EditNote(kind: .settings, name: t, sex: .male, others: 0) }) { edit(&$0.family) } }
    public mutating func setTitle(_ t: String, spelling: String? = nil) { settings { $0.title = Letters.cased(Letters.clean(t), $0.language); $0.titleSpelling = spelling.map(Letters.clean) } }
    /// Full name on the plate of the oldest ancestor. His own name in the tree follows.
    public mutating func setFounder(_ full: String, spelling: String? = nil) {
        let f = Letters.cased(Letters.clean(full), family.language); guard !f.isEmpty else { return }
        let n = Lineage.firstName(of: f, title: family.title)
        _ = try? perform({ (_: Void) in EditNote(kind: .rename, name: f, sex: .male, others: 0) }) { e in
            e.family.founder = f; e.family.founderSpelling = spelling.map(Letters.clean)
            if var r = e.family.root { if r.name != n { r.name = n; r.spelling = nil; e.put(r) } } else { let id = e.family.newID(); e.put(Person(id: id, name: n, passedAway: true)); e.family.rootID = id }
        }
    }
    public mutating func setLanguage(_ l: Language) { settings { $0.language = l } }
    public mutating func setScript(_ s: Script) { settings { $0.script = s } }
    public mutating func setMe(_ id: Person.ID?) { settings { f in f.me = id.flatMap { f.contains($0) ? $0 : nil } } }
    public mutating func setDaughters(_ d: DaughterChoice?) { settings { $0.daughters = d } }
    public mutating func setPhrase(_ p: Phrase) { settings { $0.phrase = p } }
    public mutating func setShowMothers(_ on: Bool) { settings { $0.showMothers = on } }
    public mutating func setOrnament(_ id: String, of art: ArtID, on: Bool) { settings { if on { $0.artworks[art, default: ArtSettings()].off.remove(id) } else { $0.artworks[art, default: ArtSettings()].off.insert(id) } } }
    public mutating func setPreset(_ p: OrnamentPreset, of art: ArtID) { settings { $0.artworks[art, default: ArtSettings()].off = Set(Artwork.of(art).ornaments.map(\.id)).subtracting(p.on) } }
    public mutating func setPaper(_ id: String?, of art: ArtID) { settings { $0.artworks[art, default: ArtSettings()].paper = id } }
    /// Confirms spellings in Arabic letters for many people in one step.
    public mutating func confirmSpellings(_ s: [Person.ID: String]) {
        _ = try? perform({ (_: Void) in EditNote(kind: .settings, name: "", sex: .male, others: 0) }) { e in for (id, t) in s { if var p = e.family[id] { let c = Letters.clean(t); p.spelling = c.isEmpty ? nil : c; e.put(p) } } }
    }
    // used by import and by the branches
    mutating func setBranches(_ b: [BranchShare]) { settings { $0.branches = b } }
    mutating func write(_ p: Person) { put(p) }
    mutating func erase(_ id: Person.ID) { drop(id) }
    mutating func renumber(_ ids: [Person.ID]) { number(ids) }
    mutating func with(_ edit: (inout Family) -> Void) { edit(&family) }
}
