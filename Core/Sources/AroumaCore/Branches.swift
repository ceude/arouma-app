import Foundation

/// Where a branch came from, kept with the relative's copy of it.
public struct BranchOrigin: Codable, Hashable, Sendable {
    public let share: UUID
    /// «آل وارف»
    public let title: String
    /// «عبدالله بن سعد»
    public let sender: String
    /// Remark of the sender, when he sends the branch back once more.
    public let message: String?
}

/// A branch as the owner of the tree sees it: whom he sent it to and how far it is.
public struct BranchShare: Codable, Hashable, Sendable, Identifiable {
    /// `own`: the owner filled it himself and marked it as complete.
    public enum State: String, Codable, Sendable { case own, sent, returned, approved }
    public let id: UUID
    public internal(set) var person: Person.ID
    /// The relative: «عثمان بن عمر».
    public internal(set) var to: String
    public internal(set) var state: State
    public internal(set) var date: Date
    /// The branch as it was sent; what comes back is compared with it.
    var sent: [Person]
    /// What came back and still waits for the owner.
    var returned: BranchPackage?
    /// Short word at the end of a branch sent as text, so that the answer finds its way back: "K7Q2MD".
    public var code: String {
        let s = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789"), b = withUnsafeBytes(of: id.uuid) { Array($0) }
        return String((0..<6).map { s[Int(b[$0]) & 31] })
    }
}

/// One branch as a file: only the people of this branch, nothing about the rest of the family. Private notes stay at home.
public struct BranchPackage: Codable, Hashable, Sendable {
    static let currentVersion = 1
    var kind = FamilyFile.branchKind, version = BranchPackage.currentVersion
    public let share: UUID
    public let title: String, titleSpelling: String?
    public let sender: String
    public let head: Person.ID
    /// Name of the head with his father: «عمر بن حمد».
    public let headLine: String
    public let language: Language, script: Script
    public internal(set) var people: [Person]
    /// Set when a relative sends the branch back.
    public internal(set) var returnedBy: String?
    public internal(set) var message: String?
    /// Lines of an answer as a message that could not be used, and new names whose father we only suppose.
    var unread: [String]?, doubtful: [Person.ID]?

    public var isReturn: Bool { returnedBy != nil }
    public func data() throws -> Data { try FamilyFile.encoder().encode(self) }
    /// «فرع عمر.arouma»
    public func fileName() -> String { FamilyFile.safeName(Lineage.branchName(people.first { $0.id == head }?.name ?? headLine, language)) + "." + FamilyFile.fileExtension }

    /// The branch as a small tree that the relative can work on. Opening the same file twice gives the same tree.
    public func family() -> Family {
        var f = Family(title: title, founder: headLine, language: language, script: script)
        f.id = share; f.titleSpelling = titleSpelling; f.rootID = head; f.load(people.filter { $0.id >= 0 }); f.founder = headLine
        // new names get high numbers, far from those of the owner's tree
        f.nextID = max(f.nextID, ((people.map(\.id).max() ?? 0) / 1_000_000 + 1) * 1_000_000)
        f.origin = BranchOrigin(share: share, title: title, sender: sender, message: message)
        return f
    }
}

public enum BranchProblem: Error, Equatable, Sendable {
    case unknownBranch, nothingFound, notABranch
    public func text(_ l: Language) -> String {
        switch self {
        case .unknownBranch: return Text3(ar: "هذا الفرع لم يُرسل من شجرتكم، أو أُلغي إرساله.", tr: "Bu dal sizin ağacınızdan gönderilmemiş ya da gönderimi iptal edilmiş.", en: "This branch was not sent from your tree, or it was cancelled.")[l]
        case .nothingFound: return Text3(ar: "لم نجد في الرسالة أسماء هذا الفرع.", tr: "Mesajda bu dalın isimlerini bulamadık.", en: "We did not find the names of this branch in the message.")[l]
        case .notABranch: return Text3(ar: "هذه الشجرة ليست فرعًا وصلك من قريب.", tr: "Bu ağaç, bir akrabanızdan gelen bir dal değil.", en: "This tree is not a branch that a relative sent to you.")[l]
        }
    }
}

