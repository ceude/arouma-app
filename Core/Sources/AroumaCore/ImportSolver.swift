import Foundation

/// Finds the place of every imported name.
///
/// 1. Mentions of the same man inside the list become one node (a heading «أبناء راشد» and the راشد listed before).
/// 2. The tops of the list are tied to the tree: by the whole lineage, or by children both sides know.
/// 3. From there downwards names are compared child by child.
/// Wherever more than one person fits, a question is asked and the names below wait for the answer.
struct Solver {
    let entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool
    // result
    var additions: [ImportProposal.NewPerson] = [], updates: [ImportProposal.Update] = [], groups: [ImportProposal.Group] = [], questions: [ImportQuestion] = []
    var there: [Int: Person.ID] = [:], waiting: [ImportEntry] = [], leftOut: Set<Int> = [], rootLinks: [Int: Person.ID] = [:]

    // one node per entry; merged nodes point to their representative
    private var e: [ImportEntry]
    private var key: [Int] = [], up: [Int] = [], rep: [Int] = [], kids: [[Int]] = []
    private var bound: [Person.ID?] = [], unclear: [Bool] = [], candidates: [Int: [Candidate]] = [:], absorbed: Set<Int> = []
    private enum Candidate: Hashable { case person(Person.ID), node(Int) }
    private enum Fit { case no, open, whole }
    // the tree
    private var keys = KeyCache(), personKey: [Person.ID: Int] = [:], byName: [Int: [Person.ID]] = [:], founderExtra: [Int] = []
    private var nodesByName: [Int: [Int]] = [:]
    /// Older forefathers named above the oldest ancestor of the tree: lowest node.
    private var above: Int?

    init(entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool) {
        self.entries = entries; self.family = family; self.context = context.flatMap { family.contains($0) ? $0 : nil }; self.answers = answers; self.isTable = isTable; e = entries
    }

    // MARK: basics
    private func find(_ i: Int) -> Int { var i = i; while rep[i] != i { i = rep[i] }; return i }
    private func father(_ i: Int) -> Int { let f = up[find(i)]; return f < 0 ? -1 : find(f) }
    private func isBelow(_ a: Int, _ b: Int) -> Bool { var x = father(a); while x >= 0 { if x == b { return true }; x = father(x) }; return false }
    private func listed(_ i: Int) -> Bool { !e[i].isReference }

    mutating func run() {
        let n = e.count; guard n > 0 else { return }
        prepare()
        tieFounder()
        mergeMentions()
        buildKids()
        placeTops()
        _ = n
    }

