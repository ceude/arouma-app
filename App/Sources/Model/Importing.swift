import AroumaCore
import Foundation
import Observation

/// A list that is being read: pasted text, a table, or names that were left waiting earlier.
@MainActor @Observable final class Importing {
    enum Source: Equatable { case text, file(String), pending }
    let source: Source
    /// Names without a father of their own go below this person.
    let context: Person.ID?
    private(set) var proposal: ImportProposal
    private(set) var text = ""
    @ObservationIgnored private var family: Family
    @ObservationIgnored private var reading: Task<Void, Never>?
    /// The text behind `proposal`, and the questions that were answered so far.
    @ObservationIgnored private var read = ""
    @ObservationIgnored private var asked: [ImportQuestion.ID: ImportQuestion] = [:]

    init(_ p: ImportProposal, fileName: String) { proposal = p; source = .file(fileName); context = p.context; family = p.family }
    init(textInto f: Family, childrenOf id: Person.ID?) { proposal = ImportProposal(text: "", into: f, childrenOf: id); source = .text; context = id; family = f }
    init(pendingOf f: Family) { proposal = ImportProposal(pendingOf: f); source = .pending; context = nil; family = f }

    /// Reads the text again a moment after the last key, away from the screen.
    func type(_ t: String) {
        text = t; reading?.cancel()
        let f = family, c = context
        reading = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000); guard !Task.isCancelled, let self, self.read != t else { return }
            let old = self.proposal, asked = self.asked, grown = t.hasPrefix(self.read)
            let p = await Task.detached(priority: .userInitiated) { Importing.keep(old.answers, asked, in: ImportProposal(text: t, into: f, childrenOf: c), grown: grown) }.value
            // an answer that was given in the meantime is not thrown away either
            guard !Task.isCancelled, self.text == t else { return }
            self.proposal = self.proposal.answers == old.answers ? p : Importing.keep(self.proposal.answers, self.asked, in: p, grown: grown); self.read = t
        }
    }
    /// At once, for pasted text and for tests.
    func set(_ t: String) { reading?.cancel(); text = t; proposal = Importing.keep(proposal.answers, asked, in: ImportProposal(text: t, into: family, childrenOf: context), grown: t.hasPrefix(read)); read = t }

    var questions: [ImportQuestion] { proposal.questions }
    func question(_ id: String) -> ImportQuestion? { proposal.questions.first { $0.id == id } }
    func answer(_ q: ImportQuestion.ID, _ a: ImportAnswer) { if let x = question(q) { asked[q] = x }; given.removeAll { $0 == q }; given.append(q); again = nil; proposal.answer(q, a) }
    func withdraw(_ q: ImportQuestion.ID) { given.removeAll { $0 == q }; proposal.withdraw(q) }
    var canAdd: Bool { proposal.canApply }
    /// Only open questions so far: the list is not thrown away when nobody can answer them now.
    var canKeep: Bool { proposal.canKeep }

    /// The answers in the order they were given, for "change the answer".
    private var given: [ImportQuestion.ID] = []
    var canTakeBack: Bool { given.contains { proposal.answers[$0] != nil } }
    func takeBack() { if let q = given.last(where: { proposal.answers[$0] != nil }) { withdraw(q); again = q } }
    /// Questions that were put off, the earliest first. The page of pasted text shows one question after the other, and a hard one must not block the easy ones.
    private var later: [ImportQuestion.ID] = []
    /// The question whose answer was just taken back: it stands on the page again.
    private var again: ImportQuestion.ID?
    var current: ImportQuestion? { again.flatMap { question($0) } ?? questions.first { !later.contains($0.id) } ?? later.lazy.compactMap { self.question($0) }.first }
    func putOff(_ q: ImportQuestion.ID) { again = nil; later.removeAll { $0 == q }; later.append(q) }

    /// Puts everything that is clear into the tree; the rest waits in the family for an answer.
    func apply(in app: AppModel) -> Bool {
        reading?.cancel()
        // typed after the last reading, or the tree was changed since
        if source == .text, text != read || app.family.map({ $0 != family }) == true { if let f = app.family { family = f }; set(text) }
        let p = proposal, before = app.family?.waitingNames ?? 0, kept = p.canKeep
        guard app.edit(announce: true, { try p.apply(to: &$0) }) != nil else { return false }
        // what waits is said together with what was added: «أُضيف اسمان · 3 أسماء تنتظر جوابك»
        if let n = app.family?.waitingNames, n > before { app.say([kept ? nil : app.notice?.text, T.pendingNames(n, app.language)].compactMap { $0 }.joined(separator: " · "), undo: true) }
        return true
    }
    /// Gives the answers to a new reading of the text. The names are numbered line by line, so an answer counts only where the same question about the same names comes up again;
    /// `grown`: the text only became longer, so that the numbers of the earlier names are still right. How a line is to be read comes first, it brings up the other questions.
    nonisolated private static func keep(_ answers: [ImportQuestion.ID: ImportAnswer], _ asked: [ImportQuestion.ID: ImportQuestion], in n: ImportProposal, grown: Bool) -> ImportProposal {
        var n = n, open = answers.filter { x in switch x.value { case .entry, .childOfEntry: return grown; default: return true } }
        while let q = n.questions.first(where: { q in guard open[q.id] != nil, let was = asked[q.id] else { return false }; return was.kind == q.kind && was.subject == q.subject && was.names == q.names }) { n.answer(q.id, open.removeValue(forKey: q.id)!) }
        return n
    }
}

