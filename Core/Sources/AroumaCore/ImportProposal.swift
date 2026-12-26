import Foundation

/// A question the import cannot answer itself.
public struct ImportQuestion: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// Several people carry the father's name.
        case whichPerson
        /// The father is not written, or nobody of his name is known.
        case fatherMissing
        /// The same name already stands below the same father.
        case samePerson
        /// Lines of names without «بن» or commas.
        case howToRead
    }
    public struct Choice: Identifiable, Hashable, Sendable {
        public let id: String
        public let title: Text3
        public let answer: ImportAnswer
    }
    public let id: String
    public let kind: Kind
    /// Who the question is about: «نايف بن راشد», or the first of several.
    public let subject: String
    /// Everybody the answer applies to.
    public let names: [String]
    public let lines: [Int]
    /// The name that fits several people: «راشد».
    public let sharedName: String
    /// How many people carry it.
    public let count: Int
    public let choices: [Choice]
    /// Should the screen offer "someone else" (search in the whole tree)?
    public let allowsSearch: Bool
    let isTable: Bool
    /// Ids of the import entries behind `names`.
    var entries: [Int] = []
    /// The grandfather of these names, if the list names him: «أحفاد خالد».
    var elder = ""
    /// One of the choices is right for sure.
    var isClosed = false
    /// Why the father is open, if there is more to say than that he is not written.
    var reason: Text3?
    /// Should the screen offer a field for the father's name? The answer is `.childOfNew`.
    public var allowsNewFather: Bool { kind == .fatherMissing && !isClosed }
    /// Every question can be answered with "this is no name" (`.leaveOut`), unless a choice says so already.
    public var allowsLeaveOut: Bool { !choices.contains { $0.answer == .leaveOut } }
    public var leaveOutLabel: Text3 { kind != .howToRead && names.count > 1 ? Text3(ar: "ليست أسماء، احذفها", tr: "Bunlar isim değil, çıkar", en: "These are not names, leave them out") : Text3(ar: "ليس اسمًا، احذفه", tr: "Bu bir isim değil, çıkar", en: "This is not a name, leave it out") }
    /// «سالم وفهد وناصر», "Hüseyin, Ali, Hasan +3"
    static func subject(_ n: [String], _ l: Language) -> String { n.count > 4 ? n.prefix(3).joined(separator: l == .ar ? "، " : ", ") + " +\(n.count - 3)" : Grammar.list(n, l) }
    /// Label of that field.
    public var newFatherLabel: Text3 { names.count > 1 && sharedName.isEmpty ? Text3(ar: "اكتب اسم أبيهم", tr: "Babalarının ismini yazın", en: "Write their father’s name") : Text3(ar: "اكتب اسم أبيه", tr: "Babasının ismini yazın", en: "Write the father’s name") }

    /// «عندكم ستة باسم راشد. أيهم أبوه؟»
    public func text(_ l: Language) -> String {
        let many = names.count > 1
        switch kind {
        case .whichPerson:
            if count < 2 { return Text3(ar: "في الشجرة \(sharedName). هل هو \(many ? "أبوهم" : "أبوه")؟", tr: "Ağaçta \(sharedName) var. \(many ? "Babaları" : "Babası") o mu?", en: "\(sharedName) is in the tree. Is he the father?")[l] }
            let n = Grammar.numberWord(count, l)
            switch l {
            case .ar: return "عندكم \(n) باسم \(sharedName). \(count == 2 ? "أيهما" : "أيهم") \(many ? "أبوهم" : "أبوه")؟"
            case .tr: return "Ağaçta \(n) \(sharedName) var. \(many ? "Babaları" : "Babası") hangisi?"
            case .en: return "There are \(n) people named \(sharedName). Which one is the father?"
            }
        case .fatherMissing:
            if !elder.isEmpty { return Text3(ar: many ? "أحفاد \(elder). من أبوهم؟" : "من أحفاد \(elder). من أبوه؟", tr: "\(Turkish.genitive(elder)) \(many ? "torunları. Babaları" : "torunu. Babası") kim?", en: many ? "Grandchildren of \(elder). Who is their father?" : "A grandchild of \(elder). Who is the father?")[l] }
            if let r = reason { return r[l] }
            if sharedName.isEmpty {
                return many ? Text3(ar: "لم يُكتب اسم أبيهم. أبناء من هم؟", tr: "Babalarının ismi yazılmamış. Kimin çocukları?", en: "Their father is not written. Whose children are they?")[l]
                            : Text3(ar: "لم يُكتب اسم أبيه.", tr: "Babasının ismi yazılmamış.", en: "The father’s name is not written.")[l]
            }
            return Text3(ar: "لا نجد \(sharedName) في الشجرة. ابن من هو؟", tr: "\(sharedName) ağaçta yok. Babası kim?", en: "\(sharedName) is not in the tree yet. Who is his father?")[l]
        case .samePerson: return Text3(ar: "موجود في الشجرة من قبل. هل هو نفسه؟", tr: "Bu isim ağaçta var. Aynı kişi mi?", en: "This name is already in the tree. Is it the same person?")[l]
        case .howToRead: return Text3(ar: "«\(subject)»: كيف نقرأ هذا السطر؟", tr: "“\(subject)”: bu satırı nasıl okuyalım?", en: "“\(subject)”: how should we read this line?")[l]
        }
    }
    /// «السطر 41», "41. satır"
    public func place(_ l: Language) -> String {
        guard let n = lines.first, n > 0 else { return "" }
        return Table.place(line: n, table: isTable)[l]
    }
}
extension ImportQuestion.Choice {
    /// Two men of the import with the same written lineage are told apart by their line.
    static func distinct(_ a: [(choice: Self, line: Int)], isTable: Bool) -> [Self] {
        var n: [String: Int] = [:]; for x in a { n[x.choice.title.ar, default: 0] += 1 }
        return a.map { x in
            guard n[x.choice.title.ar]! > 1, x.line > 0 else { return x.choice }
            let t = x.choice.title, p = Table.place(line: x.line, table: isTable)
            return .init(id: x.choice.id, title: Text3(ar: t.ar + " · " + p.ar, tr: t.tr + " · " + p.tr, en: t.en + " · " + p.en.lowercased()), answer: x.choice.answer)
        }
    }
}