extension Family {
    /// The relative's side: the branch ready to be sent back. `by`: how he signs.
    public func returnBranch(by: String, message: String? = nil) throws -> BranchPackage {
        guard let o = origin, let r = rootID else { throw BranchProblem.notABranch }
        return BranchPackage(share: o.share, title: o.title, titleSpelling: titleSpelling, sender: o.sender, head: r, headLine: founder, language: language, script: script, people: BranchPackage.cleaned(branch(r)), returnedBy: Letters.clean(by), message: message)
    }
    /// The state of a branch, nil: never sent.
    public func share(of person: Person.ID) -> BranchShare? { branches.last { $0.person == person } }
    /// The share a pasted answer belongs to: its code stands in the text.
    public func share(inText t: String) -> BranchShare? { let w = Set(t.uppercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.map(String.init)); return branches.last { w.contains($0.code) } }
}

extension Family {
    /// The one whose children are the main branches: the first from the top with more than one child. «سالم ← راشد ← حمد، زيد»: راشد.
    public var branchTop: Person.ID? {
        var t = rootID; while let r = t, childIDs(of: r).count == 1 { t = childIDs(of: r)[0] }
        return t.map { childIDs(of: $0).isEmpty } ?? true ? rootID : t
    }
}

extension BranchPackage {
    static func cleaned(_ p: [Person]) -> [Person] { p.map { var q = $0; q.note = ""; return q } }
}

// MARK: - the owner's side
extension FamilyEditor {
    /// Makes the file for a relative and remembers what was sent.
    public mutating func sendBranch(_ id: Person.ID, to relative: String, now: Date = Date()) throws -> BranchPackage {
        guard let p = family[id] else { throw EditProblem.unknownPerson }
        var people = BranchPackage.cleaned(family.branch(id)); people[0].father = nil
        let old = family.share(of: id).flatMap { $0.state == .sent ? $0.id : nil }
        let s = BranchShare(id: old ?? UUID(), person: id, to: Letters.clean(relative), state: .sent, date: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)), sent: people, returned: nil)
        setBranches(family.branches.filter { $0.person != id } + [s])
        let me = family.me.map { Lineage.text($0, in: family, family.language, names: 2) } ?? ""
        return BranchPackage(share: s.id, title: family.title, titleSpelling: family.titleSpelling, sender: me, head: id, headLine: id == family.rootID ? family.founder : Lineage.text(p.id, in: family, family.language, names: 2), language: family.language, script: family.script, people: people)
    }
    /// The owner fills this branch himself and says it is complete (or takes that back).
    public mutating func markOwnBranch(_ id: Person.ID, complete: Bool = true, now: Date = Date()) {
        var b = family.branches.filter { $0.person != id }
        if complete { b.append(BranchShare(id: UUID(), person: id, to: "", state: .own, date: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)), sent: [], returned: nil)) }
        setBranches(b)
    }
    public mutating func cancelBranch(_ share: UUID) { setBranches(family.branches.filter { $0.id != share }) }
    /// Takes in the file a relative sent back. It waits as "returned" until the owner has looked at it.
    @discardableResult public mutating func receive(_ p: BranchPackage, now: Date = Date()) throws -> BranchShare {
        guard let i = family.branches.firstIndex(where: { $0.id == p.share }) else { throw BranchProblem.unknownBranch }
        var b = family.branches; b[i].state = .returned; b[i].returned = p; b[i].date = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)); if let w = p.returnedBy, !w.isEmpty { b[i].to = w }
        setBranches(b); return b[i]
    }
    /// Takes in the corrected list a relative sent back as a message.
    @discardableResult public mutating func receive(text: String, for share: UUID? = nil, now: Date = Date()) throws -> BranchShare {
        guard let s = share.flatMap({ id in family.branches.first { $0.id == id } }) ?? family.share(inText: text), let head = s.sent.first else { throw BranchProblem.unknownBranch }
        let a = try BranchText.read(text, sent: s.sent, family: family, code: s.code)
        return try receive(BranchPackage(share: s.id, title: family.title, titleSpelling: nil, sender: "", head: head.id, headLine: head.name, language: family.language, script: family.script, people: a.people, returnedBy: s.to, unread: a.unread.isEmpty ? nil : a.unread, doubtful: a.doubtful.isEmpty ? nil : a.doubtful), now: now)
    }
    /// «أعده إليه بملاحظة»: the same branch once more, as the relative left it, with a remark.
    public mutating func sendBack(_ share: UUID, message: String, now: Date = Date()) throws -> BranchPackage {
        guard let i = family.branches.firstIndex(where: { $0.id == share }), var p = family.branches[i].returned else { throw BranchProblem.unknownBranch }
        var b = family.branches; b[i].state = .sent; b[i].returned = nil; b[i].date = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)); setBranches(b)
        p.returnedBy = nil; p.message = message; p.unread = nil; p.doubtful = nil; return p
    }
}

