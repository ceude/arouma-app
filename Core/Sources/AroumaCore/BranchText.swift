import Foundation

/// A branch as a message for a relative without an iPhone. Every name has a number that shows its place (1.2.3 is the third child of 1.2), so the corrected message can be read again.
public enum BranchText {
    /// Numbers of the people of a branch: 1, 1.1, 1.2, 1.2.1, …
    static func numbered(_ people: [Person]) -> [(number: String, person: Person)] {
        guard let head = people.first else { return [] }
        let kids = Dictionary(grouping: people.dropFirst().filter { $0.father != nil }) { $0.father! }.mapValues { $0.sorted { ($0.order, $0.id) < ($1.order, $1.id) } }
        var o: [(String, Person)] = [], stack = [("1", head)]
        while let (n, p) = stack.popLast(), o.count <= people.count { o.append((n, p)); for (i, k) in (kids[p.id] ?? []).enumerated().reversed() { stack.append((n + ".\(i + 1)", k)) } }
        return o
    }

    /// The message. It is written in the language of the family.
    public static func write(_ p: BranchPackage) -> String {
        let l = p.language, list = numbered(p.people), name = p.people.first?.name ?? ""
        var o = [Text3(ar: "*\(Lineage.branchName(name, .ar)) من شجرة \(p.title)*", tr: "*\(p.title) ağacından \(Lineage.branchName(name, .tr))*", en: "*\(Lineage.branchName(name, .en)) of the \(Grammar.withoutThe(p.title)) tree*")[l],
                 Text3(ar: "صحّح ما تراه خطأ، واكتب كل اسم ناقص تحت أبيه، ثم أعد الرسالة كاملة. مثال: 1.4 فهد", tr: "Yanlış olanı düzeltin, eksik isimleri babasının altına yazın, sonra mesajın tamamını geri yollayın. Örnek: 1.4 Fatih", en: "Correct what is wrong, write every missing name below the father, then send the whole message back. Example: 1.4 Fahad")[l], ""]
        for (n, q) in list {
            var s = n + " " + q.name
            if q.sex == .female { s += Text3(ar: " (ابنة)", tr: " (kız)", en: " (daughter)")[l] }
            if q.passedAway { s += q.sex == .male ? Text3(ar: "، رحمه الله", tr: ", rahmetli", en: ", deceased")[l] : Text3(ar: "، رحمها الله", tr: ", rahmetli", en: ", deceased")[l] }
            o.append(s)
        }
        let code = BranchShare(id: p.share, person: p.head, to: "", state: .sent, date: Date(timeIntervalSince1970: 0), sent: []).code
        o += ["", Text3(ar: "رمز الفرع: \(code)", tr: "Dal kodu: \(code)", en: "Branch code: \(code)")[l]]
        return o.joined(separator: "\n")
    }