public enum ImportAnswer: Hashable, Sendable {
    /// Somebody who is already in the tree (also the result of the search).
    case person(Person.ID)
    /// Somebody of the same import.
    case entry(Int)
    /// A new person who is a child of somebody in the tree.
    case childOf(Person.ID)
    /// The father is not in the tree either; the user typed his name (`ImportQuestion.allowsNewFather`).
    case childOfNew(String)
    /// The father is somebody of the same import (`ImportProposal.search`).
    case childOfEntry(Int)
    /// He has no father in this tree: he is its oldest ancestor. Only offered while the tree is empty.
    case oldest
    case same, different
    /// The names of one question have different fathers: every name gets a question of its own.
    case separate
    /// The man stands above the oldest ancestor of the tree.
    case aboveFounder
    case reading(SpacedNames)
    /// Leave these names out.
    case leaveOut
}

/// How a line of names without any sign between them is meant.
public enum SpacedNames: String, Hashable, Sendable, CaseIterable { case ask, lineage, siblings, oneName }

/// What an import would do to the tree. Nothing changes before `apply`. Every answer gives a new, complete proposal.
public struct ImportProposal: Sendable {
    /// Where a new person will stand.
    public enum Place: Hashable, Sendable { case under(Person.ID), underNew(Int), root }
    public struct NewPerson: Identifiable, Hashable, Sendable {
        /// Id of the import entry.
        public let id: Int
        public let name: String
        public let sex: Sex
        public let passedAway: Bool
        public let birth: LifeDate?, death: LifeDate?, mother: String?, note: String
        public let place: Place
        /// Was he listed, or only named as a father?
        public let listed: Bool
        public let line: Int
    }
    /// Something the list knows about a person who is already in the tree: he passed away, a date, …
    public struct Update: Identifiable, Hashable, Sendable { public let id: Person.ID; public let passedAway: Bool; public let birth: LifeDate?, death: LifeDate?, mother: String?; public var note: String?
        public func text(_ l: Language) -> String {
            var o: [String] = []
            if passedAway { o.append(Text3(ar: "صار: رحمه الله", tr: "Rahmetli olarak işaretlendi", en: "Now marked as passed away")[l]) }
            if let b = birth { o.append(Text3(ar: "الميلاد ", tr: "Doğum ", en: "Born ")[l] + b.text(l)) }
            if let d = death { o.append(Text3(ar: "الوفاة ", tr: "Vefat ", en: "Died ")[l] + d.text(l)) }
            if let m = mother { o.append(Text3(ar: "الأم ", tr: "Annesi ", en: "Mother ")[l] + m) }
            if let n = note { o.append(Text3(ar: "ملاحظة: ", tr: "Not: ", en: "Note: ")[l] + n) }
            return o.joined(separator: l == .ar ? "، " : ", ")
        }
    }
    /// A father and the names that were found for him: «خالد بن ناصر: أبناؤه عبدالله وزايد وناصر».
    public struct Group: Identifiable, Hashable, Sendable { public let id: String; public let father: String; public let fatherSex: Sex; public let sons: [String], daughters: [String]
        public func text(_ l: Language) -> String {
            let k = Grammar.list(sons + daughters, l), n = sons.count + daughters.count
            switch l {
            case .ar:
                let own = fatherSex == .male
                let w = daughters.isEmpty ? (n == 1 ? (own ? "ابنه" : "ابنها") : n == 2 ? (own ? "ابناه" : "ابناها") : own ? "أبناؤه" : "أبناؤها") : sons.isEmpty ? (n == 1 ? (own ? "ابنته" : "ابنتها") : n == 2 ? (own ? "ابنتاه" : "ابنتاها") : own ? "بناته" : "بناتها") : own ? "أبناؤه وبناته" : "أبناؤها وبناتها"
                return "\(father): \(w) \(k)"
            case .tr: return n == 1 ? "\(Turkish.genitive(father)) \(sons.isEmpty ? "kızı" : "oğlu") \(k)" : "\(Turkish.genitive(father)) çocukları \(k)"
            case .en: return "\(father): \(n == 1 ? (sons.isEmpty ? "daughter" : "son") : sons.isEmpty ? "daughters" : daughters.isEmpty ? "sons" : "children") \(k)"
            }
        }
    }