// MARK: - comparing
/// What a relative changed in his branch, line by line. The tree changes only in `apply`.
public struct BranchReview: Sendable {
    public enum Kind: String, Sendable { case new, changed, moved, removed, order
        public var title: Text3 {
            switch self {
            case .new: return Text3(ar: "جديد", tr: "Yeni", en: "New")
            case .changed, .order: return Text3(ar: "مُعدّل", tr: "Düzeldi", en: "Changed")
            case .moved: return Text3(ar: "منقول", tr: "Taşındı", en: "Moved")
            case .removed: return Text3(ar: "محذوف", tr: "Silindi", en: "Removed")
            }
        }
    }
    public struct Change: Identifiable, Hashable, Sendable {
        public let id: String
        public let kind: Kind
        /// «علي بن عثمان»
        public let title: String
        /// «وله ابنان: حسام وعثمان», «صار: رحمه الله», «كان مكتوبًا مرتين»
        public let detail: Text3
        /// The owner changed the same thing in the meantime.
        public let conflict: Text3?
        /// How many names this line stands for.
        public let names: Int
        let person: Person.ID
    }
    public let share: BranchShare
    public let changes: [Change]
    /// Lines of his answer that were not used, as he wrote them. The page shows them: «أسطر لم نضفها».
    public var unread: [String] { share.returned?.unread ?? [] }
    /// Lines the owner agrees with. At first all, except removals from a text answer (a line may simply have been cut off) and names without a number.
    public var accepted: Set<String>
    private let back: [Person.ID: Person], order: [Person], kids: [Person.ID: [Person.ID]]