    /// Reads the message a relative sent back and gives his people the ids they had when they were sent. New names get ids from one million on.
    /// - Returns: the people, the lines nobody could use, and the new names whose father we only suppose.
    static func read(_ text: String, sent: [Person], family: Family, code: String = "") throws -> (people: [Person], unread: [String], doubtful: [Person.ID]) {
        guard let head = sent.first else { throw BranchProblem.unknownBranch }
        let answer = BranchAnswer(text, sent: sent, family: family, code: code)
        let r = TextReader.read(answer.lines.map(\.text).joined(separator: "\n"), family: family, spaced: .oneName)
        func line(_ e: ImportEntry) -> BranchAnswer.Line? { e.line > 0 && e.line <= answer.lines.count ? answer.lines[e.line - 1] : nil }
        // one node per person: mentions with the same number or the same place are one
        let list = r.entries; var kids: [Int: [Int]] = [:], tops: [Int] = []
        let numbers = Dictionary(numbered(sent).map { ($0.number, $0.person.id) }, uniquingKeysWith: { a, _ in a })
        let byID = Dictionary(sent.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for e in list { if let f = e.father { kids[f, default: []].append(e.id) } else { tops.append(e.id) } }

        var found: [Int: Person.ID] = [:], out: [Person.ID: Person] = [:], next = 1_000_000, listed = Set<Person.ID>()
        let sentKids = Dictionary(grouping: sent.dropFirst()) { $0.father ?? -1 }.mapValues { $0.sorted { ($0.order, $0.id) < ($1.order, $1.id) } }
        // a man named without number or father: somebody of the branch with this name, if there is only one
        func only(_ name: String) -> Person.ID? { let k = Letters.key(name), m = sent.filter { Letters.key($0.name) == k }; return m.count == 1 ? m[0].id : nil }
        guard let top = tops.first(where: { r.numbers[$0] == "1" }) ?? tops.first(where: { Letters.key(list[$0].name) == Letters.key(head.name) }) ?? (tops.contains { only(list[$0].name) != nil } || !answer.unread.isEmpty || !answer.dead.isEmpty || !answer.renamed.isEmpty ? -1 : nil) else { throw BranchProblem.nothingFound }
        // half of the names came back: whoever is missing at his place was moved or removed
        let names = Dictionary(list.filter { !(line($0)?.ours ?? false) }.map { (Letters.key($0.name), 1) }, uniquingKeysWith: +), old = Set(sent.map { Letters.key($0.name) + "|" + ($0.father.flatMap { byID[$0] }.map { Letters.key($0.name) } ?? "") })
        let whole = Set(list.filter { !(line($0)?.ours ?? false) }.map { Letters.key($0.name) + "|" + ($0.father.map { Letters.key(list[$0].name) } ?? "") }).intersection(old).count * 2 >= old.count
        func write(_ e: Int, _ id: Person.ID, _ father: Person.ID?, _ order: Int) {
            let x = list[e]; found[e] = id; listed.insert(id)
            if line(x)?.ours ?? false, var p = byID[id] { p.father = father; p.order = order; out[id] = p; return }
            var p = byID[id] ?? Person(id: id, name: x.name)
            if byID[id] == nil || p.name != x.name { p.name = x.name }
            if byID[id] == nil || (x.sex != nil && !r.assumedDaughters.contains(x.id)) { p.sex = x.sex ?? .male } else if let old = byID[id], old.sex == .female, x.sex == nil || r.assumedDaughters.contains(x.id) { p.sex = .female }
            p.passedAway = x.passedAway || (x.isReference && p.passedAway); p.birth = x.birth ?? p.birth; p.death = x.death ?? p.death; if p.death != nil { p.passedAway = true }; p.mother = x.mother ?? p.mother
            p.father = father; p.order = order; out[id] = p
        }
        func below(_ e0: Int, _ id0: Person.ID) {
            var work = [(e0, id0)], i = 0
            while i < work.count {
                let (e, id) = work[i]; i += 1
                let mine = kids[e] ?? []; var free = (sentKids[id] ?? []).filter { !listed.contains($0.id) }, match: [Int: Person.ID] = [:]
                // the same name below the same father, best with the same number
                for c in mine { let k = Letters.key(list[c].name); if let n = r.numbers[c], let q = numbers[n], let j = free.firstIndex(where: { $0.id == q && Letters.key($0.name) == k }) { match[c] = q; free.remove(at: j) } }
                for c in mine where match[c] == nil { let k = Letters.key(list[c].name); if let j = free.firstIndex(where: { Letters.key($0.name) == k }) { match[c] = free[j].id; free.remove(at: j) } }
                // the same number, another name: corrected
                for c in mine where match[c] == nil { if let n = r.numbers[c], let q = numbers[n], let j = free.firstIndex(where: { $0.id == q }) { match[c] = q; free.remove(at: j) } }
                var order = out.values.filter { $0.father == id }.count
                for c in mine {
                    var q = match[c]
                    if q == nil, !(kids[c] ?? []).isEmpty || r.numbers[c] != nil && whole && names[Letters.key(list[c].name)] == 1, let o = only(list[c].name), !listed.contains(o), o != head.id, !(kids.values.contains { v in v.contains { $0 != c && Letters.key(list[$0].name) == Letters.key(list[c].name) } }) { q = o }      // moved to another father
                    let id2 = q ?? next; if q == nil { next += 1 }
                    write(c, id2, id, order); order += 1; work.append((c, id2))
                }
            }
        }
        if top >= 0 { write(top, head.id, nil, 0); below(top, head.id) } else { out[head.id] = head; listed.insert(head.id) }
        // lines like «عثمان: علي، سيف» outside of the numbered list
        for t in tops where t != top {
            guard !(kids[t] ?? []).isEmpty || list[t].isReference == false else { continue }
            if (kids[t] ?? []).isEmpty { continue }
            let k = Letters.key(list[t].name), m = out.values.filter { Letters.key($0.name) == k }.map(\.id)
            guard let id = m.count == 1 ? m[0] : m.isEmpty ? only(list[t].name) : nil else { continue }
            if out[id] == nil { out[id] = byID[id]; listed.insert(id) }
            if list[t].passedAway { out[id]!.passedAway = true }
            found[t] = id; below(t, id)
        }
        // only a few of the names came back: he wrote what is missing, nothing was meant to be removed
        let own = Set(found.filter { line(list[$0.key])?.ours ?? false }.values), kept = sent.filter { out[$0.id] != nil && !own.contains($0.id) }.count, new = out.keys.filter { byID[$0] == nil }.count
        // «شكرًا لكم» is no answer, «كله صحيح» is one
        guard kept > 1 || kept == 1 && sent.count == 1 || new > 0 || !answer.dead.isEmpty || !answer.renamed.isEmpty || !answer.unread.isEmpty else { throw BranchProblem.nothingFound }
        if kept * 2 < sent.count || top < 0 {
            for p in sent { if out[p.id] == nil { out[p.id] = p } else if out[p.id]!.father == p.father { out[p.id]!.order = p.order } }
            for (id, p) in out where byID[id] == nil { out[id]!.order = p.order + 100_000 }
        }
        for id in answer.dead { out[id]?.passedAway = true }
        for (id, n) in answer.renamed { out[id]?.name = n }
        // whoever kept his place but lost his father hangs on the head
        for (id, p) in out where id != head.id { if p.father == nil || out[p.father!] == nil { out[id]!.father = head.id } }
        var h = out[head.id]!; h.father = nil; out[head.id] = nil
        // what stands in his answer and not in the people
        let used = Set((list.map(\.name) + sent.map(\.name) + Array(answer.renamed.values)).flatMap { Letters.words(Letters.plain($0)) }), lost = Set(list.filter { !$0.isReference && found[$0.id] == nil }.map(\.line) + r.skipped.map(\.line))
        let unread = answer.unread + answer.lines.enumerated().filter { !$1.ours && !$1.raw.isEmpty && (lost.contains($0 + 1) || answer.leaves($1, names: used)) }.map(\.1.raw)
        var seen = Set<String>()
        return ([h] + out.values.sorted { $0.id < $1.id }, unread.filter { seen.insert($0).inserted }, found.filter { byID[$0.value] == nil && line(list[$0.key])?.doubtful ?? false }.map(\.value).sorted())
    }
}