    public let family: Family
    /// The names were pasted while this person's children were being entered.
    public let context: Person.ID?
    enum Source: Sendable { case text(String), table(Table), entries }
    let source: Source
    public private(set) var reading: ImportReading
    public private(set) var answers: [String: ImportAnswer] = [:]
    public private(set) var additions: [NewPerson] = []
    public private(set) var updates: [Update] = []
    public private(set) var groups: [Group] = []
    public private(set) var questions: [ImportQuestion] = []
    /// People of the list who already stand in the tree at the right place.
    public private(set) var alreadyThere: [Int: Person.ID] = [:]
    /// Names of the list that were left out because they stand below the same father already.
    public private(set) var known: [String] = []
    /// What the user threw out because it is no name. Shown on the page, so that a wrong tap is seen.
    public var thrownOut: [String] { reading.entries.filter { leftOut.contains($0.id) && !$0.isReference }.map(\.name) + (answers["read"] == .leaveOut ? reading.unread.map(\.name) : []) }
    /// Everything that will be added or changed, one line each: the fathers with their new children, a man who stands alone, and news about people who are there already.
    public func news(_ l: Language) -> [String] {
        let fathers = Set(groups.map(\.id))
        return groups.map { $0.text(l) } + additions.filter { $0.place == .root && !fathers.contains("e\($0.id)") }.map(\.name) + updates.map { "\(Lineage.text($0.id, in: family, l, names: 2)): \($0.text(l))" }
    }
    /// Is there anything to do: new names, news about known ones, or names that waited and are thrown out now?
    public var canApply: Bool { if !additions.isEmpty || !updates.isEmpty { return true }; if case .entries = source { return !thrownOut.isEmpty || !alreadyThere.isEmpty }; return false }
    /// Entries that wait for an answer; they are kept with the family.
    private(set) var waiting: [ImportEntry] = []
    private(set) var leftOut: Set<Int> = []