    private mutating func prepare() {
        let at = Dictionary(e.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        key = e.map { keys.id($0.name) }; rep = Array(e.indices); bound = e.map { p in p.person.flatMap { family.contains($0) ? $0 : nil } }; unclear = Array(repeating: false, count: e.count)
        up = e.map { x in x.father.flatMap { at[$0] } ?? -1 }
        // rings in the list (his own grandfather) are cut open
        var state = Array(repeating: UInt8(0), count: e.count)
        for s in e.indices where state[s] == 0 {
            var path: [Int] = [], x = s
            while x >= 0, state[x] == 0 { state[x] = 1; path.append(x); x = up[x] }
            if x >= 0, state[x] == 1 { up[path.last!] = -1 }
            for p in path { state[p] = 2 }
        }
        for p in family.allPeople { let k = keys.id(p.name); personKey[p.id] = k; byName[k, default: []].append(p.id) }
        let full = Letters.words(family.founder); var names: [String] = [], cur: [String] = []
        for w in full { if ["بن", "ابن", "bin", "ibn"].contains(w) { names.append(cur.joined(separator: " ")); cur = [] } else { cur.append(w) } }
        names.append(cur.joined(separator: " "))
        founderExtra = names.dropFirst().filter { !$0.isEmpty }.map { keys.id($0) }
        for i in e.indices { nodesByName[key[i], default: []].append(i) }
    }

    /// Does the lineage of a node agree with the lineage of a person? `whole`: every name that is known of the node agrees.
    private func fit(_ i: Int, _ p: Person.ID) -> Fit {
        if key[i] != personKey[p] { return .no }
        var a = father(i), q = family[p]?.father, x = 0
        while a >= 0 {
            if let f = q { if let b = bound[a] { return b == f ? .whole : .no }; if personKey[f] != key[a] { return .no }; q = family[f]?.father }
            else if x < founderExtra.count { if founderExtra[x] != key[a] { return .no }; x += 1 }
            else { return .open }
            a = father(a)
        }
        return .whole
    }
    private func fit(_ i: Int, node c: Int) -> Fit {
        if key[i] != key[c] { return .no }
        var a = father(i), b = father(c)
        while a >= 0 { if b < 0 { return .open }; if a == b { return .whole }; if key[a] != key[b] { return .no }; a = father(a); b = father(b) }
        return .whole
    }
    /// Could the node and the person be the same as far as both are known?
    private func agree(_ c: Int, _ p: Person.ID) -> Bool {
        if key[c] != personKey[p] { return false }
        var a = father(c), q = family[p]?.father
        while a >= 0, let f = q { if personKey[f] != key[a] { return false }; a = father(a); q = family[f]?.father }
        return true
    }
    private func depth(_ i: Int) -> Int { var n = 1, x = father(i); while x >= 0 { n += 1; x = father(x) }; return n }

    private mutating func merge(_ r: Int, into c: Int) {
        var r = find(r), c = find(c)
        while r != c, key[r] == key[c], !isBelow(c, r), !isBelow(r, c) {
            let fr = father(r), fc = father(c)
            if e[c].isReference && !e[r].isReference { swap(&r, &c); if fr < 0 { up[c] = fc } ; if fr < 0 || fc < 0 { absorb(r, into: c); if fr >= 0 { up[c] = fr }; return }; absorb(r, into: c); r = fc; c = fr; continue }
            absorb(r, into: c)
            if fr < 0 { return }
            if fc < 0 { up[c] = fr; return }
            r = fr; c = fc
        }
    }
    private mutating func absorb(_ r: Int, into c: Int) {
        rep[r] = c; unclear[r] = false; candidates[r] = nil
        e[c].passedAway = e[c].passedAway || e[r].passedAway; e[c].birth = e[c].birth ?? e[r].birth; e[c].death = e[c].death ?? e[r].death; e[c].mother = e[c].mother ?? e[r].mother; e[c].sex = e[c].sex ?? e[r].sex
        if bound[c] == nil { bound[c] = bound[r] }
        if e[c].isReference && !e[r].isReference { e[c].isReference = false }
    }
    /// Ties a node to a person, and the fathers named above him to that person's fathers.
    private mutating func tie(_ i: Int, _ p: Person.ID) {
        var a = find(i), q: Person.ID? = p
        while a >= 0 { if let x = q { bound[a] = x; unclear[a] = false; candidates[a] = nil; q = family[x]?.father } else { absorbed.insert(a) }; a = father(a) }
    }

    /// «حمد بن راشد» in the list is the oldest ancestor of the tree, although راشد himself is not in the tree.
    private mutating func tieFounder() {
        guard let r = family.rootID, let k = personKey[r] else { return }
        for i in nodesByName[k] ?? [] where bound[i] == nil && father(i) >= 0 {
            var a = father(i), x = 0
            while a >= 0, x < founderExtra.count, founderExtra[x] == key[a] { a = father(a); x += 1 }
            if a < 0, x > 0 { cut(i, r) }                                                                         // all names agree with the plate
            else if a >= 0, x == founderExtra.count, x > 0 || byName[k]?.count == 1 || overlap(i, r, 6) > 0 {      // the list knows even older names
                if above == nil { above = father(i) }
                cut(i, r)
            }
        }
    }
    private mutating func cut(_ i: Int, _ p: Person.ID) { var a = father(i); while a >= 0 { absorbed.insert(a); a = father(a) }; up[i] = -1; bound[i] = p }

    /// Names below a node that also stand below a person.
    private func overlap(_ i: Int, _ p: Person.ID, _ levels: Int) -> Int {
        guard levels > 0, !kids.isEmpty || e.count < 3000 else { return 0 }
        let mine = kids.isEmpty ? e.indices.filter { up[$0] >= 0 && find(up[$0]) == i } : kids[i]
        if mine.isEmpty { return 0 }
        let theirs = Dictionary(family.childIDs(of: p).map { (personKey[$0]!, $0) }, uniquingKeysWith: { a, _ in a }); if theirs.isEmpty { return 0 }
        return mine.reduce(0) { n, c in theirs[key[c]].map { n + 1 + overlap(c, $0, levels - 1) } ?? n }
    }

    // MARK: 1. one man, several mentions
    private mutating func mergeMentions() {
        let order = e.indices.filter { e[$0].isReference && bound[$0] == nil && !absorbed.contains($0) }.map { ($0, depth($0)) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.map(\.0)
        for r in order where rep[r] == r && bound[r] == nil && !absorbed.contains(r) {
            let q = "p\(e[r].id)", long = father(r) >= 0
            if let a = answers[q] { if use(a, for: r) { continue } }
            var whole: [Int] = [], open: [Int] = [], twins: [Int] = []
            for c0 in nodesByName[key[r]] ?? [] {
                let c = find(c0); if c == r || absorbed.contains(c) || whole.contains(c) || open.contains(c) || twins.contains(c) || isBelow(c, r) || isBelow(r, c) { continue }
                switch fit(r, node: c) {
                case .no: break
                case .open: if !e[c].isReference || !isTable { open.append(c) }
                case .whole: if e[c].isReference, father(c) < 0, !long { twins.append(c) } else { whole.append(c) }
                }
            }
            let persons = (byName[key[r]] ?? []).filter { fit(r, $0) == .whole }
            let others = persons.filter { p in !whole.contains { bound[$0] == p || bound[$0] == nil && agree($0, p) } }
            if let c = context, others.contains(c) || persons.contains(c), !long { tie(r, c); continue }
            switch whole.count + others.count {
            case 0:
                if let t = twins.min() { merge(r, into: t) } else if open.count == 1, persons.isEmpty { merge(r, into: open[0]) }
            case 1:
                if let c = whole.first { merge(r, into: c) } else { tie(r, others[0]) }
            default:
                // the same message named him in full a moment ago
                if !isTable, !whole.contains(where: listed), let c = whole.filter({ $0 < r }).max() { merge(r, into: c); continue }
                if !isTable, let t = twins.filter({ $0 < r && (unclear[$0] || rep[$0] == $0) }).max() { merge(r, into: t); continue }
                unclear[r] = true; candidates[r] = whole.map { .node($0) } + others.map { .person($0) }
                if long { var a = father(r); while a >= 0, e[a].isReference, bound[a] == nil { absorbed.insert(a); a = father(a) }; up[r] = -1 }
            }
        }
    }
    /// An answer about a father. False: it does not fit here.
    private mutating func use(_ a: ImportAnswer, for r: Int) -> Bool {
        switch a {
        case .person(let p): guard family.contains(p) else { return false }; up[r] = -1; bound[r] = p; return true
        case .entry(let id): guard let c = e.firstIndex(where: { $0.id == id }), !isBelow(c, r), find(c) != r else { return false }; up[r] = -1; merge(r, into: c); return true
        default: return false
        }
    }

    private mutating func buildKids() {
        kids = Array(repeating: [], count: e.count)
        for i in e.indices where rep[i] == i && !absorbed.contains(i) { let f = father(i); if f >= 0 { kids[f].append(i) } }
    }

    // MARK: 2. the tops
    private mutating func placeTops() {
        var tops = e.indices.filter { rep[$0] == $0 && !absorbed.contains($0) && father($0) < 0 && (listed($0) || !kids[$0].isEmpty) }
        // names in a row without any father share one question
        var bare: [[Int]] = []
        for t in tops where listed(t) && bound[t] == nil && kids[t].isEmpty {
            if let l = bare.last?.last, e[t].line - e[l].line <= 1, tops.firstIndex(of: l).map({ tops[($0 + 1)...].first == t }) ?? false { bare[bare.count - 1].append(t) } else { bare.append([t]) }
        }
        if isTable { bare = bare.flatMap { $0.count >= 3 ? [$0] : $0.map { [$0] } } }
        if family.rootID == nil, bound.allSatisfy({ $0 == nil }), let t = tops.filter({ !unclear[$0] }).max(by: { (size($0), -$0) < (size($1), -$1) }), size(t) > 1 || tops.count == 1 {
            start(t, .root); tops.removeAll { $0 == t }; bare = bare.filter { $0 != [t] }
        }
        for t in tops where bound[t] != nil { align(t, bound[t]!) }
        for t in tops where bound[t] == nil && !(listed(t) && kids[t].isEmpty) { top(t) }
        for g in bare {
            let id = "f\(e[g[0]].id)"
            if let c = context { g.forEach { child($0, of: c) }; continue }
            if let a = answers[id] {
                if case .childOf(let p) = a, family.contains(p) { g.forEach { child($0, of: p) }; continue }
                if case .person(let p) = a, family.contains(p), g.count == 1 { align(g[0], p); continue }
                if case .leaveOut = a { g.forEach(leave); continue }
            }
            ask(ImportQuestion(id: id, kind: .fatherMissing, subject: e[g[0]].name, names: g.map { e[$0].name }, lines: lines(g), sharedName: "", count: g.count, choices: [], allowsSearch: true, isTable: isTable), g)
        }
        olderForefathers()
        finishSame()
    }
    private func size(_ t: Int) -> Int { var n = 0, s = [t]; while let x = s.popLast() { n += 1; s += kids[x] }; return n }

    /// A top with children, or a father who is only named.
    private mutating func top(_ t: Int) {
        let id = "p\(e[t].id)"
        if let a = answers[id] {
            switch a {
            case .person(let p) where family.contains(p): align(t, p); return
            case .childOf(let p) where family.contains(p): child(t, of: p); return
            case .leaveOut: leave(t); return
            case .aboveFounder: if let (x, r) = founderBelow(t) { putAbove(t, x, r); return }
            default: break
            }
        }
        if let c = context, listed(t), key[t] != personKey[c] { child(t, of: c); return }
        var persons = candidates[t].map { $0.compactMap { if case .person(let p) = $0 { return p } else { return nil } } } ?? byName[key[t]] ?? []
        let nodes = (candidates[t] ?? []).compactMap { c -> Int? in if case .node(let i) = c { return find(i) } else { return nil } }
        for i in nodes { if let p = bound[i], !persons.contains(p) { persons.append(p) } }
        let free = Array(Set(nodes.filter { bound[$0] == nil && $0 != t })).sorted()
        if persons.count + free.count == 1, !persons.isEmpty { align(t, persons[0]); return }
        if persons.isEmpty && free.isEmpty {
            if let (x, r) = founderBelow(t) {
                if !founderExtra.isEmpty, agreesWithPlate(x) { above = father(x); rootLinks = [:]; olderAsked = (t, x, r); alignFounder(x, r); return }
                ask(question(t, .fatherMissing, id, [], extra: [.init(id: "above", title: Text3(ar: "هو فوق \(family.founder)", tr: "\(family.founder) üstünde", en: "Above \(family.founder)"), answer: .aboveFounder)]), [t]); return
            }
            ask(question(t, .fatherMissing, id, []), [t]); return
        }
        // children both sides know decide
        let score = persons.map { (overlap(t, $0, 6), $0) }.sorted { $0.0 > $1.0 }
        if free.isEmpty, let best = score.first, best.0 > 0, score.count == 1 || score[1].0 == 0 || best.0 >= score[1].0 + 3 { align(t, best.1); return }
        ask(question(t, .whichPerson, id, score.map { .person($0.1) } + free.map { .node($0) }), [t])
    }
    private var olderAsked: (top: Int, founder: Int, root: Person.ID)?

    /// The oldest ancestor of the tree somewhere below this top.
    private func founderBelow(_ t: Int) -> (Int, Person.ID)? {
        guard let r = family.rootID, let k = personKey[r] else { return nil }
        var level = kids[t]
        for _ in 0..<12 { let hit = level.filter { key[$0] == k && bound[$0] == nil }; if hit.count == 1 { return (hit[0], r) }; if hit.count > 1 || level.isEmpty { return nil }; level = level.flatMap { kids[$0] } }
        return nil
    }
    private func agreesWithPlate(_ x: Int) -> Bool { var a = father(x), i = 0; while a >= 0, i < founderExtra.count { if key[a] != founderExtra[i] { return false }; a = father(a); i += 1 }; return i > 0 }
    private mutating func alignFounder(_ x: Int, _ r: Person.ID) { if let f = Optional(father(x)), f >= 0 { kids[f].removeAll { $0 == x } }; align(x, r) }
    private mutating func putAbove(_ t: Int, _ x: Int, _ r: Person.ID) {
        let f = father(x); kids[f].removeAll { $0 == x }
        start(t, .root); rootLinks[e[f].id] = r; align(x, r)
    }
    private mutating func olderForefathers() {
        guard let a = above, let r = family.rootID else { return }
        let id = "above", names: [String]
        var line: [Int] = [], x = a; while x >= 0 { line.append(x); x = father(x) }
        names = line.map { e[$0].name }
        switch answers[id] {
        case .aboveFounder?:
            var place = ImportProposal.Place.root
            for i in line.reversed() { add(i, place); place = .underNew(e[i].id) }
            rootLinks[e[a].id] = r
        case .leaveOut?: break
        default:
            let full = Lineage.join(names, sexes: Array(repeating: .male, count: names.count), family.language)
            questions.append(ImportQuestion(id: id, kind: .fatherMissing, subject: full, names: names, lines: lines([a]), sharedName: names[0], count: names.count, choices: [
                .init(id: "above", title: Text3(ar: "أضفه فوق \(family.founder)", tr: "\(Turkish.genitive(family.founder)) üstüne ekle", en: "Add above \(family.founder)"), answer: .aboveFounder), .init(id: "no", title: Text3(ar: "لا تضفه", tr: "Ekleme", en: "Do not add"), answer: .leaveOut)], allowsSearch: false, isTable: isTable))
        }
    }

    // MARK: 3. downwards
    private var same: [(node: Int, person: Person.ID?, twin: Int?, under: ImportProposal.Place, father: Person.ID?)] = []

    /// The node is this person: compare the children.
    private mutating func align(_ t: Int, _ p: Person.ID) {
        var work = [(t, p)], i = 0
        while i < work.count {
            let (n, q) = work[i]; i += 1
            bound[n] = q; if listed(n) { there[e[n].id] = q }
            noteUpdate(n, q)
            let have = Dictionary(grouping: family.childIDs(of: q)) { personKey[$0]! }
            var fresh: [Int: Int] = [:]
            for c in kids[n] {
                if let b = bound[c] { work.append((c, b)); continue }
                let m = have[key[c]] ?? [], solid = e[c].isReference || !kids[c].isEmpty
                if m.isEmpty { newChild(c, .under(q), &fresh, q); continue }
                if let a = answers["s\(e[c].id)"] {
                    if a == .same { work.append((c, m[0])); continue }
                    if case .person(let x) = a, m.contains(x) { work.append((c, x)); continue }
                    if a == .different { start(c, .under(q)); fresh[key[c]] = c; continue }
                    if a == .leaveOut { leave(c); continue }
                }
                if solid, m.count == 1 { work.append((c, m[0])); continue }
                if solid {
                    let s = m.map { (overlap(c, $0, 6), $0) }.sorted { $0.0 > $1.0 }
                    if s[0].0 > 0, s[1].0 == 0 { work.append((c, s[0].1)); continue }
                    let id = "p\(e[c].id)"
                    if case .person(let x)? = answers[id], m.contains(x) { work.append((c, x)); continue }
                    ask(question(c, .whichPerson, id, s.map { .person($0.1) }), [c]); continue
                }
                same.append((c, m[0], nil, .under(q), q))
            }
        }
    }
    private mutating func noteUpdate(_ n: Int, _ q: Person.ID) {
        guard let p = family[q] else { return }; let x = e[n]
        let late = (x.passedAway || x.death != nil) && !p.passedAway
        let u = ImportProposal.Update(id: q, passedAway: late, birth: p.birth == nil ? x.birth : nil, death: p.death == nil ? x.death : nil, mother: p.mother == nil ? x.mother : nil)
        if (u.passedAway || u.birth != nil || u.death != nil || u.mother != nil), !updates.contains(where: { $0.id == q }) { updates.append(u) }
    }
    private mutating func child(_ c: Int, of p: Person.ID) {
        let m = family.childIDs(of: p).filter { personKey[$0] == key[c] }
        if let q = m.first, answers["s\(e[c].id)"] != .different {
            if e[c].isReference || !kids[c].isEmpty || answers["s\(e[c].id)"] == .same { align(c, q) } else { same.append((c, q, nil, .under(p), p)) }
        } else { start(c, .under(p)) }
    }
    /// A child who is not in the tree. The same name twice below one new father needs an answer.
    private mutating func newChild(_ c: Int, _ place: ImportProposal.Place, _ fresh: inout [Int: Int], _ fatherID: Person.ID?) {
        if let first = fresh[key[c]], answers["s\(e[c].id)"] != .different {
            if answers["s\(e[c].id)"] == .same || e[c].isReference { let more = kids[c]; absorb(c, into: first); for k in more { var f: [Int: Int] = Dictionary(kids[first].map { (key[$0], $0) }, uniquingKeysWith: { a, _ in a }); newChild(k, .underNew(e[first].id), &f, nil); kids[first].append(k) }; return }
            same.append((c, nil, first, place, fatherID)); return
        }
        fresh[key[c]] = fresh[key[c]] ?? c; start(c, place)
    }
    /// A new person with everybody below.
    private mutating func start(_ t: Int, _ place: ImportProposal.Place) {
        var work = [(t, place)], i = 0
        while i < work.count {
            let (n, pl) = work[i]; i += 1
            add(n, pl)
            var fresh: [Int: Int] = [:]
            for c in kids[n] {
                if let b = bound[c] { align(c, b); continue }
                if let first = fresh[key[c]], answers["s\(e[c].id)"] != .different {
                    if answers["s\(e[c].id)"] == .same || e[c].isReference { kids[first] += kids[c]; absorb(c, into: first); updateAddition(first) } else { same.append((c, nil, first, .underNew(e[n].id), nil)) }
                    continue
                }
                fresh[key[c]] = fresh[key[c]] ?? c; work.append((c, .underNew(e[n].id)))
            }
        }
    }
    private mutating func add(_ n: Int, _ place: ImportProposal.Place) {
        let x = e[n]
        additions.append(.init(id: x.id, name: x.name, sex: x.sex ?? .male, passedAway: x.passedAway || x.death != nil, birth: x.birth, death: x.death, mother: x.mother, note: x.note, place: place, listed: !x.isReference, line: x.line))
    }
    private mutating func updateAddition(_ n: Int) { if let i = additions.firstIndex(where: { $0.id == e[n].id }) { let a = additions[i], x = e[n]; additions[i] = .init(id: a.id, name: a.name, sex: a.sex, passedAway: x.passedAway || x.death != nil, birth: x.birth, death: x.death, mother: x.mother, note: a.note, place: a.place, listed: a.listed, line: a.line) } }

    private mutating func leave(_ t: Int) { var s = [t]; while let x = s.popLast() { leftOut.insert(e[x].id); s += kids[x] } }

    // MARK: questions
    private func lines(_ a: [Int]) -> [Int] { Array(Set(a.map { e[$0].line }.filter { $0 > 0 })).sorted() }
    private func below(_ t: Int) -> [Int] { var o: [Int] = [], s = [t]; while let x = s.popLast() { o.append(x); s += kids[x].reversed() }; return o }
    /// Keeps the names below for later and remembers the question.
    private mutating func ask(_ q: ImportQuestion, _ nodes: [Int]) {
        questions.append(q)
        for t in nodes {
            // fathers above are kept as names only, so that the question can be asked again
            var a = father(t); while a >= 0 { keep(a, reference: true); a = father(a) }
            for x in below(t) { keep(x, reference: false) }
        }
    }
    private var kept: Set<Int> = []
    private mutating func keep(_ i: Int, reference: Bool) {
        guard kept.insert(i).inserted else { return }
        var x = e[i]; let f = father(i); x.father = f >= 0 ? e[f].id : nil; if reference { x.isReference = true }; x.person = bound[i]; waiting.append(x)
    }
    private func lineage(_ i: Int, _ names: Int, _ l: Language) -> String {
        if let p = bound[i] { return Lineage.text(p, in: family, l, names: names) }
        var a: [String] = [], s: [Sex] = [], x = i
        while x >= 0, a.count < names { if let p = bound[x] { let r = [family[p]!] + family.ancestors(of: p); for q in r.prefix(names - a.count) { a.append(q.name); s.append(q.sex) }; break }; a.append(e[x].name); s.append(e[x].sex ?? .male); x = father(x) }
        return Lineage.join(a, sexes: s, l)
    }
    private func text3(_ f: (Language) -> String) -> Text3 { Text3(ar: f(.ar), tr: f(.tr), en: f(.en)) }
    private func question(_ t: Int, _ kind: ImportQuestion.Kind, _ id: String, _ c: [Candidate], extra: [ImportQuestion.Choice] = []) -> ImportQuestion {
        let who = e[t].isReference ? kids[t].filter(listed) : [t]; let about = who.isEmpty ? [t] : who
        let persons = c.compactMap { x -> Person.ID? in if case .person(let p) = x { return p } else { return nil } }
        let names = Dictionary(uniqueKeysWithValues: Language.allCases.map { ($0, Lineage.distinct(Array(persons.prefix(30)), in: family, $0)) })
        let choices = c.prefix(30).map { x -> ImportQuestion.Choice in
            switch x {
            case .person(let p): return .init(id: "p\(p)", title: text3 { names[$0]![p] ?? "" }, answer: .person(p))
            case .node(let n): return .init(id: "e\(e[n].id)", title: text3 { lineage(n, 3, $0) }, answer: .entry(e[n].id))
            }
        }
        return ImportQuestion(id: id, kind: kind, subject: lineage(about[0], 2, family.language), names: about.map { e[$0].name }, lines: lines(about), sharedName: e[t].name, count: c.count, choices: choices + extra, allowsSearch: true, isTable: isTable)
    }

    /// Names that already stand below the same father, or stand twice in the list.
    private mutating func finishSame() {
        let open = same; same = []
        let inTree = open.filter { $0.person != nil }, all = answers["same"]
        if inTree.count > 5, all == nil {
            let first = inTree[0].node
            questions.append(ImportQuestion(id: "same", kind: .samePeople, subject: lineage(first, 2, family.language), names: inTree.map { e[$0.node].name }, lines: lines(inTree.map(\.node)), sharedName: e[first].name, count: inTree.count, choices: [
                .init(id: "same", title: Text3(ar: "هم أنفسهم", tr: "Aynı kişiler", en: "The same people"), answer: .same), .init(id: "each", title: Text3(ar: "اسألني عن كل اسم", tr: "Tek tek sor", en: "Ask me one by one"), answer: .different)], allowsSearch: false, isTable: isTable))
            for s in inTree { keep(s.node, reference: false); var a = father(s.node); while a >= 0 { keep(a, reference: true); a = father(a) } }
        }
        for s in open {
            let id = "s\(e[s.node].id)"
            if let p = s.person {
                if inTree.count > 5 { if all == nil { continue }; if all == .same { align(s.node, p); continue } }
                if answers[id] == .same { align(s.node, p); continue }
                if answers[id] == .different { start(s.node, s.under); continue }
                if answers[id] == .leaveOut { leave(s.node); continue }
            } else if answers[id] == .leaveOut { leave(s.node); continue }
            let lin = lineage(s.node, 2, family.language)
            ask(ImportQuestion(id: id, kind: .samePerson, subject: lin, names: [e[s.node].name], lines: lines([s.node]), sharedName: e[s.node].name, count: 1, choices: [
                .init(id: "same", title: Text3(ar: "هو نفسه", tr: "Aynı kişi", en: "The same person"), answer: .same), .init(id: "other", title: Text3(ar: "شخص آخر", tr: "Başka biri", en: "Someone else"), answer: .different)], allowsSearch: false, isTable: isTable), [s.node])
        }
        makeGroups()
    }

    /// One line per father for the summary, in the order of the list.
    private mutating func makeGroups() {
        var order: [ImportProposal.Place] = [], sons: [ImportProposal.Place: [String]] = [:], girls: [ImportProposal.Place: [String]] = [:]
        for a in additions where a.place != .root {
            if sons[a.place] == nil && girls[a.place] == nil { order.append(a.place) }
            if a.sex == .female { girls[a.place, default: []].append(a.name) } else { sons[a.place, default: []].append(a.name) }
        }
        let at = Dictionary(e.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        for p in order {
            let name: String, id: String, sex: Sex
            switch p {
            case .under(let q): name = q == family.rootID ? family.founder : Lineage.text(q, in: family, family.language, names: 2); id = "p\(q)"; sex = family[q]?.sex ?? .male
            case .underNew(let k): name = at[k].map { lineage($0, 2, family.language) } ?? ""; id = "e\(k)"; sex = at[k].flatMap { e[$0].sex } ?? .male
            case .root: continue
            }
            groups.append(.init(id: id, father: name, fatherSex: sex, sons: sons[p] ?? [], daughters: girls[p] ?? []))
        }
        questions.sort { ($0.id == "same" ? 0 : 1, $0.lines.first ?? Int.max) < ($1.id == "same" ? 0 : 1, $1.lines.first ?? Int.max) }
    }
}
