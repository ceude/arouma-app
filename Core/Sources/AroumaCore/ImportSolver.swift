import Foundation

/// Finds the place of every imported name.
///
/// 1. Mentions of the same man inside the list become one node (a heading «أبناء راشد» and the راشد listed before).
/// 2. The tops of the list are tied to the tree: by the whole lineage, or by children both sides know.
/// 3. From there downwards names are compared child by child.
/// Wherever more than one person fits, a question is asked and the names below wait for the answer.
struct Solver {
    let entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool, peers: [Int: Int], either: [ImportReading.Either]
    private var headings: Set<Int>, restated: Set<Int>
    // result
    var additions: [ImportProposal.NewPerson] = [], updates: [ImportProposal.Update] = [], groups: [ImportProposal.Group] = [], questions: [ImportQuestion] = []
    var there: [Int: Person.ID] = [:], waiting: [ImportEntry] = [], leftOut: Set<Int> = [], rootLinks: [Int: Person.ID] = [:]

    /// Fathers the user chose among the names of the import, and the man he called the oldest.
    var fathers: [Int: Int] = [:], oldest: Int?
    /// The names that were in an answered question.
    var members: [String: [Int]] = [:]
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

    init(entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool, peers: [Int: Int] = [:], either: [ImportReading.Either] = [], headings: Set<Int> = [], restated: Set<Int> = []) {
        self.headings = headings; self.restated = restated
        self.peers = peers; self.either = either.filter { !$0.children.isEmpty }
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
        key = e.map { keys.id($0.name) }; rep = Array(e.indices); since = rep; bound = e.map { p in p.person.flatMap { family.contains($0) ? $0 : nil } }; unclear = Array(repeating: false, count: e.count)
        up = e.map { x in x.father.flatMap { at[$0] } ?? -1 }
        for i in e.indices where e[i].isReference && answers["p\(e[i].id)"] == .separate {
            for c in e.indices where up[c] == i { let n = copy(i, for: c); up[c] = n }
        }
        for (c, f) in fathers { if let i = at[c], let k = at[f] { up[i] = k } }
        for q in either { if case .entry(let id)? = answers["f\(q.children[0])"], q.fathers.contains(id), let f = at[id] { for c in q.children { if let i = at[c], up[i] < 0 { up[i] = f } } } }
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
    /// The person of the tree this node will turn out to be, because his fathers are known there.
    private func willBe(_ c: Int) -> Person.ID? {
        if let b = bound[c] { return b }
        let f = father(c); guard f >= 0, let p = willBe(f) else { return nil }
        return family.childIDs(of: p).filter { personKey[$0] == key[c] }.only
    }
    private func depth(_ i: Int) -> Int { var n = 1, x = father(i); while x >= 0 { n += 1; x = father(x) }; return n }

    private mutating func merge(_ r: Int, into c: Int, listedToo: Bool = false) {
        var r = find(r), c = find(c), listedToo = listedToo
        while r != c, key[r] == key[c], !isBelow(c, r), !isBelow(r, c) {
            let fr = father(r), fc = father(c)
            if e[c].isReference && !e[r].isReference { swap(&r, &c); if fr < 0 { up[c] = fc } ; if fr < 0 || fc < 0 { absorb(r, into: c); if fr >= 0 { up[c] = fr }; return }; absorb(r, into: c); r = fc; c = fr; continue }
            if !e[c].isReference && !e[r].isReference, !listedToo { return }          // two lines of the list stay two people
            absorb(r, into: c); listedToo = false
            if fr < 0 { return }
            if fc < 0 { up[c] = fr; below[fr].append(c); return }
            // a father other names hang on as well, or who fits several: he has to be found on his own
            if fr != fc, several(fr) || below[fr].contains(where: { rep[$0] == $0 && father($0) == fr }) { return }
            r = fr; c = fc
        }
    }
    /// Where a node was first mentioned (entries are numbered in reading order).
    private var since: [Int] = []
    /// Children as they were written, before anything was merged.
    private var below: [[Int]] = []
    /// More than one listed name fits this mention.
    private func several(_ r: Int) -> Bool {
        var one = -1
        for c0 in nodesByName[key[r]] ?? [] { let c = find(c0); if c == r || c == one || e[c].isReference || absorbed.contains(c) || fit(r, node: c) != .whole || isBelow(c, r) { continue }; if one >= 0 { return true }; one = c }
        return false
    }
    /// A listed person fits this mention, so its place is found from there.
    private func fitsListed(_ m: Int, besides r: Int) -> Bool {
        (nodesByName[key[m]] ?? []).contains { let c = find($0); return c != m && c != r && listed(c) && !absorbed.contains(c) && !isBelow(c, m) && fit(m, node: c) == .whole }
    }
    private mutating func absorb(_ r: Int, into c: Int) {
        rep[r] = c; since[c] = min(since[c], since[r]); unclear[r] = false; candidates[r] = nil; if headings.contains(e[r].id) { headings.insert(e[c].id) }
        e[c].passedAway = e[c].passedAway || e[r].passedAway; e[c].birth = e[c].birth ?? e[r].birth; e[c].death = e[c].death ?? e[r].death; e[c].mother = e[c].mother ?? e[r].mother; e[c].sex = e[c].sex ?? e[r].sex
        if bound[c] == nil { bound[c] = bound[r] }
        if !e[r].note.isEmpty, e[r].note != e[c].note { e[c].note += (e[c].note.isEmpty ? "" : "، ") + e[r].note }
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
            // the father's name occurs below as well: this may be somebody else, see `mayBeFounder`
            let f = key[father(i)]; if !(byName[f] ?? []).isEmpty || (nodesByName[f] ?? []).contains(where: listed) { continue }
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
        below = Array(repeating: [], count: e.count)
        for i in e.indices where up[i] >= 0 { below[up[i]].append(i) }
        let order = e.indices.filter { (e[$0].isReference || !isTable && restated.contains(e[$0].id)) && bound[$0] == nil && !absorbed.contains($0) }.map { ($0, depth($0)) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.map(\.0)
        let tops = e.indices.filter { up[$0] < 0 && bound[$0] == nil && !absorbed.contains($0) }, refs = order.filter { e[$0].isReference }
        // a list of lineages («سعد بن راشد», one below the other) may stand in any order, like a table
        guard isTable || restated.count * 2 > e.filter({ !$0.isReference }).count else { matchText(order); return }
        rows = true; if !matchPaths(tops) { matchRows(refs) }
    }
    /// If every lineage leads up to the same oldest man, and every father in them is listed with exactly that lineage
    /// himself, then lineages are never cut short, and an equal lineage is the same person.
    private mutating func matchPaths(_ tops: [Int]) -> Bool {
        guard let t = tops.first, tops.allSatisfy({ key[$0] == key[t] }), tops.filter(listed).count < 2 else { return false }
        // «علي بن علي»: a son with the name of the oldest man. A lineage that ends with علي may have been cut at the son.
        if e.indices.contains(where: { key[$0] == key[t] && up[$0] >= 0 && up[up[$0]] < 0 && !below[$0].isEmpty }) { return false }
        struct Step: Hashable { let above: Int, key: Int }
        var ids: [Step: Int] = [:], path = Array(repeating: -1, count: e.count), own: [Int: Int] = [:]
        for i in e.indices {
            var line: [Int] = [], x = i; while x >= 0, path[x] < 0 { line.append(x); x = up[x] }
            var above = x >= 0 ? path[x] : -2
            for y in line.reversed() { let s = Step(above: above, key: key[y]); above = ids[s] ?? ids.count; ids[s] = above; path[y] = above }
            if listed(i), own[path[i]] == nil { own[path[i]] = i }
        }
        let fathers = e.indices.filter { !listed($0) }
        guard fathers.contains(where: { up[$0] >= 0 }), fathers.allSatisfy({ up[$0] < 0 || own[path[$0]] != nil }), fathers.allSatisfy({ answers["p\(e[$0].id)"] == nil }) else { return false }
        let top = tops.first(where: listed) ?? t
        for r in fathers where r != top { if up[r] < 0 { absorb(r, into: top) } else if bound[r] == nil, !absorbed.contains(r), let c = own[path[r]] { absorb(r, into: c) } }
        if !listed(top), bound[top] == nil, let c = persons(top, besides: []).all.only { tie(top, c) }
        return true
    }
    /// Every line stands for itself: names with the same father’s name need not be brothers.
    private var rows = false
    private func waits(_ r: Int) -> Bool { rep[r] == r && bound[r] == nil && !absorbed.contains(r) }
    /// Only a mention itself: whoever it turns out to be is listed or in the tree, and is a candidate already.
    private func isEcho(_ c: Int, of r: Int) -> Bool {
        e[c].isReference && bound[c] == nil && (fitsListed(c, besides: r) || (byName[key[c]] ?? []).contains { fit(c, $0) == .whole })
    }
    /// People of the tree who fit a mention and are not one of these nodes already.
    private func persons(_ r: Int, besides nodes: [Int]) -> (all: [Person.ID], others: [Person.ID]) {
        let all = (byName[key[r]] ?? []).filter { fit(r, $0) == .whole }
        let known = nodes.compactMap(willBe); return (all, all.filter { !known.contains($0) })
    }
    /// Several people fit: this becomes a question.
    private mutating func leaveOpen(_ r: Int, _ c: [Candidate]) {
        unclear[r] = true; candidates[r] = c
        guard father(r) >= 0 else { return }
        // the fathers written above him are part of the question now, unless other names hang on them
        var a = father(r), last = r
        while a >= 0, e[a].isReference, bound[a] == nil, !e.indices.contains(where: { $0 != last && rep[$0] == $0 && up[$0] >= 0 && !absorbed.contains($0) && find(up[$0]) == a }) { absorbed.insert(a); last = a; a = father(a) }
        up[r] = -1
    }

    /// Tables: the order of the rows says nothing, the longest lineages come first.
    private mutating func matchRows(_ order: [Int]) {
        var open = order, asked: [Int: [Candidate]] = [:], held: Set<Int> = [], round = 0
        while true {
            var later: [Int] = [], order = open, at = 0, moved = false
            while at < order.count {
                let r = order[at]; at += 1; if !waits(r) { continue }
                // first, so that an answer reaches only the names that were in the question
                order.insert(contentsOf: split(r), at: at)
                if let a = answer(for: r), use(a, for: r) { order.insert(contentsOf: spare, at: at); spare = []; continue }
                order.insert(contentsOf: spare, at: at); spare = []; asked[r] = nil; held.remove(r)
                // «علي بن خالد» fits several men: then this خالد is not known either, but he may be for other names
                let vague = Set(asked.keys).union(held).filter { waits($0) && father($0) == r }
                if !vague.isEmpty {
                    if e.indices.contains(where: { rep[$0] == $0 && father($0) == r && !vague.contains($0) && !absorbed.contains($0) }) {
                        let n = part(vague.sorted(), from: r); order.insert(contentsOf: n, at: at); moved = moved || !n.isEmpty
                    } else { held.insert(r); later.append(r); continue }
                }
                let long = father(r) >= 0
                var whole: [Int] = [], open: [Int] = [], twins: [Int] = []
                for c0 in nodesByName[key[r]] ?? [] {
                    let c = find(c0); if c == r || absorbed.contains(c) || whole.contains(c) || open.contains(c) || twins.contains(c) || isBelow(c, r) || isBelow(r, c) { continue }
                    switch fit(r, node: c) {
                    case .no: break
                    case .open: if listed(c) { open.append(c) }
                    case .whole: if e[c].isReference, father(c) < 0, !long { twins.append(c) } else if !isEcho(c, of: r) { whole.append(c) }
                    }
                }
                let p = persons(r, besides: whole)
                switch whole.count + p.others.count {
                case 0: if let t = twins.min() { merge(r, into: t) } else if open.count == 1, p.all.isEmpty { merge(r, into: open[0]) }
                case 1: if let c = whole.first { merge(r, into: c) } else { tie(r, p.others[0]) }
                default: asked[r] = whole.map { .node($0) } + p.others.map { .person($0) }; later.append(r)
                }
            }
            // what was decided now may decide others
            if !moved && later.count == open.count || round > 20 { open = later; break }
            open = later; round += 1
        }
        for r in open where waits(r) { if let c = asked[r] { leaveOpen(r, c) } }
    }
    /// «علي بن علي» is the father of several rows, and one of his descendants is called «علي بن علي» too. That one
    /// cannot be the father of his own forefather, but of the other rows: the row he descends from gets a father of its own.
    private var parted: Set<Int> = []
    private mutating func split(_ r: Int) -> [Int] {
        var own: [Int] = []
        for c in nodesByName[key[r]] ?? [] where rep[c] == c && c != r && listed(c) && isBelow(c, r) && fit(r, node: c) == .whole {
            var x = c; while father(x) != r { x = father(x) }
            if !own.contains(x), !parted.contains(x) { own.append(x) }
        }
        guard !own.isEmpty else { return [] }
        // all of them («علي | علي» twice): the first keeps this mention
        if !e.indices.contains(where: { rep[$0] == $0 && $0 != r && !own.contains($0) && father($0) == r && !absorbed.contains($0) }) { own.removeFirst() }
        return part(own, from: r)
    }
    /// Each of these names gets a mention of its own.
    private mutating func part(_ names: [Int], from r: Int) -> [Int] {
        names.filter { parted.insert($0).inserted }.map { x in
            let n = copy(r, for: x); up[x] = n; below.append([x]); nodesByName[key[r], default: []].append(n); origin[n] = (r, x); return n
        }
    }
    private var origin: [Int: (node: Int, child: Int)] = [:], spare: [Int] = []
    /// The same mention once more, for one of the names below it.
    private mutating func copy(_ r: Int, for x: Int) -> Int {
        let n = e.count
        e.append(ImportEntry(id: 2_000_000 + e[x].id, name: e[r].name, isReference: true, sex: e[r].sex, passedAway: e[r].passedAway, line: e[x].line))
        key.append(key[r]); rep.append(n); since.append(since[r]); up.append(up[r]); bound.append(nil); unclear.append(false)
        return n
    }

    /// Texts are read as people read them: a name points back to somebody who was introduced before (listed, or as the
    /// father of a list). Only if there is nobody, a man who is listed further down is meant.
    private mutating func matchText(_ order: [Int]) {
        let n = order.enumerated().map { ($1, $0) }.sorted { (e[$0.0].line, $0.1) < (e[$1.0].line, $1.1) }.map(\.0)
        var later: [Int] = [], several: [Int: [Candidate]] = [:], held: Set<Int> = []
        func place(_ r: Int, _ forward: Bool) {
            if listed(r) { again(r); return }
            // «منصور بن سعيد» fits two men: then nothing is said about this سعيد either
            let known = below[r].filter { waits($0) && father($0) == r }
            several[r] = nil; held.remove(r)
            if !known.isEmpty, known.allSatisfy({ several[$0] != nil || held.contains($0) }) { held.insert(r); later.append(r); return }
            let long = father(r) >= 0
            if let a = answer(for: r), use(a, for: r) { return }
            var before: [Int] = [], after: [Int] = [], passing: [Int] = [], open: [Int] = []
            for c0 in nodesByName[key[r]] ?? [] {
                let c = find(c0); if c == r || several[c] != nil || absorbed.contains(c) || before.contains(c) || after.contains(c) || passing.contains(c) || open.contains(c) || isBelow(c, r) || isBelow(r, c) { continue }
                let early = since[c] < since[r]
                switch fit(r, node: c) {
                case .no: break
                case .open: if early || forward, listed(c) || !fitsListed(c, besides: r) { open.append(c) }
                case .whole:
                    if listed(c) || headings.contains(e[c].id) { if early { before.append(c) } else if !isUndecided(c) { after.append(c) } }
                    else if early { passing.append(c) }          // a forefather named inside a lineage
                }
            }
            let p = persons(r, besides: before.isEmpty ? passing + after : before)
            if let c = context, p.all.contains(c), !long { tie(r, c); return }
            var nodes = before
            if nodes.isEmpty, p.others.isEmpty { nodes = !passing.isEmpty ? passing : forward ? after : [] }
            switch nodes.count + p.others.count {
            case 0: if open.count == 1, p.all.isEmpty { merge(r, into: open[0]) } else { later.append(r) }
            case 1: if let c = nodes.first { merge(r, into: c) } else { tie(r, p.others[0]) }
            default: several[r] = nodes.map { .node($0) } + p.others.map { .person($0) }; later.append(r)
            }
        }
        /// «حميد بن خلفان» is listed although حميد already stands among the sons of a خلفان: one man, mentioned twice.
        func again(_ r: Int) {
            var fits: [Int] = []
            for c0 in nodesByName[key[r]] ?? [] { let c = find(c0); if c != r, listed(c), since[c] < since[r], !fits.contains(c), !isBelow(c, r), !isBelow(r, c), father(c) >= 0, fit(r, node: c) == .whole { fits.append(c) } }
            if let c = fits.only { merge(r, into: c, listedToo: true) }
        }
        /// Hangs below a mention that fits several people itself.
        func isUndecided(_ c: Int) -> Bool { var x = c; while x >= 0 { if several[x] != nil { return true }; x = father(x) }; return false }
        for r in n where waits(r) { place(r, false) }
        while true {
            let open = later; later = []
            for r in open where waits(r) { place(r, true) }
            if later.count == open.count { break }
        }
        for r in later where waits(r) { if let c = several[r] { leaveOpen(r, c) } }
    }
    /// The answer to the question about this mention, or to the one its name was in before it got a mention of its own.
    private func answer(for r: Int) -> ImportAnswer? {
        if let a = answers["p\(e[r].id)"] { return a }
        guard let o = origin[r], let a = answers["p\(e[o.node].id)"], members["p\(e[o.node].id)"]?.contains(e[o.child].id) == true else { return nil }
        return a
    }
    /// An answer about a father. False: it does not fit here. It holds for the names that were in the question; any
    /// other name below the same mention is asked on its own.
    private mutating func use(_ a: ImportAnswer, for r: Int) -> Bool {
        if rows, let m = members["p\(e[r].id)"] {
            let rest = e.indices.filter { rep[$0] == $0 && $0 != r && father($0) == r && !absorbed.contains($0) && !m.contains(e[$0].id) }
            if !rest.isEmpty { spare += part(rest, from: r) }
        }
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
        // brothers of one marked list share the question about their father, also those with children
        if context == nil {
            var lists: [Int: [Int]] = [:]
            for t in tops where bound[t] == nil && !unclear[t] && answers["p\(e[t].id)"] == nil && (byName[key[t]] ?? []).isEmpty { if let l = peers[e[t].id] { lists[l, default: []].append(t) } }
            for l in lists.keys.sorted() { let g = lists[l]!; if g.count > 1 { tops.removeAll { g.contains($0) }; bare = bare.map { $0.filter { !g.contains($0) } }.filter { !$0.isEmpty }; bare.append(g) } }
        }
        if family.rootID == nil, bound.allSatisfy({ $0 == nil }), let t = oldestTop(tops), size(t) > 1 || tops.count == 1 || e[t].id == oldest {
            start(t, .root); tops.removeAll { $0 == t }; bare = bare.filter { $0 != [t] }
        }
        for q in either {
            let g = tops.filter { q.children.contains(e[$0].id) }; if g.isEmpty { continue }
            tops.removeAll { g.contains($0) }; bare = bare.map { $0.filter { !g.contains($0) } }.filter { !$0.isEmpty }; bare.append(g)
        }
        for t in tops where bound[t] != nil { align(t, bound[t]!) }
        for t in tops where bound[t] == nil && !(listed(t) && kids[t].isEmpty) { top(t) }
        for g in bare {
            let id = "f\(e[g[0]].id)"
            if let c = context { g.forEach { child($0, of: c) }; continue }
            if let a = answers[id] {
                if case .childOf(let p) = a, family.contains(p) { g.forEach { child($0, of: p) }; continue }
                if case .person(let p) = a, family.contains(p), g.count == 1 { align(g[0], p); continue }
                if case .childOfNew(let n) = a, Letters.hasLetter(n) { newFather(n, g); continue }
                if case .leaveOut = a { for t in g { leave(t) }; continue }
            }
            ask(ImportQuestion(id: id, kind: .fatherMissing, subject: e[g[0]].name, names: g.map { e[$0].name }, lines: lines(g), sharedName: "", count: g.count, choices: eitherChoice(g[0]) ?? founderChoice + (g.count == 1 ? oldestChoice : []), allowsSearch: true, isTable: isTable, entries: g.map { e[$0].id }), g)
        }
        olderForefathers()
        finishSame()
    }
    /// Who begins an empty tree: the one the user chose; in a list of lineages the only man without a father; else the one with most names below him.
    private func oldestTop(_ tops: [Int]) -> Int? {
        if let o = oldest, let t = tops.first(where: { e[$0].id == o }) { return t }
        if rows, let t = tops.filter({ listed($0) }).only, !unclear[t] { return t }
        return tops.filter { !unclear[$0] }.max { (size($0), -$0) < (size($1), -$1) }
    }
    private var oldestChoice: [ImportQuestion.Choice] { family.rootID == nil ? [.init(id: "oldest", title: Text3(ar: "هو أكبر الأجداد", tr: "Ağacın en büyüğü o", en: "He is the oldest ancestor"), answer: .oldest)] : [] }
    /// The user typed the father of these names. In an empty tree he becomes its oldest ancestor.
    private mutating func newFather(_ name: String, _ g: [Int]) {
        let n = e.count
        e.append(ImportEntry(id: 1_000_000 + e[g[0]].id, name: Letters.clean(name), isReference: true, line: e[g[0]].line))
        key.append(keys.id(name)); rep.append(n); up.append(-1); bound.append(nil); unclear.append(false); kids.append(g); since.append(n)
        for t in g { up[t] = n }
        if family.rootID == nil, additions.isEmpty { start(n, .root) } else { top(n) }
    }
    private func eitherChoice(_ t: Int) -> [ImportQuestion.Choice]? {
        guard let q = either.first(where: { $0.children.contains(e[t].id) }) else { return nil }
        return q.fathers.compactMap { id in e.firstIndex { $0.id == id }.map { i in .init(id: "e\(id)", title: text3 { written(find(i), 2, $0) }, answer: .entry(id)) } }
    }
    /// The most likely father of names without one, unless the user looks for another.
    private var founderChoice: [ImportQuestion.Choice] { family.rootID.map { r in let n = family.founder.isEmpty ? family[r]!.name : family.founder; return [.init(id: "root", title: Text3(ar: n, tr: n, en: n), answer: .childOf(r))] } ?? [] }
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
            ask(question(t, .fatherMissing, id, [], extra: founderChoice + oldestChoice), [t]); return
        }
        // children both sides know decide
        let score = persons.map { (overlap(t, $0, 6), $0) }.sorted { $0.0 > $1.0 }
if free.isEmpty, let best = score.first, score.count == 1 && best.0 > 0 || !rows && sameChildren(t, best.1, others: score.dropFirst().map(\.1)) { align(t, best.1); return }
        ask(question(t, .whichPerson, id, score.map { .person($0.1) } + free.map { .node($0) }), [t])
    }
    /// Is the list of children the one this person has in the tree, or the same list with some more names, and nobody
    /// else of his name comes near? One or two common names prove nothing. New names are only added if the children of
    /// the others are known as well: brothers and cousins often give their sons the same names.
    private func sameChildren(_ t: Int, _ p: Person.ID, others: [Person.ID]) -> Bool {
        let mine = Set(kids[t].map { key[$0] })
        func theirs(_ p: Person.ID) -> Set<Int> { Set(family.childIDs(of: p).map { personKey[$0]! }) }
        let a = theirs(p), both = a.intersection(mine).count
        if a == mine, both > 1 { return !others.contains { theirs($0) == mine } }
        return both > 2 && both == min(a.count, mine.count) && others.allSatisfy { let o = theirs($0); return o.isDisjoint(with: mine) && (both == mine.count || !o.isEmpty) }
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
                if m.isEmpty {
                    if let r = mayBeFounder(c, q) {
                        let id = "p\(e[c].id)"
                        if answers[id] == .person(r) { work.append((c, r)); continue }
                        if answers[id] != .different { ask(question(c, .whichPerson, id, [.person(r)], extra: [.init(id: "different", title: Text3(ar: "شخص آخر", tr: "Başka biri", en: "Someone else"), answer: .different)]), [c]); continue }
                    }
                    newChild(c, .under(q), &fresh, q); continue
                }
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
    /// «ناصر بن حمد» with children the oldest ancestor ناصر has too, while the tree does not know who his father was.
    private func mayBeFounder(_ c: Int, _ father: Person.ID) -> Person.ID? {
        guard let r = family.rootID, father != r, key[c] == personKey[r], founderExtra.isEmpty, overlap(c, r, 1) > 1 else { return nil }; return r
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
    private func everybody(_ t: Int) -> [Int] { var o: [Int] = [], s = [t]; while let x = s.popLast() { o.append(x); s += kids[x].reversed() }; return o }
    /// Keeps the names below for later and remembers the question.
    private mutating func ask(_ q: ImportQuestion, _ nodes: [Int]) {
        questions.append(q)
        for t in nodes {
            // fathers above are kept as names only, so that the question can be asked again
            var a = father(t); while a >= 0 { keep(a, reference: true); a = father(a) }
            for x in everybody(t) { keep(x, reference: false) }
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
    /// The lineage as far as it is known, or as it was written if his father is an open question himself.
    private func written(_ i: Int, _ names: Int, _ l: Language) -> String {
        if father(i) >= 0 || bound[i] != nil { return lineage(i, names, l) }
        var a: [String] = [], s: [Sex] = [], x = entries.first { $0.id == e[i].id }
        while let y = x, a.count < names { a.append(y.name); s.append(y.sex ?? .male); x = y.father.flatMap { f in entries.first { $0.id == f } } }
        return a.isEmpty ? lineage(i, names, l) : Lineage.join(a, sexes: s, l)
    }
    private func text3(_ f: (Language) -> String) -> Text3 { Text3(ar: f(.ar), tr: f(.tr), en: f(.en)) }
    private func question(_ t: Int, _ kind: ImportQuestion.Kind, _ id: String, _ c: [Candidate], extra: [ImportQuestion.Choice] = []) -> ImportQuestion {
        let who = e[t].isReference ? kids[t].filter(listed) : [t]; let about = who.isEmpty ? [t] : who
        let persons = c.compactMap { x -> Person.ID? in if case .person(let p) = x { return p } else { return nil } }
        let names = Dictionary(uniqueKeysWithValues: Language.allCases.map { ($0, Lineage.distinct(Array(persons.prefix(30)), in: family, $0)) })
        // titles that look the same get more names, until everybody can be told from the others
        let shown = Array(c.prefix(30)); var more = Array(repeating: 0, count: shown.count)
        func title(_ i: Int, _ l: Language) -> String {
            switch shown[i] {
            case .person(let p): return more[i] == 0 ? names[l]![p] ?? "" : Lineage.text(p, in: family, l, names: 3 + more[i])
            case .node(let n): return written(n, 3 + more[i], l)
            }
        }
        for _ in 0..<12 {
            let twins = Dictionary(grouping: shown.indices) { title($0, .ar) }.values.filter { $0.count > 1 }.joined()
            if twins.isEmpty { break }; for i in twins { more[i] += 1 }
        }
        let choices = ImportQuestion.Choice.distinct(shown.indices.map { i in
            switch shown[i] {
            case .person(let p): return (.init(id: "p\(p)", title: text3 { title(i, $0) }, answer: .person(p)), 0)
            case .node(let n): return (.init(id: "e\(e[n].id)", title: text3 { title(i, $0) }, answer: .entry(e[n].id)), e[n].line)
            }
        }, isTable: isTable)
        // names from separate places may have different fathers; names one below the other under one heading are brothers
        let at = lines(about), apart = at.count > 1 && (rows || at[0] == e[t].line || at[at.count - 1] - at[0] >= at.count)
        let extra = extra + (kind == .whichPerson && apart && choices.count > 1 ? [.init(id: "separate", title: Text3(ar: "ليسوا إخوة، اسأل عن كل اسم", tr: "Kardeş değiller, tek tek sor", en: "Not brothers, ask one by one"), answer: .separate)] : [])
        return ImportQuestion(id: id, kind: kind, subject: lineage(about[0], 2, family.language), names: about.map { e[$0].name }, lines: lines(about), sharedName: e[t].name, count: c.count, choices: choices + extra, allowsSearch: true, isTable: isTable, entries: about.map { e[$0].id })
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

extension Array { var only: Element? { count == 1 ? self[0] : nil } }
