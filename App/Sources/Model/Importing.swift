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

    init(_ p: ImportProposal, fileName: String) { proposal = p; source = .file(fileName); context = nil; family = p.family }
    init(textInto f: Family, childrenOf id: Person.ID?) { proposal = ImportProposal(text: "", into: f, childrenOf: id); source = .text; context = id; family = f }
    init(pendingOf f: Family) { proposal = ImportProposal(pendingOf: f); source = .pending; context = nil; family = f }

    /// Reads the text again a moment after the last key, away from the screen.
    func type(_ t: String) {
        text = t; reading?.cancel()
        let f = family, c = context
        reading = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000); guard !Task.isCancelled else { return }
            let p = await Task.detached(priority: .userInitiated) { ImportProposal(text: t, into: f, childrenOf: c) }.value
            guard !Task.isCancelled, let self, self.text == t else { return }
            self.proposal = p
        }
    }
    /// At once, for pasted text and for tests.
    func set(_ t: String) { reading?.cancel(); text = t; proposal = ImportProposal(text: t, into: family, childrenOf: context) }

    var questions: [ImportQuestion] { proposal.questions }
    func question(_ id: String) -> ImportQuestion? { proposal.questions.first { $0.id == id } }
    func answer(_ q: ImportQuestion.ID, _ a: ImportAnswer) { proposal.answer(q, a) }
    func withdraw(_ q: ImportQuestion.ID) { proposal.withdraw(q) }
    var canAdd: Bool { !proposal.additions.isEmpty || !proposal.updates.isEmpty }

    /// Puts everything that is clear into the tree; the rest waits in the family for an answer.
    func apply(in app: AppModel) -> Bool {
        reading?.cancel()
        if source == .text, text != "" { proposal = answersKept(ImportProposal(text: text, into: family, childrenOf: context)) }
        let p = proposal
        return app.edit(announce: true, { try p.apply(to: &$0) }) != nil
    }
    private func answersKept(_ n: ImportProposal) -> ImportProposal { var n = n; for (q, a) in proposal.answers { n.answer(q, a) }; return n }
}

/// Entering names one after the other below one father.
@MainActor @Observable final class Adding {
    let father: Person.ID
    var text = ""
    var sex = Sex.male
    var late = false
    @ObservationIgnored private unowned let app: AppModel
    init(_ app: AppModel, father: Person.ID) { self.app = app; self.father = father }

    var children: [Person] { app.family?.children(of: father) ?? [] }
    /// The very first names of a new tree.
    var isFirst: Bool { (app.family?.count ?? 0) <= 1 }
    /// Several names in one line are separated by a comma, a semicolon or a new line.
    static func split(_ t: String) -> [String] { t.split { "،,؛;\n".contains($0) }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }
    var canAdd: Bool { !Adding.split(text).isEmpty }

    @discardableResult func add() -> Bool {
        let names = Adding.split(text); guard !names.isEmpty else { return false }
        let ok = add(names); if ok { text = ""; late = false; sex = .male }
        return ok
    }
    @discardableResult func add(_ names: [String]) -> Bool {
        let s = sex, l = late, f = father
        let done: Void? = app.edit { e in var t = e; for n in names { try t.add(n, sex: s, to: f, passedAway: l) }; e = t }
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
    var next: Person? { app.family.flatMap { NameList.next(after: father, in: $0) } }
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

/// The page "Edit": what was typed, checked before anything changes.
struct PersonDraft: Equatable {
    var name: String, spelling: String, sex: Sex, late: Bool, birth: String, death: String, mother: String, note: String
    init(_ p: Person, _ l: Language) {
        name = p.name; spelling = p.spelling ?? ""; sex = p.sex; late = p.passedAway; mother = p.mother ?? ""; note = p.note
        birth = p.birth?.text(l) ?? ""; death = p.death?.text(l) ?? ""
    }
    private static func date(_ s: String) -> LifeDate?? { let t = s.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { return .some(nil) }; return LifeDate.parse(t).map { .some($0) } }
    var birthIsWrong: Bool { PersonDraft.date(birth) == nil }
    var deathIsWrong: Bool { late && PersonDraft.date(death) == nil }
    var canSave: Bool { !birthIsWrong && !deathIsWrong && !name.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Changes only what is different; the name first, because it may be refused.
    func save(_ id: Person.ID, in e: inout FamilyEditor) throws {
        guard let old = e.family[id] else { return }
        let l = e.family.language, was = PersonDraft(old, l)
        guard self != was, canSave else { return }
        if name != was.name || spelling != was.spelling { try e.rename(id, to: name, spelling: spelling.isEmpty ? nil : spelling) }
        let d = self
        guard d.sex != was.sex || d.late != was.late || d.birth != was.birth || d.death != was.death || d.mother != was.mother || d.note != was.note else { return }
        try e.change(id) { p in
            p.sex = d.sex; p.passedAway = d.late
            if d.birth != was.birth { p.birth = PersonDraft.date(d.birth) ?? nil }
            if d.death != was.death || d.late != was.late { p.death = d.late ? PersonDraft.date(d.death) ?? nil : nil }
            let m = d.mother.trimmingCharacters(in: .whitespacesAndNewlines); p.mother = m.isEmpty ? nil : m
            p.note = d.note
        }
    }
}

/// A branch that came back: what changed, and what the owner takes.
@MainActor @Observable final class Reviewing {
    var review: BranchReview
    let share: BranchShare
    init?(_ share: UUID, in f: Family) {
        guard let s = f.branches.first(where: { $0.id == share }), let r = try? BranchReview(s, in: f) else { return nil }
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