/// Entering names one after the other below one father.
@MainActor @Observable final class Adding {
    let father: Person.ID
    var text = ""
    /// What was pressed for the name in the field: son or daughter. Until then a name that only women or only men carry moves the switch by itself.
    var chosenSex: Sex?
    /// What was pressed last. Whoever enters his daughters presses once and not after every name.
    private var lastSex = Sex.male
    var sex: Sex {
        get { if let c = chosenSex { return c }; let n = names; for s in [Sex.female, .male] where !n.isEmpty && n.allSatisfy({ $0.sex == s }) { return s }; return lastSex }
        set { chosenSex = newValue; lastSex = newValue }
    }
    var late = false
    @ObservationIgnored private unowned let app: AppModel
    init(_ app: AppModel, father: Person.ID) { self.app = app; self.father = father }

    var children: [Person] { app.family?.children(of: father) ?? [] }
    /// The very first names of a new tree.
    var isFirst: Bool { (app.family?.count ?? 0) <= 1 }
    /// The names as they were understood: «عبدالله وفهد» are two, «هيا بنت محمد» is هيا, a daughter.
    var names: [TypedName] { app.family.map { TypedNames.read(text, below: father, in: $0) } ?? [] }
    /// «سعد راشد ناصر»: perhaps three brothers.
    var apart: [String]? { app.family.flatMap { TypedNames.apart(text, below: father, in: $0) } }
    func setApart() { if let a = apart { text = a.joined(separator: Letters.hasArabic(text) ? "، " : ", ") } }
    var canAdd: Bool { Letters.clean(text).contains(where: \.isLetter) }