    /// Reads names from a message, a note, a list.
    public init(text: String, into family: Family, childrenOf context: Person.ID? = nil) { self.init(source: .text(text), reading: TextReader.read(text, family: family), family: family, context: context) }
    /// Reads names from an .xlsx, .csv or .tsv file.
    /// `context`: the file was opened on the page of this person; whoever has no father in it belongs below him.
    public init(file data: Data, name: String, into family: Family, childrenOf context: Person.ID? = nil) throws {
        if let t = try Table.message(data, name: name) { self.init(text: t, into: family, childrenOf: context) } else { try self.init(table: Table(data: data, name: name), into: family, childrenOf: context) }
    }
    public init(table: Table, into family: Family, childrenOf context: Person.ID? = nil) { self.init(source: .table(table), reading: TableReader.read(table, family: family), family: family, context: context) }
    /// The questions that were left open earlier.
    public init(pendingOf family: Family) { var r = ImportReading(); r.entries = family.pending; var f = family; f.pending = []; self.init(source: .entries, reading: r, family: f, context: nil) }

    init(source: Source, reading: ImportReading, family: Family, context: Person.ID?) { self.source = source; self.reading = reading; self.family = family; self.context = context; solve() }

    /// Names that were understood (new, or already in the tree) out of all names in the list.
    public var understood: Int { additions.count + alreadyThere.count }
    public var total: Int { understood + waiting.filter { !$0.isReference }.count }
    public var skipped: [SkippedLine] { reading.skipped }
    /// The surname in the list, as long as the family has no name yet. `apply` takes it.
    public var suggestedFamilyName: String? { family.title.isEmpty ? reading.familyName : nil }
    /// Daughters recognised by their name only: worth a look.
    public var assumedDaughters: [String] { reading.entries.filter { reading.assumedDaughters.contains($0.id) }.map(\.name) }
    /// Names such as نور that fit sons and daughters; taken as sons until corrected.
    public var unclearSex: [String] { reading.entries.filter { reading.unclearSex.contains($0.id) }.map(\.name) }
    /// «فهمنا 4 أسماء من 5», "8 isimden 7’sini anladık"
    public func summary(_ l: Language) -> String {
        let a = understood, b = total
        if a == 0 {
            if b == 0 { return Text3(ar: "لم نجد أسماء بعد", tr: "Henüz bir isim bulamadık", en: "No names found yet")[l] }
            switch l {
            case .ar: return "\(Grammar.count(b, .name, .ar)) " + (b == 1 ? "ينتظر" : b == 2 ? "ينتظران" : "تنتظر") + " جوابك"
            case .tr: return "\(b) isim cevabınızı bekliyor"
            case .en: return b == 1 ? "One name is waiting for your answer" : "\(b) names are waiting for your answer"
            }
        }
        if reading.isTable {
            switch l {
            case .ar: return a == b ? "قرأنا \(Grammar.count(a, .name, .ar, role: .object))" : "قرأنا \(Grammar.count(a, .name, .ar, role: .object)) من \(b)"
            case .tr: return a == b ? "\(a) ismi okuduk" : "\(b) isimden \(a) tanesini okuduk"
            case .en: return a == b ? "We read \(Grammar.count(a, .name, .en))" : "We read \(a) of \(Grammar.count(b, .name, .en))"
            }
        }
        switch l {
        case .ar: return a == b ? "فهمنا \(Grammar.count(a, .name, .ar, role: .object))" : "فهمنا \(Grammar.count(a, .name, .ar, role: .object)) من \(b)"
        case .tr: return a == b ? "\(a) ismi anladık" : "\(b) isimden \(a) tanesini anladık"
        case .en: return a == b ? "We understood \(Grammar.count(a, .name, .en))" : "We understood \(a) of \(Grammar.count(b, .name, .en))"
        }
    }

    public mutating func answer(_ question: ImportQuestion.ID, _ a: ImportAnswer) {
        if let q = questions.first(where: { $0.id == question }) { members[question] = q.entries }
        answers[question] = a
        if case .reading(let how) = a {
            switch source {
            case .text(let t): reading = TextReader.read(t, family: family, spaced: how)
            case .table(let t): reading = TableReader.read(t, family: family, spaced: how)
            case .entries: break
            }
            answers = answers.filter { $0.key == question }          // ids of the entries are new
        }
        solve()
    }
    public mutating func withdraw(_ question: ImportQuestion.ID) { if answers.removeValue(forKey: question) != nil { solve() } }