    public init(_ share: BranchShare, in family: Family, careful: Bool = false) throws {
        guard let r = share.returned, r.people.contains(where: { $0.id == r.head }), share.person == r.head || share.sent.first?.id == r.head else { throw BranchProblem.nothingFound }
        self.share = share
        let l = family.language, sent = Dictionary(share.sent.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        // the returned people as a clean tree; a damaged link must not lead to a ring
        let t = r.family(); let list = t.allPeople, now = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        back = now; order = list; kids = Dictionary(uniqueKeysWithValues: list.map { ($0.id, t.childIDs(of: $0.id)) })
        func line(_ id: Person.ID) -> String { let f = now[id]?.father ?? family[id]?.father; let p = now[id] ?? sent[id]!; let q = f.flatMap { now[$0] ?? family[$0] }; return q == nil ? p.name : Lineage.join([p.name, q!.name], sexes: [p.sex, q!.sex], l) }
        func known(_ id: Person.ID) -> Bool { sent[id] != nil }
        var o: [Change] = []; let doubtful = Set(r.doubtful ?? [])

        // new names, together with everybody new below them
        for p in list where !known(p.id) && p.father.map(known) ?? false {
            var n = 0, s = [p.id]; while let i = s.popLast() { n += 1; s += (kids[i] ?? []).filter { !known($0) } }
            let c = t.children(of: p.id), same = family.children(of: p.father!).contains { sent[$0.id] == nil && Letters.key($0.name) == Letters.key(p.name) && $0.sex == p.sex }
            let gone = !family.contains(p.father!), open = doubtful.contains(p.id)
            o.append(Change(id: "n\(p.id)", kind: .new, title: line(p.id), detail: BranchReview.childrenText(c, of: p), conflict: gone ? Text3(ar: "الأب لم يعد في شجرتك", tr: "Babası artık ağacınızda yok", en: "The father is no longer in your tree") : same ? Text3(ar: "أضفته أنت أيضًا، فيُجمعان في اسم واحد", tr: "Siz de eklemişsiniz, tek isimde birleşir", en: "You added this name too; both become one") : open ? Text3(ar: "كُتب بلا رقم، فتأكد من \(p.sex == .female ? "أبيها" : "أبيه")", tr: "Numarasız yazılmış, babasını kontrol edin", en: "Written without a number; check the father") : nil, names: n, person: p.id))
        }
        // corrected and moved names
        for p in list { guard let s = sent[p.id], let mine = family[p.id] else { continue }
            let d = BranchReview.differences(s, p).filter { !$0.done(mine) }
            if !d.isEmpty {
                let clash = d.contains { $0.changedMeanwhile(s, mine) }
                o.append(Change(id: "c\(p.id)", kind: .changed, title: line(p.id), detail: BranchReview.join(d.map(\.text)), conflict: clash ? Text3(ar: "وغيّرته أنت أيضًا: \(mine.name)", tr: "Siz de değiştirmişsiniz: \(mine.name)", en: "You changed it too: \(mine.name)") : nil, names: 1, person: p.id))
            }
            if p.id != r.head, let f = p.father, f != s.father, mine.father != f {
                let from = s.father.flatMap { sent[$0]?.name } ?? "", to = now[f]?.name ?? ""
                let n = t.branchCount(p.id)
                o.append(Change(id: "m\(p.id)", kind: .moved, title: line(p.id), detail: Text3(ar: "\(p.sex == .male ? "أبوه" : "أبوها") الآن \(to) بدل \(from)", tr: "Babası \(from) yerine \(to)", en: "Father is now \(to) instead of \(from)"), conflict: mine.father != s.father ? Text3(ar: "ونقلته أنت أيضًا", tr: "Siz de taşımışsınız", en: "You moved this name too") : nil, names: n, person: p.id))
            }
        }
        // removed names; whoever stood below a removed one belongs to his line
        for s in share.sent where now[s.id] == nil && family.contains(s.id) {
            if let f = s.father, now[f] == nil, sent[f] != nil, family.contains(f) { continue }
            var below = -1, st = [s.id]; let sentKids = Dictionary(grouping: share.sent.filter { $0.father != nil }) { $0.father! }
            while let i = st.popLast() { below += 1; st += (sentKids[i] ?? []).map(\.id).filter { now[$0] == nil } }
            let k = Letters.key(s.name), twice = share.sent.contains { $0.id != s.id && Letters.key($0.name) == k && $0.father != nil && (now[$0.id]?.father == s.father || Letters.key(sent[$0.father!]?.name ?? "") == Letters.key(s.father.flatMap { sent[$0]?.name } ?? "-")) && now[$0.id] != nil }
            let own = family.branch(s.id).filter { sent[$0.id] == nil }.count
            o.append(Change(id: "r\(s.id)", kind: .removed, title: s.father.flatMap { sent[$0] ?? family[$0] }.map { Lineage.join([s.name, $0.name], sexes: [s.sex, $0.sex], l) } ?? s.name,
                            detail: twice ? Text3(ar: "كان مكتوبًا مرتين", tr: "İki kez yazılmıştı", en: "Was written twice") : below > 0 ? Text3(ar: "ومعه \(Grammar.count(below, .name, .ar))", tr: "Altındaki \(below) isimle birlikte", en: "Together with \(Grammar.count(below, .name, .en)) below") : Text3(ar: "", tr: "", en: ""),
                            conflict: own > 0 ? Text3(ar: "أضفت تحته \(Grammar.count(own, .name, .ar, role: .object))، وما أضفته يبقى", tr: "Altına \(own) isim eklemişsiniz, eklediğiniz kalır", en: "You added \(Grammar.count(own, .name, .en)) below; what you added stays") : nil, names: below + 1, person: s.id))
        }
        // order of brothers and sisters
        for p in list where known(p.id) && family.contains(p.id) {
            let was = share.sent.filter { $0.father == p.id }.sorted { ($0.order, $0.id) < ($1.order, $1.id) }.map(\.id).filter { now[$0]?.father == p.id }, isNow = (kids[p.id] ?? []).filter(Set(was).contains)
            if was != isNow, family.childIDs(of: p.id).filter(Set(was).contains) != isNow { o.append(Change(id: "o\(p.id)", kind: .order, title: line(p.id), detail: Text3(ar: "تغيّر ترتيب \(p.sex == .male ? "أبنائه" : "أبنائها")", tr: "Çocuklarının sırası değişti", en: "The order of the children changed"), conflict: nil, names: 1, person: p.id)) }
        }
        changes = o
        accepted = Set(o.filter { !($0.kind == .removed && careful) && !($0.kind == .new && doubtful.contains($0.person)) && !($0.conflict != nil && $0.kind == .new && !family.contains(now[$0.person]?.father ?? -1)) }.map(\.id))
    }

    // MARK: differences of one person
    private struct Difference { let text: Text3; let apply: @Sendable (inout Person) -> Void; let value: @Sendable (Person) -> AnyHashable; let wanted: AnyHashable
        func done(_ p: Person) -> Bool { value(p) == wanted }
        func changedMeanwhile(_ sent: Person, _ mine: Person) -> Bool { value(sent) != value(mine) }
        init<T: Hashable & Sendable>(_ t: Text3, _ k: WritableKeyPath<Person, T> & Sendable, _ v: T) { text = t; apply = { $0[keyPath: k] = v }; value = { AnyHashable($0[keyPath: k]) }; wanted = AnyHashable(v) }
    }
    private static func differences(_ a: Person, _ b: Person) -> [Difference] {
        var d: [Difference] = []
        if a.name != b.name { d.append(Difference(Text3(ar: "كان: \(a.name)", tr: "Önceki: \(a.name)", en: "Was: \(a.name)"), \.name, b.name)) }
        if a.spelling != b.spelling, let s = b.spelling { d.append(Difference(Text3(ar: "يُكتب: \(s)", tr: "Arapça yazılışı: \(s)", en: "Arabic spelling: \(s)"), \.spelling, s)) }
        if a.sex != b.sex { d.append(Difference(b.sex == .female ? Text3(ar: "صُحّح إلى ابنة", tr: "Kız olarak düzeltildi", en: "Corrected to daughter") : Text3(ar: "صُحّح إلى ابن", tr: "Erkek olarak düzeltildi", en: "Corrected to son"), \.sex, b.sex)) }
        if a.passedAway != b.passedAway { d.append(Difference(b.passedAway ? (b.sex == .male ? Text3(ar: "صار: رحمه الله", tr: "Rahmetli olarak işaretledi", en: "Marked as passed away") : Text3(ar: "صارت: رحمها الله", tr: "Rahmetli olarak işaretledi", en: "Marked as passed away")) : Text3(ar: "على قيد الحياة", tr: "Hayatta", en: "Living"), \.passedAway, b.passedAway)) }
        if a.birth != b.birth { d.append(Difference(b.birth.map { Text3(ar: "الميلاد: \($0.text(.ar))", tr: "Doğum: \($0.text(.tr))", en: "Born: \($0.text(.en))") } ?? Text3(ar: "حُذف تاريخ الميلاد", tr: "Doğum tarihi silindi", en: "Date of birth removed"), \.birth, b.birth)) }
        if a.death != b.death { d.append(Difference(b.death.map { Text3(ar: "الوفاة: \($0.text(.ar))", tr: "Vefat: \($0.text(.tr))", en: "Died: \($0.text(.en))") } ?? Text3(ar: "حُذف تاريخ الوفاة", tr: "Vefat tarihi silindi", en: "Date of death removed"), \.death, b.death)) }
        if a.mother != b.mother { d.append(Difference(b.mother.map { Text3(ar: "الأم: \($0)", tr: "Annesi: \($0)", en: "Mother: \($0)") } ?? Text3(ar: "حُذف اسم الأم", tr: "Annesinin ismi silindi", en: "Mother’s name removed"), \.mother, b.mother)) }
        return d
    }
    private static func join(_ t: [Text3]) -> Text3 { Text3(ar: t.map(\.ar).joined(separator: "، "), tr: t.map(\.tr).joined(separator: ", "), en: t.map(\.en).joined(separator: ", ")) }
    /// «وله ابنان: حسام وعثمان», «وله 6 أبناء»
    static func childrenText(_ c: [Person], of p: Person) -> Text3 {
        guard !c.isEmpty else { return Text3(ar: "", tr: "", en: "") }
        let sons = c.filter { $0.sex == .male }.count, girls = c.count - sons, names = c.map(\.name), few = c.count <= 3
        func t(_ l: Language) -> String { few ? (c.count == 1 ? " " : ": ") + Grammar.list(names, l) : "" }
        let ar = (p.sex == .male ? "وله " : "ولها ") + (few && c.count == 1 ? (girls == 1 ? "ابنة:" : "ابن:") : Grammar.children(sons: sons, daughters: girls, .ar)) + t(.ar)
        let tr = few ? "\(c.count) çocuğu: " + names.joined(separator: ", ") : "\(c.count) çocuğu var"
        return Text3(ar: ar, tr: tr, en: Grammar.children(sons: sons, daughters: girls, .en) + (few ? ": " + Grammar.list(names, .en) : ""))
    }

    // MARK: summary
    private func total(_ k: [Kind]) -> Int { changes.filter { k.contains($0.kind) }.reduce(0) { $0 + ($1.kind == .new || $1.kind == .removed ? $1.names : 1) } }
    public var added: Int { total([.new]) }
    public var corrected: Int { Set(changes.filter { [.changed, .moved, .order].contains($0.kind) }.map(\.person)).count }
    public var removed: Int { total([.removed]) }
    /// First line: «أضاف عثمان 14 اسمًا»; second line: «وعدّل 3 أسماء، وحذف اسمًا واحدًا.» (may be empty).
    public func summary(_ l: Language) -> (first: String, second: String) {
        let who = Lineage.firstName(of: share.to), she = Grammar.isWoman(who)
        var parts: [String] = []
        for (n, ar, tr, en) in [(added, "أضاف", "ekledi", "added"), (corrected, "عدّل", "düzeltti", "corrected"), (removed, "حذف", "sildi", "removed")] where n > 0 {
            switch l {
            case .ar: parts.append("\(ar)\(she ? "ت" : "") \(Grammar.count(n, .name, .ar, role: .object))")
            case .tr: parts.append(ar == "أضاف" ? "\(n == 1 ? "bir" : String(n)) isim \(tr)" : "\(n == 1 ? "bir" : String(n)) ismi \(tr)")
            case .en: parts.append("\(en) \(Grammar.count(n, .name, .en))")
            }
        }
        // never «changed nothing» when he wrote something we did not understand
        let more = unread.count == 1 ? Text3(ar: "في الرد سطر لم نضفه", tr: "Cevapta eklenmeyen bir satır var", en: "The answer has a line we did not add")[l] : Text3(ar: "في الرد أسطر لم نضفها", tr: "Cevapta eklenmeyen satırlar var", en: "The answer has lines we did not add")[l]
        if parts.isEmpty, !unread.isEmpty { return (more, Text3(ar: unread.count == 1 ? "اقرأه وأضف ما فيه بنفسك." : "اقرأها وأضف ما فيها بنفسك.", tr: "Okuyup kendiniz ekleyin.", en: "Read it and add what it says yourself.")[l]) }
        let end = unread.isEmpty ? "" : (l == .ar ? "و" : "") + more + "."
        guard !parts.isEmpty else { return (Text3(ar: who.isEmpty ? "لا تغيير في هذا الفرع" : "\(she ? "لم تغيّر" : "لم يغيّر") \(who) شيئًا", tr: who.isEmpty ? "Bu dalda değişiklik yok" : "\(who) bir şey değiştirmedi", en: who.isEmpty ? "Nothing changed in this branch" : "\(who) changed nothing")[l], "") }
        func up(_ s: String) -> String { Grammar.sentence(s, l) }
        func second(_ s: String) -> String { [s, end].filter { !$0.isEmpty }.joined(separator: " ") }
        let rest = Array(parts.dropFirst())
        switch l {
        case .ar:
            let first = who.isEmpty ? parts[0] : { let w = parts[0].split(separator: " ", maxSplits: 1); return "\(w[0]) \(who) \(w[1])" }()
            return (first, second(rest.isEmpty ? "" : rest.map { "و" + $0 }.joined(separator: "، ") + "."))
        case .tr: return (who.isEmpty ? up(parts[0]) : "\(who) \(parts[0])", second(rest.isEmpty ? "" : up(rest.joined(separator: ", ")) + "."))
        case .en: return (who.isEmpty ? up(parts[0]) : "\(who) \(parts[0])", second(rest.isEmpty ? "" : up(rest.joined(separator: ", ")) + "."))
        }
    }

    // MARK: agreeing
    /// Brings the accepted lines into the tree in one step that can be undone, and marks the branch as approved. Gives back the lines that could not be applied.
    @discardableResult public func apply(to e: inout FamilyEditor, now: Date = Date()) throws -> [Change] {
        let me = self, head = back[share.sent.first?.id ?? share.person]?.name ?? ""
        return try e.perform({ (_: [Change]) in EditNote(kind: .branch, name: head, sex: .male, others: me.changes.filter { me.accepted.contains($0.id) }.count) }) { e in
            var left: [Change] = [], made: [Person.ID: Person.ID] = [:]
            let yes = me.changes.filter { me.accepted.contains($0.id) }, sent = Dictionary(me.share.sent.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            func place(_ id: Person.ID) -> Person.ID? { made[id] ?? (sent[id] != nil && e.family.contains(id) ? id : nil) }
            for c in yes where c.kind == .new {
                guard let f = me.back[c.person]?.father, place(f) != nil else { left.append(c); continue }
                var work = [c.person], i = 0
                while i < work.count {
                    let p = me.back[work[i]]!; i += 1
                    guard let up = p.father.flatMap(place) else { continue }
                    if var q = e.family.children(of: up).first(where: { sent[$0.id] == nil && !made.values.contains($0.id) && Letters.key($0.name) == Letters.key(p.name) && $0.sex == p.sex }) {
                        q.passedAway = q.passedAway || p.passedAway; q.birth = q.birth ?? p.birth; q.death = q.death ?? p.death; q.mother = q.mother ?? p.mother; q.spelling = q.spelling ?? p.spelling; e.write(q); made[p.id] = q.id
                    } else {
                        let id = e.family.nextFreeID(&e)
                        e.insert(Person(id: id, name: p.name, spelling: p.spelling, sex: p.sex, passedAway: p.passedAway, birth: p.birth, death: p.death, mother: p.mother), under: up); made[p.id] = id
                    }
                    work += (me.kids[p.id] ?? []).filter { sent[$0] == nil }
                }
            }
            for c in yes where c.kind == .changed {
                guard var mine = e.family[c.person], let s = sent[c.person], let p = me.back[c.person] else { left.append(c); continue }
                for d in BranchReview.differences(s, p) { d.apply(&mine) }
                e.write(mine)
                if c.person == e.family.rootID, mine.name != s.name { e.with { $0.founder = $0.founder.hasPrefix(s.name) ? mine.name + $0.founder.dropFirst(s.name.count) : $0.founder } }
            }
            for c in yes where c.kind == .moved {
                guard let mine = e.family[c.person], let to = me.back[c.person]?.father.flatMap(place), to != c.person, !e.family.isAncestor(c.person, of: to) else { left.append(c); continue }
                e.insert(mine, under: to)
            }
            for c in yes where c.kind == .removed {
                // only names the relative really had and removed; what the owner added below moves up to the next one who stays
                var gone: [Person.ID] = [], s = [c.person]
                while let i = s.popLast() { guard sent[i] != nil, me.back[i] == nil, e.family.contains(i) else { continue }; gone.append(i); s += e.family.childIDs(of: i) }
                guard let up = e.family[c.person]?.father else { left.append(c); continue }
                for g in gone { for k in e.family.children(of: g) where !gone.contains(k.id) { e.insert(k, under: up) } }
                for g in gone.reversed() { e.erase(g) }
            }
            // the relative knows the order of the brothers
            for c in yes where c.kind == .order || c.kind == .new || c.kind == .moved {
                guard let f = c.kind == .order ? c.person : me.back[c.person]?.father, let here = place(f), let wanted = me.kids[f] else { continue }
                let have = e.family.childIDs(of: here), list = wanted.compactMap(place).filter(Set(have).contains)
                var pos = 0; let named = Set(list)
                e.renumber(have.map { x in if named.contains(x) { pos += 1; return list[pos - 1] }; return x })
            }
            if let m = e.family.me, !e.family.contains(m) { e.with { $0.me = nil } }
            var b = e.family.branches
            if let i = b.firstIndex(where: { $0.id == me.share.id }) { b[i].state = .approved; b[i].returned = nil; b[i].sent = []; b[i].date = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)) }
            e.with { f in f.branches = b.filter { f.contains($0.person) } }
            return left
        }
    }
}