    /// `leaving`: the page is closed with a name in the field. It is kept, and a line says so.
    @discardableResult func add(leaving: Bool = false) -> Bool {
        guard canAdd, let f = app.family, f.contains(father) else { return false }
        if let s = TypedNames.sentence(text, below: father, in: f) { return take(s, f, leaving) }
        let n = names; guard !n.isEmpty else { return false }
        let ok = add(n, chosenSex, announce: leaving); if ok { text = ""; late = false; chosenSex = nil }
        return ok
    }
    /// More than names was typed: «خالد وعياله سالم وسعد», "çocuğu yok", «زوجته نورة».
    private func take(_ s: TypedSentence, _ f: Family, _ leaving: Bool) -> Bool {
        let l = app.language
        switch s {
        case .childless: text = ""; if f.childIDs(of: father).isEmpty, father != f.rootID { setNoChildren() }; return true
        case .unknown: text = ""; app.say(T.leaveEmpty[l]); return true
        case .wife: if leaving { app.say(T.wivesNotHere[l]) } else { app.alert = .message(T.wivesNotHere[l]) }; return false
        case .people(let p):
            // what has to be asked is asked on the page of pasted lists; the text goes along
            if !p.questions.isEmpty, !leaving { app.pasted = (f.id, father, text); text = ""; app.go(.paste(father)); return false }
            let m = Importing(textInto: f, childrenOf: father), old = Set(f.childIDs(of: father)); m.set(text); guard m.apply(in: app) else { return false }
            let own = (app.family?.childIDs(of: father) ?? []).filter { !old.contains($0) }, sex = chosenSex, late = late
            if own.count == 1, sex != nil || late, let n = app.notice?.text { app.edit { e in try e.change(own[0]) { if let sex { $0.sex = sex }; if late { $0.passedAway = true } } }; app.say(n, undo: true) }
            text = ""; self.late = false; chosenSex = nil; return true
        }
    }
    /// Names that were spoken. `sex`: said on the sheet; a name that only women or only men carry goes before it.
    @discardableResult func add(_ spoken: [String], _ sex: Sex = .male) -> Bool { guard let g = app.family else { return false }; lastSex = sex; return add(spoken.flatMap { TypedNames.read($0, below: father, in: g) }, nil, announce: false) }
    private func add(_ names: [TypedName], _ s: Sex?, announce: Bool) -> Bool {
        let l = late, f = father, other = lastSex
        if let n = names.first(where: { $0.foreign != nil }), let p = app.family?[f] { app.alert = .message(T.foreignChild(n.name, p.name, app.language)); return false }
        let done: Void? = app.edit(announce: announce) { e in var t = e; for n in names { try t.add(n, sex: s ?? n.sex ?? other, passedAway: l, to: n.below ?? f) }; e = t }
        if done != nil, !announce, let n = names.last(where: { $0.below != nil }), let b = n.below.flatMap({ app.family?[$0] }) { app.say(T.addedBelow(n.name, b.name, app.language), undo: true) }
        return done != nil
    }
    func moved(from: IndexSet, to: Int) {
        var ids = children.map(\.id); let moving = from.map { ids[$0] }
        let at = to - from.filter { $0 < to }.count
        for i in from.sorted(by: >) { ids.remove(at: i) }
        ids.insert(contentsOf: moving, at: at)
        app.edit { try $0.reorder(childrenOf: self.father, ids) }
    }
    func shift(_ id: Person.ID, by d: Int) {
        guard let i = children.firstIndex(where: { $0.id == id }), children.indices.contains(i + d) else { return }
        app.edit { try $0.reorder(id, to: i + d) }
    }
    /// Whose children come next, brother by brother.
    var next: Person? { app.family.flatMap { NameList.next(after: father, in: $0, app: app.language) } }
    /// «ليس له أبناء»: he is not asked about again.
    func setNoChildren() { let f = father; app.edit { try $0.setChildless(f) } }
}

/// Turns what was said into names: a short silence ends a name.
enum Dictation {
    struct Word: Sendable, Equatable { let text: String, start: Double, length: Double }
    static let silence = 0.45
    static func names(_ words: [Word], silence: Double = Dictation.silence) -> [String] {
        var out: [[String]] = [], end = -10.0
        let joins: Set<String> = ["و", "ثم", "ve", "sonra", "and", "then"]
        for w in words {
            let t = w.text.trimmingCharacters(in: CharacterSet(charactersIn: " .,،؛;!?؟\n")); guard !t.isEmpty else { continue }
            if joins.contains(t.lowercased()) { end = -10; continue }
            // «عبد» never stands alone
            let tied = out.last?.last.map { ["عبد", "ابو", "أبو", "أم", "ام"].contains($0) } ?? false
            if out.isEmpty || (!tied && w.start - end > silence) { out.append([t]) } else { out[out.count - 1].append(t) }
            end = w.start + w.length
        }
        return out.map { $0.joined(separator: " ") }
    }
}

/// A longer text on a page (a note, a poem). It is written down when the page goes away or the app does, and only if something was typed.
struct KeptText {
    var text = ""
    private var written: String?, family: UUID?
    /// What the family holds now. It appears on the page unless something else was typed there.
    mutating func show(_ t: String, of f: UUID?) { if family != f || written == nil || text == written { text = t }; written = t; family = f }
    /// What is to be written. Nil: nothing was typed, or another tree is open by now.
    mutating func take(for f: UUID?) -> String? { guard let w = written, f == family, text != w else { return nil }; written = text; return text }
}