    /// The names that were in each answered question.
    private var members: [String: [Int]] = [:]

    /// People who can be the answer to a question: from the tree and from the names of this import.
    public func search(_ text: String, for q: ImportQuestion, _ l: Language) -> [ImportQuestion.Choice] {
        let isFather = q.kind == .whichPerson, there = NameSearch(family).ids(text).prefix(60), titles = Lineage.distinct(Array(there), in: family, l)
        var o: [(choice: ImportQuestion.Choice, line: Int)] = there.map { (.init(id: "p\($0)", title: Text3(ar: titles[$0] ?? "", tr: titles[$0] ?? "", en: titles[$0] ?? ""), answer: isFather ? .person($0) : .childOf($0)), 0) }
        let names = NameSearch.names(text); guard let first = names.first, !first.isEmpty else { return o.map(\.choice) }
        let lines = Dictionary(reading.entries.map { ($0.id, $0.line) }, uniquingKeysWith: { a, _ in a })
        let at = Dictionary(additions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for a in additions where !q.entries.contains(a.id) && Letters.key(a.name).hasPrefix(first) {
            var line = [a.name], sexes = [a.sex], x = a
            while case .underNew(let f) = x.place, let y = at[f], line.count < 12 { line.append(y.name); sexes.append(y.sex); x = y }
            if case .under(let p) = x.place, let y = family[p] { for z in [y] + family.ancestors(of: p) { line.append(z.name); sexes.append(z.sex) } }
            guard names.count <= line.count, zip(names, line).dropFirst().allSatisfy({ Letters.key($1).hasPrefix($0) }) else { continue }
            let k = min(max(3, names.count), line.count), t = Lineage.join(Array(line.prefix(k)), sexes: Array(sexes.prefix(k)), l)
            o.append((.init(id: "e\(a.id)", title: Text3(ar: t, tr: t, en: t), answer: isFather ? .entry(a.id) : .childOfEntry(a.id)), lines[a.id] ?? 0))
            if o.count >= 100 { break }
        }
        return ImportQuestion.Choice.distinct(o, isTable: q.isTable)
    }

    // MARK: applying
    /// Adds the names. Open questions stay with the family and can be answered later (`ImportProposal(pendingOf:)`).
    /// Returns the new ids in the order of `additions`.
    @discardableResult public func apply(to e: inout FamilyEditor) throws -> [Person.ID] {
        let plan = self
        return try e.perform({ (ids: [Person.ID]) in EditNote(kind: .importNames, name: "", sex: .male, others: ids.count) }) { e in
            var made: [Int: Person.ID] = [:], ids: [Person.ID] = []
            for n in plan.additions {
                let id = e.family.nextFreeID(&e)
                let p = Person(id: id, name: n.name, sex: n.sex, passedAway: n.passedAway || n.death != nil, birth: n.birth, death: n.death, mother: n.mother, note: n.note)
                switch n.place {
                case .under(let f): guard e.family.contains(f) else { throw EditProblem.unknownPerson }; e.insert(p, under: f)
                case .underNew(let k): guard let f = made[k] else { throw EditProblem.unknownPerson }; e.insert(p, under: f)
                case .root:
                    e.write(p)
                    let old = e.family.root
                    e.with { $0.rootID = id }
                    if old == nil, e.family.founder.isEmpty { e.with { $0.founder = n.name } }
                    if var r = old { r.father = id; r.order = 0; e.write(r); e.with { f in f.founder = n.name; f.founderSpelling = nil } }
                }
                made[n.id] = id; ids.append(id)
            }
            // forefathers that were put above the old founder hang between him and the new root
            for (k, r) in plan.rootLinks { if let up = made[k], var p = e.family[r], p.father != up { p.father = up; p.order = 0; e.write(p) } }
            for u in plan.updates {
                guard var p = e.family[u.id] else { continue }
                if u.passedAway || u.death != nil { p.passedAway = true }
                p.birth = p.birth ?? u.birth; p.death = p.death ?? u.death; p.mother = p.mother ?? u.mother; if let n = u.note { p.note = Letters.noted(p.note, n) }; e.write(p)
            }
            if let n = plan.suggestedFamilyName, e.family.title.isEmpty { e.with { $0.title = n } }
            let left = plan.waiting
            e.with { f in
                // names that waited with the family and were looked through now: only those that are still open go back
                if case .entries = plan.source { let read = Set(plan.reading.entries.map(\.id)); f.pending.removeAll { read.contains($0.id) } }
                let shift = (f.pending.map(\.id).max() ?? -1) + 1
                f.pending += left.map { var x = $0; x.id += shift; x.father = x.father.map { $0 + shift }; x.grandfather = x.grandfather.map { $0 < 0 ? $0 : $0 + shift }; x.near = x.near.map { $0 + shift }; return x }
            }
            return ids
        }
    }
    /// New person (entry id) directly above the old oldest ancestor.
    private(set) var rootLinks: [Int: Person.ID] = [:]

    /// Nothing can be placed yet, but names were read: the list can be kept as it is and answered later.
    public var canKeep: Bool { if case .entries = source { return false }; return !canApply && !waiting.isEmpty }

    // MARK: finding the places
    private mutating func solve() {
        var fathers: [Int: Int] = [:], oldest: Int?
        for (q, a) in answers {
            // who the answer is about: the man himself («p…»), or the names of the question
            let about = q.hasPrefix("p") ? Int(q.dropFirst()).map { [$0] } ?? [] : members[q] ?? []
            if case .childOfEntry(let f) = a { for m in about where m != f { fathers[m] = f } } else if a == .oldest { oldest = about.first }
        }
        var s = Solver(entries: reading.entries, family: family, context: context, answers: answers, isTable: reading.isTable, peers: reading.peers, either: reading.either, headings: reading.headings, restated: reading.restated, others: reading.others, passed: { if case .entries = source { return nil }; return Set(reading.skipped.map(\.line)) }())
        s.fathers = fathers; s.oldest = oldest; s.members = members; s.meant = reading.meant; s.rank = reading.rank; s.fathersFirst = reading.fathersFirst; s.steps = reading.steps
        s.run()
        additions = s.additions; updates = s.updates; groups = s.groups; alreadyThere = s.there; known = s.known; waiting = s.waiting; leftOut = s.leftOut; rootLinks = s.rootLinks
        questions = s.questions
        // lines nobody can read for sure wait as well, together with the names of their fathers
        for u in reading.unread where answers["read"] != .leaveOut {
            var f = u.father; while let k = f, let e = reading.entries.first(where: { $0.id == k }) { if !waiting.contains(where: { $0.id == k }) { var r = e; r.isReference = true; waiting.append(r) }; f = e.father }
            waiting.append(u)
        }
        if !reading.spacedLines.isEmpty, answers["read"] == nil {
            func c(_ r: SpacedNames, _ t: Text3) -> ImportQuestion.Choice { .init(id: r.rawValue, title: t, answer: .reading(r)) }
            questions.insert(ImportQuestion(id: "read", kind: .howToRead, subject: reading.spacedExample, names: [reading.spacedExample], lines: reading.spacedLines, sharedName: "", count: reading.spacedLines.count, choices: [
                c(.lineage, Text3(ar: "اسم وأبوه وجدّه", tr: "İsim, babası, dedesi", en: "A name, the father, the grandfather")), c(.siblings, Text3(ar: "إخوة", tr: "Kardeşler", en: "Brothers and sisters")), c(.oneName, Text3(ar: "اسم واحد", tr: "Tek bir isim", en: "One name"))], allowsSearch: false, isTable: reading.isTable), at: 0)
        }
    }
}

extension Family {
    /// A free id for a new person, taken through the editor so that the counter is kept.
    func nextFreeID(_ e: inout FamilyEditor) -> Person.ID { var id = 0; e.with { id = $0.newID() }; return id }
}
extension Family {
    /// People who came out of a list and are not in the tree yet, because a question about them is open; their fathers are counted when they are missing too.
    public var waitingNames: Int { pending.filter { $0.person == nil }.count }
}