// MARK: - the page "Send a branch"
/// One line of the page: a son of the oldest ancestor, who looks after his branch, and how far it is.
public struct BranchRow: Identifiable, Hashable, Sendable {
    public let id: Person.ID
    /// «فرع ناصر»
    public let title: String
    /// «78 اسمًا», «لم يبدأ»
    public let size: String
    /// «أنت», «جابر بن علي», «لم يُرسل بعد»
    public let who: String
    /// «مكتمل», «اعتُمد», «وصل، راجعه», «أُرسل، ذكّره», empty
    public let status: String
    /// 0 to 3 of the small bar.
    public let steps: Int
    public let share: BranchShare?

    public static func all(_ f: Family, _ l: Language) -> [BranchRow] {
        guard let r = f.branchTop else { return [] }
        let main = f.children(of: r).filter { $0.sex == .male || !f.childIDs(of: $0.id).isEmpty }, ids = Set(main.map(\.id))
        // a branch that is on its way stays in the list, wherever it hangs
        return (main + f.branches.compactMap { ids.contains($0.person) ? nil : f[$0.person] }).map { p in
            let n = f.branchCount(p.id), s = f.share(of: p.id)
            let to = s.map { Letters.clean($0.to) }.flatMap { $0.isEmpty ? nil : $0 } ?? Text3(ar: "أُرسل دون اسم", tr: "İsim yazılmadı", en: "Sent, no name given")[l]
            let w: (String, String, Int)
            switch s?.state {
            case .own?: w = (Text3(ar: "أنت", tr: "Siz", en: "You")[l], Text3(ar: "مكتمل", tr: "Tamam", en: "Complete")[l], 3)
            case .approved?: w = (to, Text3(ar: "اعتُمد", tr: "Onaylandı", en: "Approved")[l], 3)
            case .returned?: w = (to, Text3(ar: "وصل، راجعه", tr: "Geldi, inceleyin", en: "Arrived, look at it")[l], 2)
            case .sent?: w = (to, Text3(ar: "أُرسل، ذكّره", tr: "Gönderildi, hatırlatın", en: "Sent, remind them")[l], 1)
            case nil: w = (Text3(ar: "لم يُرسل بعد", tr: "Henüz gönderilmedi", en: "Not sent yet")[l], "", 0)
            }
            return BranchRow(id: p.id, title: Lineage.branchName(p.name, l), size: n == 1 ? Text3(ar: "لم يبدأ", tr: "Başlamadı", en: "Not started")[l] : Grammar.count(n, .name, l), who: w.0, status: w.1, steps: w.2, share: s)
        }
    }
}