/// The page "Edit": what was typed, checked before anything changes. Notes are written on the page of the person and are left alone here.
struct PersonDraft: Equatable {
    var name: String, spelling: String, sex: Sex, late: Bool, birth: String, death: String, mother: String
    private let l: Language
    init(_ p: Person, _ l: Language) {
        self.l = l; name = p.name; spelling = p.spelling ?? ""; sex = p.sex; late = p.passedAway; mother = p.mother ?? ""
        birth = p.birth?.text(l) ?? ""; death = p.death?.text(l) ?? ""
    }
    private func date(_ s: String) -> LifeDate?? { let t = s.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { return .some(nil) }; return LifeDate.typed(t, l).map { .some($0) } }
    var birthIsWrong: Bool { date(birth) == nil }
    var deathIsWrong: Bool { late && date(death) == nil }
    /// What cannot be read goes back to what it was; the rest can be kept. For leaving the page without pressing "save".
    func readable(_ was: PersonDraft) -> PersonDraft { var d = self; if birthIsWrong { d.birth = was.birth }; if deathIsWrong { d.death = was.death }; if name.trimmingCharacters(in: .whitespaces).isEmpty { d.name = was.name }; return d }
    var canSave: Bool { !birthIsWrong && !deathIsWrong && !name.trimmingCharacters(in: .whitespaces).isEmpty }

    /// What is odd about the dates that were typed, in one sentence. Ask with Family.keepAnyway before saving.
    func doubt(_ id: Person.ID, in f: Family) -> String? {
        guard canSave, var p = f[id] else { return nil }; let was = PersonDraft(p, l); guard birth != was.birth || death != was.death || late != was.late else { return nil }
        p.name = name; p.sex = sex; p.passedAway = late; if birth != was.birth { p.birth = date(birth) ?? nil }; if death != was.death || !late { p.death = late ? date(death) ?? nil : nil }
        return f.dateDoubt(p, l)
    }
    /// Changes only what is different; the name first, because it may be refused.
    func save(_ id: Person.ID, in e: inout FamilyEditor) throws {
        guard let old = e.family[id] else { return }
        let l = e.family.language, was = PersonDraft(old, l)
        guard self != was, canSave else { return }
        if name != was.name || spelling != was.spelling { try e.rename(id, to: name, spelling: spelling.isEmpty ? nil : spelling) }
        let d = self
        guard d.sex != was.sex || d.late != was.late || d.birth != was.birth || d.death != was.death || d.mother != was.mother else { return }
        try e.change(id) { p in
            p.sex = d.sex; p.passedAway = d.late
            if d.birth != was.birth { p.birth = d.date(d.birth) ?? nil }
            if d.death != was.death || d.late != was.late { p.death = d.late ? d.date(d.death) ?? nil : nil }
            let m = d.mother.trimmingCharacters(in: .whitespacesAndNewlines); p.mother = m.isEmpty ? nil : m
        }
    }
}

/// A branch that came back: what changed, and what the owner takes.
@MainActor @Observable final class Reviewing {
    var review: BranchReview
    let share: BranchShare
    init?(_ share: UUID, in f: Family) {
        // a name that did not come back is taken out only if the owner ticks it: a message may have been cut off, or he added it himself after sending
        guard let s = f.branches.first(where: { $0.id == share }), let r = try? BranchReview(s, in: f, careful: true) else { return nil }
        self.share = s; review = r
    }
    func takes(_ c: BranchReview.Change) -> Bool { review.accepted.contains(c.id) }
    func set(_ c: BranchReview.Change, _ on: Bool) { if on { review.accepted.insert(c.id) } else { review.accepted.remove(c.id) } }
    func approve(in app: AppModel) -> Bool {
        let r = review
        guard let left = app.edit(announce: true, { try r.apply(to: &$0) }) else { return false }
        if !left.isEmpty { app.alert = .message(left.map { "\($0.title): \(($0.conflict ?? $0.detail)[app.language])" }.joined(separator: "\n")) }
        return true
    }
}
