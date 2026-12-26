import Foundation

/// Finds the place of every imported name.
///
/// 1. Mentions of the same man inside the list become one node (a heading «أبناء راشد» and the راشد listed before).
/// 2. The tops of the list are tied to the tree: by the whole lineage, or by children both sides know.
/// 3. From there downwards names are compared child by child.
/// Wherever more than one person fits, a question is asked and the names below wait for the answer.
struct Solver {
    let entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool, peers: [Int: Int], either: [ImportReading.Either]
    /// Lines that hold no names; they do not separate the lines around them. Nil: names that waited, they are no list.
    let passed: Set<Int>?
    private var headings: Set<Int>, restated: Set<Int>, others: Set<Int>
    // result
    var additions: [ImportProposal.NewPerson] = [], updates: [ImportProposal.Update] = [], groups: [ImportProposal.Group] = [], questions: [ImportQuestion] = []
    var there: [Int: Person.ID] = [:], waiting: [ImportEntry] = [], known: [String] = [], leftOut: Set<Int> = [], rootLinks: [Int: Person.ID] = [:]

    /// Fathers the user chose among the names of the import, and the man he called the oldest.
    var fathers: [Int: Int] = [:], oldest: Int?
    /// The names that were in an answered question.
    var members: [String: [Int]] = [:]
    /// See `ImportReading.meant`.
    var meant: [Int: Int] = [:]
    private var hinted: [Int: Int] = [:]
    /// See `ImportReading.rank`.
    var rank: [Int: Int] = [:]
    /// See `ImportReading.fathersFirst`.
    var fathersFirst = false
    /// See `ImportReading.steps`.
    var steps: [Int: Int] = [:]
    // one node per entry; merged nodes point to their representative
    private var e: [ImportEntry]
    private var key: [Int] = [], up: [Int] = [], rep: [Int] = [], kids: [[Int]] = []
    private var bound: [Person.ID?] = [], unclear: [Bool] = [], candidates: [Int: [Candidate]] = [:], absorbed: Set<Int> = []
    private enum Candidate: Hashable { case person(Person.ID), node(Int) }
    private enum Fit { case no, open, whole }
    /// New people by their place and name, so that nobody gets the same child twice.
    private var placed: [ImportProposal.Place: [Int: Int]] = [:], done: Set<Int> = []
    // the tree
    private var keys = KeyCache(), personKey: [Person.ID: Int] = [:], byName: [Int: [Person.ID]] = [:], founderExtra: [Int] = []
    private var nodesByName: [Int: [Int]] = [:]
    /// Older forefathers named above the oldest ancestor of the tree: lowest node.
    private var above: Int?

    init(entries: [ImportEntry], family: Family, context: Person.ID?, answers: [String: ImportAnswer], isTable: Bool, peers: [Int: Int] = [:], either: [ImportReading.Either] = [], headings: Set<Int> = [], restated: Set<Int> = [], others: Set<Int> = [], passed: Set<Int>? = []) {
        self.passed = passed; self.headings = headings; self.restated = restated; self.others = others
        self.peers = peers; self.either = either.filter { !$0.children.isEmpty }
        self.entries = entries; self.family = family; self.context = context.flatMap { family.contains($0) ? $0 : nil }; self.answers = answers; self.isTable = isTable; e = entries
    }

    // MARK: basics
    private func find(_ i: Int) -> Int { var i = i; while rep[i] != i { i = rep[i] }; return i }
    private func father(_ i: Int) -> Int { let f = up[find(i)]; return f < 0 ? -1 : find(f) }
    /// «أحفاد حسن: حسن»: a grandson is below him, too.
    private func isBelow(_ a: Int, _ b: Int) -> Bool {
        var x = a, old = false
        while x >= 0 { var f = father(x); if f < 0, !old, let g = e[x].grandfather, g >= 0, let i = at[g] { old = true; f = find(i) }; if f == b { return true }; x = f }
        return false
    }
    private func listed(_ i: Int) -> Bool { !e[i].isReference }

    mutating func run() {
        guard !e.isEmpty else { return }
        prepare()
        for (r, c) in meant.sorted(by: { $0.key < $1.key }) { if let i = at[r].map(find), let k = at[c].map(find), i != k, !isBelow(i, k), !isBelow(k, i) {
            // the tree knows somebody of that name as well: decided in `matchText`, where both are looked at
            if !isTable, context == nil, father(i) < 0, bound[k] == nil, (byName[key[i]] ?? []).contains(where: { $0 != family.rootID }) { hinted[i] = k } else { absorb(i, into: k) }
        } }
        tieFounder()
        mergeMentions()
        buildKids()
        placeTops()
    }

    private mutating func prepare() {
        typed()
        at = Dictionary(e.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        key = e.map { keys.id($0.name) }; rep = Array(e.indices); since = rep; bound = e.map { p in p.person.flatMap { family.contains($0) ? $0 : nil } }; unclear = Array(repeating: false, count: e.count)
        up = e.map { x in x.father.flatMap { at[$0] } ?? -1 }
        for i in e.indices where e[i].isReference && answers["p\(e[i].id)"] == .separate {
            let m = members["p\(e[i].id)"]; for c in e.indices where up[c] == i && (m?.contains(e[c].id) ?? true) { let n = copy(i, for: c); up[c] = n }
        }
        for (c, f) in fathers { if let i = at[c], let k = at[f] { up[i] = k } }
        for q in either { if case .entry(let id)? = q.children.compactMap({ answers["f\($0)"] }).first, q.fathers.contains(id), let f = at[id] { for c in q.children { if let i = at[c], up[i] < 0 { up[i] = f } } } }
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
        for (q, a) in answers where "fhn".contains(q.first ?? " ") { for i in about(q) where q.first == "n" || sayings[i] == nil { sayings[i] = a } }
        namedAgain()
        speaksOf()
        rowOfFounder()
        surnames()
        for i in e.indices { nodesByName[key[i], default: []].append(i) }
    }
    private var at: [Int: Int] = [:]
    /// The names an answer is about.
    private func about(_ q: String) -> [Int] { q.hasPrefix("p") ? Int(q.dropFirst()).map { [$0] } ?? [] : members[q] ?? Int(q.dropFirst()).map { [$0] } ?? [] }
    /// A father whose name the user typed stands in the list from now on as if he had been written above his children: he may be in the tree, in the list, or new.
    private mutating func typed() {
        for (q, a) in answers.sorted(by: { $0.key < $1.key }) {
            guard case .childOfNew(let t) = a, Letters.hasLetter(t) else { continue }
            let g = e.indices.filter { about(q).contains(e[$0].id) }; guard let first = g.first else { continue }
            var names = [""]; for w in Letters.clean(t).split(separator: " ") { if !names.last!.isEmpty, Words.sonJoin.contains(Letters.fold(String(w))) { names.append("") } else { names[names.count - 1] += (names.last!.isEmpty ? "" : " ") + w } }
            // a grandson’s father is a son of the grandfather
            var f = e[first].grandfather.flatMap { id in id < 0 ? nil : id }
            for (n, name) in names.enumerated().reversed() where !name.isEmpty {
                let id = 3_000_000 + e[first].id + n * 10_000_000; e.append(ImportEntry(id: id, name: name, isReference: true, father: f, line: e[first].line)); f = id
            }
            for i in g { e[i].father = f; e[i].grandfather = nil }
        }
    }

    /// What was answered about a name without a father, alone or together with others.
    private var sayings: [Int: ImportAnswer] = [:]
    private func said(_ i: Int) -> ImportAnswer? { sayings[e[i].id] }

    // MARK: 0. how the list begins
    /// «سالم» alone on a line with «الأولاد: …» below it, although he was listed before: a heading, no second سالم.
    private mutating func namedAgain() {
        guard passed != nil, !isTable else { return }
        struct Child: Hashable { let father: Int, key: Int }
        let fathers = Set(up); var before: Set<Int> = [], below: Set<Child> = [], names: [String] = []
        for i in e.indices where listed(i) && !others.contains(e[i].id) {
            // "1- Ali Kaya", and further down "Ali" with his children: see `surnames`
            let n = Letters.key(e[i].name); if fathers.contains(i), up[i] < 0, !before.contains(key[i]), names.filter({ $0.hasPrefix(n + " ") }).count == 1 { e[i].isReference = true; headings.insert(e[i].id); continue }
            if !fathers.contains(i) { names.append(n) }
            if fathers.contains(i), up[i] < 0 ? before.contains(key[i]) : below.contains(Child(father: up[i], key: key[i])) { e[i].isReference = true; headings.insert(e[i].id); continue }
            if !fathers.contains(i) { before.insert(key[i]); below.insert(Child(father: up[i], key: key[i])) }
        }
    }
    /// «- Ali Kaya» and further down "Ali'nin oğlu Can": the first name with or without the name of the family is the same man, if only one fits.
    private mutating func surnames() {
        guard passed != nil, !isTable, e.contains(where: { $0.isReference }) else { return }
        var name: [Int: String] = [:]; for p in family.allPeople { name[personKey[p.id]!] = Letters.key(p.name) }
        for i in e.indices { name[key[i]] = Letters.key(e[i].name) }
        var short: [Int: (first: String, last: String)] = [:], often: [String: Int] = [:]
        for (k, n) in name { if let c = n.lastIndex(of: " ") { short[k] = (String(n[..<c]), String(n[n.index(after: c)...])) } }
        guard !short.isEmpty else { return }
        for (_, n) in short { often[n.last, default: 0] += KnownNames.isDouble(n.first, n.last) ? 0 : 1 }
        // "İsmail Kaya / Ali Kaya": Kaya can be a first name, too, but not for both; two Arabic names may well end with the same father
        let title = Set(Letters.words(family.title)); func isSurname(_ s: String) -> Bool { !["ما", "لا", "لم", "مو"].contains(s) && (title.contains(s) || !KnownNames.isKnown(s) || often[s]! > (Letters.hasArabic(s) ? 2 : 1) || TurkishWords.surnames.contains(s)) }
        let there = Set(e.indices.filter { listed($0) || headings.contains(e[$0].id) }.map { key[$0] }).union(byName.keys), listedToo = Set(e.indices.filter(listed).map { key[$0] }).union(byName.keys)
        var long: [String: [Int]] = [:]; for k in listedToo { if let n = short[k], isSurname(n.last) { long[n.first, default: []].append(k) } }
        let byText = Dictionary(name.map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        for i in e.indices where e[i].isReference && !listedToo.contains(key[i]) {
            guard let n = name[key[i]] else { continue }
            if let k = long[n]?.only { key[i] = k } else if let s = short[key[i]], isSurname(s.last), let k = byText[s.first], there.contains(k), listedToo.contains(k) { key[i] = k }
        }
    }
    /// The man of the first line, if he is the oldest ancestor of the tree or the one whose page is open.
    private var head: Int?, headAsked: (node: Int, persons: [Person.ID])?
    /// People type the oldest ancestor on the first page and then paste the list, which begins with that same man: «راشد», "Mustafa Karaduman". He is no son of his own;
    /// the names below him are his children (`belowHead`).
    private mutating func speaksOf() {
        guard passed != nil, !isTable, let p = context ?? family.rootID, up[0] < 0, bound[0] == nil, isName(e[0].name, of: p) else { return }
        // «محمد مات صغير»: nobody who has children, so this is a son with the same name
        if listed(0), !e.indices.contains(where: { up[$0] == 0 }), ArabicRemarks.saysYoung(e[0].note), answers["p\(e[0].id)"] != .person(p) { return }
        let k = personKey[p]!, mine = Set(family.childIDs(of: p).map { personKey[$0]! }), others = (byName[k] ?? []).filter { $0 != p }
        func father(_ i: Int) -> Int? { up[i] < 0 ? nil : key[up[i]] == key[0] || key[up[i]] == k ? k : key[up[i]] }
        // his children, as far as they are written: below him, «سالم بن راشد», or on the lines after a name that stands alone
        let own = e.indices.contains { up[$0] == 0 }, alone = listed(0) && !own && !e.indices.dropFirst().contains { e[$0].line == e[0].line }
        let below = Set(e.indices.dropFirst().filter { father($0) == k || alone && up[$0] < 0 }.map { key[$0] })
        guard own || !listed(0) || alone else { return }
        if case .person(let x)? = answers["p\(e[0].id)"] { if alone, family.contains(x) { begin(x) }; return }
        if alone, answers["p\(e[0].id)"] == .different || context != nil && e.count == 1 { return }
        // the tree says who he is as soon as it knows the names below him
        let same = !below.isDisjoint(with: mine) && others.allSatisfy { x in !family.childIDs(of: x).contains { below.contains(personKey[$0]!) } }
        let both = mine.intersection(below).count, sure = same && (both > 1 && (both == mine.count || both == below.count) || mine == below && e.contains { $0.father != nil && $0.father != e[0].id })
        if sure || others.isEmpty && (!alone || context != nil || mine.isEmpty || same || below.isEmpty || e.indices.contains { up[$0] >= 0 && father($0) == k }) { begin(p) }
        else if alone { headAsked = (0, [p] + others) }
    }
    /// Tables: the row of the oldest ancestor, with an empty cell for his father, is he himself.
    private mutating func rowOfFounder() {
        guard isTable, context == nil, let r = family.rootID, let i = e.indices.filter({ listed($0) && up[$0] < 0 && isName(e[$0].name, of: r) }).only, bound[i] == nil, e[i].grandfather == nil, answers["p\(e[i].id)"] == nil, said(i) == nil else { return }
        bound[i] = r; key[i] = personKey[r]!
    }
    private mutating func begin(_ p: Person.ID) { head = 0; bound[0] = p; key[0] = personKey[p]! }
    /// The same name, or the same with the name of the family behind it.
    private func isName(_ n: String, of p: Person.ID) -> Bool {
        let a = Letters.key(n), b = Letters.key(family[p]!.name); if a == b { return true }
        let short = min(a.count, b.count) == a.count ? a : b, long = short == a ? b : a
        return long.hasPrefix(short + " ") && long.dropFirst(short.count + 1).split(separator: " ").allSatisfy { !KnownNames.isKnown(String($0)) }
    }
    /// The man of the first line, when his forefathers are written behind his name.
    private func headWithFather() -> Int? {
        guard passed != nil, !isTable, !rows, let i = e.indices.first(where: listed), restated.contains(e[i].id), e[i].line == e[0].line, !e.indices.contains(where: { $0 > i && e[$0].line == e[i].line }) else { return nil }
        return find(i)
    }
    /// The names on the lines after the first one, as long as nothing comes in between: an empty line may only stand below the first line and before a father with his children.
    private mutating func belowHead(_ t: Int, _ tops: [Int]) -> [Int] {
        guard listed(t), !e.indices.contains(where: { up[$0] == t && listed($0) }) else { return [] }
        var o: [Int] = [], seen: Set<Int> = [key[t]]
        // only names on their own line and headings, no father who is just named in «علي بن محمد»
        for x in tops where x > t && x < entries.count && (listed(x) || headings.contains(e[x].id)) {
            if bound[x] != nil || unclear[x] || e[x].grandfather != nil || either.contains(where: { $0.children.contains(e[x].id) }) || said(x) != nil { continue }
            let gap = (entries[x - 1].line + 1..<max(entries[x - 1].line + 1, e[x].line)).contains { !(passed ?? []).contains($0) }
            // every name after an empty line: that is only the way the list is written
            let apart = e[x].line - entries[x - 1].line, even = apart == e[o.first ?? x].line - e[t].line && zip(o.dropFirst(), o).allSatisfy { e[$0].line - e[$1].line == apart }
            if gap && !even && !o.isEmpty && kids[x].isEmpty || !seen.insert(key[x]).inserted { break }
            // «علي بن محمد» in between: the list goes on with other people
            if ((o.last ?? t) + 1..<x).contains(where: { i in listed(i) && find(i) != t && !isBelow(i, t) && !o.contains { find(i) == $0 || isBelow(i, $0) } }) { break }
            o.append(x)
        }
        return o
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
        if !e[r].note.isEmpty, e[r].note != e[c].note { e[c].note = Letters.noted(e[c].note, e[r].note) }
        if e[c].isReference && !e[r].isReference { e[c].isReference = false }
    }
    /// Ties a node to a person, and the fathers named above him to that person's fathers.
    private mutating func tie(_ i: Int, _ p: Person.ID) {
        var a = find(i), q: Person.ID? = p
        while a >= 0 { if let x = q { bound[a] = x; unclear[a] = false; candidates[a] = nil; q = family[x]?.father } else { absorbed.insert(a) }; a = father(a) }
    }

    /// «حمد بن راشد» in the list is the oldest ancestor of the tree, although راشد himself is not in the tree.
    private mutating func tieFounder() {
        guard let r = family.rootID, let k = personKey[r], answers["above"] != .childOf(r) else { return }
        let first = e.indices.first(where: listed)
        for i in nodesByName[k] ?? [] where rep[i] == i && bound[i] == nil && father(i) >= 0 {
            // the father's name occurs below as well: this may be somebody else, see `mayBeFounder`
            let f = key[father(i)]; if !(byName[f] ?? []).isEmpty || (nodesByName[f] ?? []).contains(where: listed) { continue }
            var a = father(i), x = 0
            while a >= 0, x < founderExtra.count, founderExtra[x] == key[a] { a = father(a); x += 1 }
            if a < 0, x > 0 { cut(i, r) }                                                                         // all names agree with the plate
            // «محمد: راشد», «Ali oğlu Ahmet» further down: a grandson with the name of his grandfather is as likely
            else if x == 0, !isTable, listed(i), i != first || !restated.contains(e[i].id), overlap(i, r, 6) == 0 { continue }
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
        writtenTwice()
        let order = e.indices.filter { (e[$0].isReference || !isTable && restated.contains(e[$0].id)) && bound[$0] == nil && !absorbed.contains($0) }.map { ($0, depth($0)) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.map(\.0)
        let tops = e.indices.filter { up[$0] < 0 && bound[$0] == nil && !absorbed.contains($0) }, refs = order.filter { e[$0].isReference }
        // a list of lineages («سعد بن راشد», one below the other) may stand in any order, like a table
        guard isTable || restated.count * 2 > e.filter({ !$0.isReference }).count else { matchText(order); return }
        rows = true; if !matchPaths(tops) { matchRows(refs) }
    }
    /// The whole list once more further down (pasted twice, or sent again with news): it begins like the first time, and every father with the same children is the one he was before.
    private mutating func writtenTwice() {
        guard passed != nil, !isTable else { return }
        var heads: [(node: Int, line: [Int], kids: [Int])] = [], n: [Int: Int] = [:]
        for i in e.indices where listed(i) && up[i] >= 0 {
            if let k = n[up[i]] { heads[k].kids.append(key[i]); continue }
            var line: [Int] = [], x = up[i]; while x >= 0 { line.append(key[x]); x = up[x] }
            n[up[i]] = heads.count; heads.append((up[i], line, [key[i]]))
        }
        func repeats(_ j: Int, _ k: Int) -> Bool { heads[j].line == heads[k].line && Set(heads[k].kids).isSubset(of: heads[j].kids) }
        // every father of the first time comes again, in the same order: a single one may be a namesake whose sons have the same names
        guard let b = heads.indices.dropFirst().first(where: { repeats($0, 0) }), heads[..<b].reduce(0, { $0 + $1.kids.count }) > (b == 1 ? 1 : 2), b > 1 || !heads[0].kids.contains(heads[0].line[0]) else { return }
        var pairs: [(Int, Int)] = []
        for j in b..<heads.count where pairs.count < b && repeats(j, pairs.count) { pairs.append((j, pairs.count)) }
        guard pairs.count == b else { return }
        for (j, k) in pairs {
            let a = heads[j].node, b = heads[k].node; if find(a) != find(b), !isBelow(a, b), !isBelow(b, a) { absorb(find(a), into: find(b)) }
            for c in below[a] { if let d = below[b].first(where: { key[$0] == key[c] }), find(c) != find(d) { absorb(find(c), into: find(d)) } }
        }
    }
    /// If every lineage leads up to the same oldest man, and every father in them is listed with exactly that lineage
    /// himself, then lineages are never cut short, and an equal lineage is the same person.
    private mutating func matchPaths(_ tops: [Int]) -> Bool {
        guard meant.isEmpty, let t = tops.first, tops.allSatisfy({ key[$0] == key[t] }), tops.filter(listed).count < 2 else { return false }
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
        // in a text a name points back to somebody who was introduced before, as long as there is one
        var open = order, asked: [Int: [Candidate]] = [:], held: Set<Int> = [], round = 0; downwards = !isTable && !order.contains(where: listedOnlyLater); var back = downwards
        if !isTable { onlyOnes(order) }
        let more = openCircles(order); open += more
        if isTable, !more.isEmpty { open = open.enumerated().map { ($0, $1, depth($1)) }.sorted { ($1.2, $0.0) < ($0.2, $1.0) }.map(\.1) }
        if back { open = order.enumerated().sorted { (e[$0.element].line, $0.offset) < (e[$1.element].line, $1.offset) }.map(\.element) }
        while true {
            var later: [Int] = [], order = open, at = 0, moved = false
            while at < order.count {
                let r = order[at]; at += 1; if !waits(r) || elders.contains(r) { continue }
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
                var whole: [Int] = [], open: [Int] = [], twins: [Int] = [], eldest: [Int] = []
                for c0 in nodesByName[key[r]] ?? [] {
                    let c = find(c0); if c == r || absorbed.contains(c) || eldest.contains(c) || whole.contains(c) || open.contains(c) || twins.contains(c) || isBelow(c, r) || isBelow(r, c) || isTooYoung(c, for: r) { continue }
                    if elders.contains(c) { if !isTooOld(c, for: r), fit(r, node: c) != .no { if long, !rings.contains(c), father(c) < 0 { eldest.append(c) } else { whole.append(c) } }; continue }
                    if listed(c), let n = near[r], !n.contains(c) { continue }
                    switch fit(r, node: c) {
                    case .no: break
                    case .open: if listed(c) { open.append(c) }
                    case .whole: if e[c].isReference, father(c) < 0, !long, isTable || !headings.contains(e[c].id) { if isTable || asked[c] == nil { twins.append(c) } } else if back && since[c] < since[r] || !isEcho(c, of: r) { whole.append(c) }
                    }
                }
                if whole.isEmpty { whole = eldest }          // «سالم بن خالد» is the oldest سالم only if nobody of the list is called so
                if back { whole = whole.filter { since[$0] < since[r] }; if case let sure = whole.filter({ !isEcho($0, of: r) }), !sure.isEmpty { whole = sure } }
                whole = olderOnes(r, whole, twins); if isTable, !long { whole = oldest(r, whole) }
                let p = persons(r, besides: whole)
                if back, p.all.isEmpty, !(whole + twins).contains(where: { since[$0] < since[r] }) { later.append(r); continue }
                switch whole.count + p.others.count {
                case 0: if let t = twins.min() { merge(r, into: t) } else if open.count == 1, p.all.isEmpty { merge(r, into: open[0]) }
                case 1: if let c = whole.first { merge(r, into: c) } else { tie(r, p.others[0]) }
                default: asked[r] = whole.map { .node($0) } + p.others.map { .person($0) }; later.append(r)
                }
            }
            if back { back = false; let left = Set(later); open = order.filter(left.contains) + later.filter { !order.contains($0) }; continue }
            // what was decided now may decide others
            if !moved && later.count == open.count || round > 20 { open = later; break }
            open = later; round += 1
        }
        for r in open where waits(r) { if let c = asked[r] { leaveOpen(r, c) } }
    }
    /// The list goes from the fathers down to the sons: every father who is listed at all stands above his children. Otherwise the order says nothing.
    private var downwards = false
    private func listedOnlyLater(_ r: Int) -> Bool {
        guard waits(r), e[r].isReference else { return false }
        let all = (nodesByName[key[r]] ?? []).filter { $0 != r && e[$0].line != e[r].line && fit(r, node: $0) == .whole }
        guard all.contains(where: listed), !all.contains(where: { since[$0] < since[r] }) else { return false }
        // «خليفة بن حمد», later «حمد بن خليفة»: that is his grandson, the list still goes downwards. Only the forefathers of the first man need no line of their own.
        func line(_ i: Int) -> [Int] { var o: [Int] = [], x = i; while x >= 0 { o.append(key[x]); x = father(x) }; return o }
        guard let first = e.indices.first(where: listed), case let mine = line(r), line(first).dropFirst().suffix(mine.count) == mine[...] else { return true }
        return !all.filter(listed).allSatisfy { c in
            var open = [c], seen: Set<Int> = [c]
            while let x = open.popLast() {
                let f = father(x); if f < 0 { continue }; if key[f] == key[r] { return true }
                for m in father(f) >= 0 ? [f] : (nodesByName[key[f]] ?? []).filter({ since[$0] < since[c] && father($0) >= 0 }) where seen.insert(m).inserted { open.append(m) }
            }
            return false
        }
    }
    /// Fathers who are not listed themselves: only their name stands in the list a second time, for one of their descendants.
    private var elders: Set<Int> = []
    /// Those who may stand anywhere in a circle of fathers.
    private var rings: Set<Int> = []
    private func year(_ i: Int) -> Int? { e[i].birth.map { $0.approximateDay / 365 } }
    private func sons(_ r: Int) -> [Int] { below[r].filter { rep[$0] == $0 && father($0) == r && !absorbed.contains($0) } }
    private func isTooYoung(_ c: Int, for r: Int) -> Bool { guard listed(c), let y = year(c) else { return false }; return sons(r).contains { x in year(x).map { y + 8 > $0 } ?? false } }
    private func isTooOld(_ elder: Int, for r: Int) -> Bool { let a = sons(elder).compactMap(year), b = sons(r).compactMap(year); return a.contains { x in b.contains { abs($0 - x) > 45 } } }
    /// Nobody is older than his father, and nobody is his own forefather. «فهد | سالم», «سالم | راشد», «راشد | حمد», «حمد | سالم»: the fathers run in a circle, so one سالم is another man, above all of them.
    private mutating func openCircles(_ order: [Int]) -> [Int] {
        var more: [Int] = [], men: [Int: [Int]] = [:]; for i in e.indices where rep[i] == i && listed(i) { men[key[i], default: []].append(i) }
        func isOpen(_ r: Int) -> Bool { waits(r) && e[r].isReference && father(r) < 0 && (isTable || !headings.contains(e[r].id)) && !elders.contains(r) && answer(for: r) == nil && (byName[key[r]] ?? []).isEmpty }
        for r in order where isOpen(r) {
            guard let m = men[key[r]], m.allSatisfy({ year($0) != nil }) else { continue }
            let old = sons(r).filter { x in year(x).map { y in m.allSatisfy { year($0)! + 8 > y } } ?? false }; if old.isEmpty { continue }
            if old.count == sons(r).count { if let k = elders.first(where: { key[$0] == key[r] && !isTooOld($0, for: r) }) { absorb(r, into: k); below[k] += below[r] } else { elders.insert(r) } } else if let n = part([old[0]], from: r).first { more.append(n); elders.insert(n); for x in old.dropFirst() where parted.insert(x).inserted { up[x] = n; below[n].append(x) } }
        }
        guard isTable else { return more }
        for l in men.keys { men[l]!.sort { (e[$0].line, $0) < (e[$1].line, $1) } }
        // the men with this father's name of whom the row does not say that they are sons of somebody else
        func fits(_ r: Int) -> [Int] { let g = father(r); return (men[key[r]] ?? []).filter { c in g < 0 || father(c) < 0 || key[father(c)] == key[g] } }
        // this one has no row of his own
        func old(_ r: Int) {
            guard (byName[key[r]] ?? []).isEmpty else { return }
            if father(r) < 0, let k = elders.first(where: { key[$0] == key[r] && father($0) < 0 && !isTooOld($0, for: r) }) { absorb(r, into: k); below[k] += below[r] } else { elders.insert(r) }
        }
        let refs = e.indices.filter { waits($0) && e[$0].isReference }
        // Whoever has only one possible father shows how the table runs. One or two of them stand on the same side by chance.
        func comesFrom(_ c: Int, _ x: Int, _ way: [Int]) -> Bool {
            let f = father(c); if f == x { return true }; if f < 0 || way.count > 9 { return false }; if listed(f) { return comesFrom(f, x, way + [c]) }
            let m = fits(f).filter { $0 != c }; return !m.isEmpty && m.count < 5 && (byName[key[f]] ?? []).isEmpty && m.allSatisfy { $0 == x || !way.contains($0) && comesFrom($0, x, way + [c]) }
        }
        func isClear(_ way: Bool) -> Bool {
            var chance = 1.0, n = 0, names: Set<Int> = []
            for r in refs where !(men[key[r]] ?? []).isEmpty && (byName[key[r]] ?? []).isEmpty {
                let m = fits(r); var groups: [[Int]: Int] = [:]; if m.isEmpty { continue }
                for x in sons(r).prefix(30) where listed(x) {
                    n += m.count; if n > 100_000 { return true }; var l = m.filter { $0 != x && !comesFrom($0, x, []) }; if l.isEmpty { l = m }
                    if l.contains(where: { way ? e[$0].line < e[x].line : e[$0].line > e[x].line }) { groups[l, default: 0] += 1 }
                }
                for (l, k) in groups { chance *= Double(l.count + k) / Double(l.count); names.insert(key[r]) }; if names.count > 1, chance > 3 { return true }
            }
            return false
        }
        // «الجيل | الاسم | الأب»: he stands one generation above his son
        let apart = steps.isEmpty ? [] : refs.flatMap { r -> [Int] in guard let c = fits(r).only, let n = steps[e[c].id] else { return [] }; return sons(r).compactMap { steps[e[$0].id].map { $0 - n } } }
        let stair = apart.contains(1) && apart.allSatisfy { $0 < 2 } ? 1 : apart.contains(-1) && apart.allSatisfy { $0 > -2 } ? -1 : 0
        let way = falls(), down = way.flatMap { $0 && fathersFirst || isClear($0) ? $0 : nil }
        for r in refs where waits(r) {
            let own = sons(r), m = fits(r); if own.isEmpty || men[key[r]] == nil { continue }
            let few = own.count * m.count < 200_000
            // everybody who can be the father of this one: he stands on the right side of him, not below him, and he had the age
            func fathers(_ x: Int) -> [Int] {
                if stair != 0, let n = steps[e[x].id] { return m.filter { $0 != x && steps[e[$0].id].map { $0 == n - stair } ?? true } }
                let l = row(x, down ?? true), side = down.map { d in d ? m.prefix { e[$0].line <= l } : m.drop { e[$0].line < l } } ?? m[...]; guard few else { return [side.count] }
                return side.filter { c in c != x && !isBelow(c, x) && (year(x).flatMap { y in year(c).map { (8...85).contains(y - $0) } } ?? true) }
            }
            var groups: [[Int]: [Int]] = [:], all: [[Int]] = []; for x in own { let f = fathers(x); if groups[f] == nil { all.append(f) }; groups[f, default: []].append(x) }
            for (n, f) in all.enumerated() {
                let q = n == 0 && answers["p\(e[r].id)"] != .separate ? r : group(groups[f]!, from: r); if q != r { more.append(q) }; near[q] = Set(few ? f : down == nil ? m : Array(down! ? m.prefix(f[0]) : m.suffix(f[0])))
                if near[q]!.isEmpty { old(q) }
                if q != r, answers["p\(e[q].id)"] == .separate, near[q]!.count > 1 { for x in groups[f]! { let c = copy(q, for: x); up[x] = c; below.append([x]); nodesByName[key[r], default: []].append(c); more.append(c) }; below[q] = [] }
            }
        }
        if down == nil {
            let now = unlisted(true); for k in unlisted(false).sorted() {
                if let n = elders.first(where: { key[$0] == k && father($0) < 0 }) { if now.contains(k) || answers.values.contains(.entry(e[n].id)) { rings.insert(n) }; continue }
                guard let r = refs.first(where: { key[$0] == k }) else { continue }
                let n = copy(r, for: r); if up[n] >= 0 { below[up[n]].removeLast(); up[n] = -1 }; e[n].id = 50_000_000 + k; e[n].line = 0; at[e[n].id] = n; below.append([]); nodesByName[k, default: []].append(n)
                if now.contains(k) || answers.values.contains(.entry(e[n].id)) { elders.insert(n); rings.insert(n) } else { absorbed.insert(n) }
            }
        }
        return more
    }
    /// The people who may be the father behind a name, as far as the order of the rows and the years tell. Nil: everybody of that name.
    private var near: [Int: Set<Int>] = [:]
    private func row(_ x: Int, _ first: Bool) -> Int { listed(x) || below[x].isEmpty ? e[x].line : below[x].map { row($0, first) }.reduce(first ? .max : .min) { first ? min($0, $1) : max($0, $1) } }
    /// These names get a mention of their father of their own.
    private mutating func group(_ names: [Int], from r: Int) -> Int {
        let n = copy(r, for: names[0]); at[e[n].id] = nil; e[n].id += 38_000_000; at[e[n].id] = n; for x in names { up[x] = n }; below[r].removeAll(where: names.contains); below.append(names); nodesByName[key[r], default: []].append(n); origin[n] = (r, names[0]); return n
    }
    /// Do the rows go from the fathers down to the sons (true), or from the sons up to the fathers (false)? Then everybody who is listed stands on that side of all his sons; if he does not, he is a descendant with the
    /// same name, and the father has no row. Nil: the order says nothing.
    private func falls() -> Bool? {
        struct Man: Hashable { let key: Int, father: Int }          // -1: whoever his father is, -2: his father is not written
        let rows = e.indices.filter { rep[$0] == $0 && listed($0) }.sorted { (e[$0].line, $0) < (e[$1].line, $1) }
        /// How many fathers would have no row of their own, the oldest ones included; nil: the rows do not go this way.
        func check(_ down: Bool) -> Int? {
            // who is on top of a man: the name of one who has no row, or somebody listed (< -9). 0: several
            var met: [Man: Int] = [:], top: [Int: Int] = [:], from: [Int: [Int]] = [:], late: [(Int, Man)] = [], all: [Man: [Int]] = [:]
            func both(_ a: Int?, _ b: Int?) -> Int? { a == nil ? b : b == nil || a == b ? a : 0 }
            for c in down ? rows : rows.sorted(by: { (-e[$0].line, $0) < (-e[$1].line, $1) }) {
                var r = father(c), mine: Int? = r < 0 ? -10 - c : nil
                while mine == nil {
                    if listed(r) { mine = top[r] ?? 0; from[c] = [r]; break }; if !(byName[key[r]] ?? []).isEmpty { mine = 0; break }          // he may be somebody of the tree
                    let g = father(r), men = g < 0 ? [Man(key: key[r], father: -1)] : [Man(key: key[r], father: key[g]), Man(key: key[r], father: -2)]
                    if let t = men.reduce(nil, { both($0, met[$1]) }) { mine = t; from[c] = Array(men.flatMap { all[$0] ?? [] }.prefix(9)) } else { for m in men { late.append((c, m)) }; if g < 0 { mine = key[r] + 1 } else { r = g } }
                }
                top[c] = mine; let f = father(c)
                for m in [Man(key: key[c], father: -1), Man(key: key[c], father: f < 0 ? -2 : key[f])] { met[m] = both(met[m], mine); if all[m]?.count ?? 0 < 9 { all[m, default: []].append(c) } }
            }
            func descends(_ x: Int, _ c: Int, _ n: Int) -> Bool { x == c || n < 40 && from[x].map { $0.count < 9 && !$0.isEmpty && $0.allSatisfy { descends($0, c, n + 1) } } ?? false }
            // «| سالم»: the oldest one has a row, so this is no other one above him
            if late.contains(where: { $0.1.father == -1 && met[$0.1] != nil }), rows.contains(where: { father($0) < 0 }) { return nil }
            // a father without a row has several sons: a later namesake of his may come from any of them
            var sons: [Man: [Int]] = [:]; for (c, m) in late where m.father != -1 && sons[m]?.count ?? 0 < 30 { sons[m, default: []].append(c) }
            for (_, m) in late { if m.father == -1, let t = met[m], t != m.key + 1 { return nil } }
            for (m, s) in sons { if !(all[m] ?? []).allSatisfy({ x in s.contains { descends(x, $0, 0) } }) { return nil } }
            return Set(top.values).count + Set(late.map(\.1).filter { $0.father >= 0 }).count
        }
        // the only ones who are old enough stand on the other side
        func isOld(_ down: Bool) -> Bool {
            let men = Dictionary(grouping: rows.filter { year($0) != nil }) { key[$0] }
            return rows.allSatisfy { x in
                guard let y = year(x), case let f = father(x), f >= 0, !listed(f), let m = men[key[f]], m.count < 200, case let p = m.filter({ (8...85).contains(y - year($0)!) }), !p.isEmpty else { return true }
                return p.contains { down ? e[$0].line <= e[x].line : e[$0].line >= e[x].line }
            }
        }
        let a = isOld(true) ? check(true) : nil, b = isOld(false) ? check(false) : nil; if let a, let b { return a < b || a == b && fathersFirst ? true : a > b ? false : nil }; return a == nil && b == nil ? nil : a != nil
    }
    /// The rows run in a circle whatever is chosen («محمد | سالم», «سالم | محمد»): one of these fathers has no row of his own. The names he may have. `now`: after what was answered.
    private func unlisted(_ now: Bool) -> Set<Int> {
        var next: [Int: [Int]] = [:], back: [Int: [Int]] = [:], free: [Int] = [], names: [Int] = []
        let men = Dictionary(grouping: e.indices.filter { rep[$0] == $0 && listed($0) }) { key[$0] }
        for r in e.indices where waits(r) && e[r].isReference && !sons(r).isEmpty {
            let g = father(r); names.append(r)
            if now, let a = answer(for: r), a != .separate { if case .entry(let id) = a, let i = at[id].map(find), listed(i) { next[r] = [i] } else { free.append(r) }; continue }
            let m = (men[key[r]] ?? []).filter { c in near[r]?.contains(c) ?? true && (g < 0 || father(c) < 0 || key[father(c)] == key[g]) }
            if !m.isEmpty { next[r] = m; if g < 0, !(byName[key[r]] ?? []).isEmpty { free.append(r) } } else if g >= 0 { next[r] = [g] } else { free.append(r) }
        }
        for c in men.values.joined() { let f = father(c); if f < 0 { free.append(c) } else { next[c] = [f] } }
        for (a, l) in next { for b in l { back[b, default: []].append(a) } }
        var out = Set(free); while let x = free.popLast() { for y in back[x] ?? [] where out.insert(y).inserted { free.append(y) } }
        let left = names.filter { !out.contains($0) }; guard left.count < 300 else { return Set(left.map { key[$0] }) }
        return Set(left.filter { r in
            var seen: Set<Int> = [], open = next[r] ?? []; while let x = open.popLast() { if x == r { return true }; if seen.insert(x).inserted { open += next[x] ?? [] } }; return false
        }.map { key[$0] })
    }
    /// «علي بن علي» is the father of several rows, and one of his descendants is called «علي بن علي» too. That one
    /// cannot be the father of his own forefather, but of the other rows: the row he descends from gets a father of its own.
    private var parted: Set<Int> = [], eldest: Set<Int> = []
    private mutating func split(_ r: Int) -> [Int] {
        // in a text a lineage written before he was listed cannot mean him, and afterwards it gets a mention of its own
        guard !downwards, !eldest.contains(r) else { return [] }
        var own: [Int] = []
        for c in nodesByName[key[r]] ?? [] where rep[c] == c && c != r && listed(c) && near[r]?.contains(c) ?? true && isBelow(c, r) && fit(r, node: c) == .whole {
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
    /// «سالم | محمد | سالم», «سالم | خالد | سالم»: the sons have no rows of their own, so they belong to the oldest one, and not to a grandson of that name who has a row. Unless other sons of the oldest one are listed.
    private func oldest(_ r: Int, _ fits: [Int]) -> [Int] {
        let own = sons(r); guard fits.count > 1, !own.isEmpty, !own.contains(where: { listed($0) || unclear[$0] }) else { return fits }
        guard let t = fits.filter({ father($0) < 0 }).only, !sons(t).contains(where: listed) else { return fits }
        return [t]
    }
    /// «خالد بن راشد بن سالم» after «سالم بن محمد بن سالم»: a lineage ends with the oldest man, not with a grandson who has his name. A grandson who is listed later cannot be meant either.
    /// «خالد بن سالم» after the grandson may be the son of the one or of the other: then both stay. `tops`: other lineages that end with this name.
    private func olderOnes(_ r: Int, _ fits: [Int], _ tops: [Int]) -> [Int] {
        guard !isTable, father(r) < 0, !headings.contains(e[r].id), !fits.isEmpty else { return fits }
        let far = !below[r].isEmpty && below[r].allSatisfy { e[$0].isReference }, people = Set((byName[key[r]] ?? []).filter { fit(r, $0) == .whole }); var o: [Int] = [], more: [Int] = []
        // «ناصر» stands in the list without a father, only later: he is the oldest one of that name
        let alone = rows ? (nodesByName[key[r]] ?? []).filter { rep[$0] == $0 && $0 != r && listed($0) && father($0) < 0 && !fits.contains($0) && !absorbed.contains($0) && !isBelow(r, $0) } : []
        /// «علي بن علي بن راشد», and «علي بن راشد بن راشد» is listed: then the younger راشد may be meant.
        func hasSon(_ c: Int, _ up: [Int]) -> Bool {
            below[r].contains { x in (nodesByName[key[x]] ?? []).contains { y in let f = father(y); return y != x && listed(y) && f >= 0 && (!downwards || since[y] < since[x]) && key[f] == key[c] && (f == c || !up.contains(f) && fit(f, node: c) != .no) } }
        }
        for c in fits {
            let up = (fits + tops + (father(c) < 0 ? [] : alone)).filter { $0 != c && (isBelow(c, $0) || alone.contains($0)) }; var tied = false, x = father(c); while x >= 0 { if let b = bound[x], people.contains(b) { tied = true }; x = father(x) }
            if up.isEmpty, !tied { o.append(c) } else if !far || hasSon(c, up), !downwards || since[c] < since[r] { o.append(c); more += up.filter { !fits.contains($0) && !more.contains($0) } }
        }
        // the older one stands only further down
        if o.isEmpty, !alone.isEmpty { return alone }
        return o + more
    }
    /// «مشعل بن سعود / سعود بن علي / علي بن مشعل»: a name only one man of the list has says who is meant wherever he stands, unless one of his own forefathers is called the same.
    private mutating func onlyOnes(_ order: [Int]) {
        var men: [Int: [Int]] = [:]; for i in e.indices where rep[i] == i && listed(i) { men[key[i], default: []].append(i) }
        func isOwnForefather(_ c: Int) -> Bool {
            var x = c, seen: Set<Int> = [c]
            while true {
                var f = father(x); if f < 0, x != c || e[x].isReference, let m = men[key[x]]?.only, m != x { if !seen.insert(m).inserted { return true }; x = m; f = father(m) }
                if f < 0 { return false }; if key[f] == key[c] { return true }; if !seen.insert(f).inserted { return true }; x = f
            }
        }
        // «سعيد بن حمد / حمد بن سعيد / محمد بن سعيد / سعيد بن محمد»: every سعيد of the list has a سعيد above him, so the oldest one is not listed. He is the father of both, one long line is a worse guess
        func free(_ r: Int) -> Bool { waits(r) && e[r].isReference && father(r) < 0 && !headings.contains(e[r].id) && answers["p\(e[r].id)"] == nil && (byName[key[r]] ?? []).isEmpty }
        for (k, m) in men.sorted(by: { $0.key < $1.key }) where m.count > 1 {
            var down: [(Int, Int)] = [], tops: [Int] = []
            for c in m { let f = father(c); if f >= 0, free(f), let g = men[key[f]]?.only, case let t = father(g), t >= 0, key[t] == k, free(t) { down.append((f, g)); if !tops.contains(t) { tops.append(t) } } }
            guard down.count == m.count, tops.count > 1 else { continue }
            for (f, g) in down where waits(f) { merge(f, into: g) }
            for x in tops.dropFirst() { absorb(x, into: tops[0]) }; eldest.insert(tops[0])
        }
        var pairs: [(Int, Int)] = []
        for r in order where waits(r) && !headings.contains(e[r].id) && answers["p\(e[r].id)"] == nil && (byName[key[r]] ?? []).isEmpty {
            guard let c = men[key[r]]?.only, !headings.contains(e[c].id), fit(r, node: c) == .whole, !isOwnForefather(c) else { continue }
            pairs.append((r, c))
        }
        // «سعود بن محمد / محمد بن سعود»: the second line is the son of the first, unless the list goes upwards
        if pairs.filter({ since[$0.0] < since[$0.1] }).count * 2 <= pairs.count {
            pairs.removeAll { r, c in
                var names: Set<Int> = [], x = father(c); while x >= 0 { names.insert(key[x]); x = father(x) }
                var s = below[r]; while let y = s.popLast() { if names.contains(key[y]) { return true }; s += below[y] }
                return false
            }
        }
        for (r, c) in pairs where waits(r) && fit(r, node: c) == .whole { merge(r, into: c) }
    }
    /// The same mention once more, for one of the names below it.
    private mutating func copy(_ r: Int, for x: Int) -> Int {
        let n = e.count
        near[n] = near[r]
        e.append(ImportEntry(id: 2_000_000 + e[x].id, name: e[r].name, isReference: true, sex: e[r].sex, passedAway: e[r].passedAway, line: e[x].line))
        at[e[n].id] = n; if up[r] >= 0, below.indices.contains(up[r]) { below[up[r]].append(n) }; key.append(key[r]); rep.append(n); since.append(since[r]); up.append(up[r]); bound.append(nil); unclear.append(false)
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
            before = olderOnes(r, before, passing)
            if let m = hinted[r].map(find), before.contains(m) { before = [m] }
            let p = persons(r, besides: before.isEmpty ? passing + after : before)
            if let c = context, p.all.contains(c), !long { tie(r, c); return }
            var nodes = before
            if nodes.isEmpty, p.others.isEmpty { nodes = !passing.isEmpty ? passing : forward ? after : [] }
            // the list spoke of him before, and all the children the tree knows of that one are named again
            if let c = nodes.only, !p.others.isEmpty, let q = willBe(c), case let mine = Set(below[r].map { key[$0] }), case let old = family.childIDs(of: q).map({ personKey[$0]! }), old.count > 1, mine.isSuperset(of: old), p.others.allSatisfy({ x in !family.childIDs(of: x).contains { mine.contains(personKey[$0]!) } }) { merge(r, into: c); return }
            // his children tell which one he is; the names below them can be found from there
            if nodes.isEmpty, p.others.count > 1, let q = p.others.first(where: { x in sameChildren(below[r], x, others: p.others.filter { $0 != x }) }) { tie(r, q); return }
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
        case .entry(let id): guard let c = e.firstIndex(where: { $0.id == id }), !isBelow(c, r), find(c) != r else { return false }; if !elders.contains(find(c)) || father(c) >= 0 { up[r] = -1 }; merge(r, into: c); return true
        default: return false
        }
    }

    private mutating func buildKids() {
        kids = Array(repeating: [], count: e.count)
        for i in e.indices where rep[i] == i && !absorbed.contains(i) { let f = father(i); if f >= 0 { kids[f].append(i) } }
        if !rank.isEmpty { for f in kids.indices where kids[f].contains(where: { rank[e[$0].id] != nil }) { kids[f].sort { (rank[e[$0].id] ?? .max, $0) < (rank[e[$1].id] ?? .max, $1) } } }
    }

    // MARK: 2. the tops
    private mutating func placeTops() {
        var tops = e.indices.filter { rep[$0] == $0 && !absorbed.contains($0) && father($0) < 0 && (listed($0) || !kids[$0].isEmpty) }
        func take(_ g: [Int]) { tops.removeAll { g.contains($0) } }
        for t in tops where said(t) == .leaveOut || t != headAsked?.node && answers["p\(e[t].id)"] == .leaveOut { leave(t); take([t]) }
        // the first line
        if let t = head.map(find) {
            let g = belowHead(t, tops); for x in g { up[x] = t }; kids[t] += g; take(g)
            if g.isEmpty, tops.contains(t), kids[t].isEmpty { known.append(e[t].name) }
        } else if let (t, p) = headAsked, tops.contains(t) {
            let g = belowHead(t, tops)
            if !g.isEmpty {
                take([t] + g); let q = question(t, .whichPerson, "p\(e[t].id)", p.map { .person($0) }, about: g, extra: [.init(id: "different", title: Text3(ar: "لا، هو أخوهم", tr: "Hayır, kardeşleri", en: "No, he is their brother"), answer: .different)])
                if answers[q.id] == .leaveOut { ([t] + g).forEach { leave($0) } } else { ask(q, [t] + g) }
            }
        }
        // «راشد بن محمد المطوع» on the first line and names alone on the next ones
        var besideHead: [Int] = []
        if head == nil, headAsked == nil, let h = headWithFather() {
            let g = belowHead(h, tops).filter { !isBelow(h, $0) }, old = bound[h].map { Set(family.childIDs(of: $0).map { personKey[$0]! }) }
            if let old, let p = bound[h], p == context || old.isEmpty || g.contains(where: { old.contains(key[$0]) }) { for x in g { up[x] = h }; kids[h] += g; take(g) } else { besideHead = g }
        }
        // names in a row without any father share one question
        var bare: [[Int]] = []
        for t in tops where listed(t) && bound[t] == nil && kids[t].isEmpty {
            if let l = bare.last?.last, e[t].line - e[l].line <= (isTable ? 1 : 2), (e[l].grandfather == nil) == (e[t].grandfather == nil), find(e[l].grandfather.flatMap { at[$0] } ?? l) == find(e[t].grandfather.flatMap { at[$0] } ?? l), tops.firstIndex(of: l).map({ tops[($0 + 1)...].first == t }) ?? false { bare[bare.count - 1].append(t) } else { bare.append([t]) }
        }
        if isTable { bare = bare.flatMap { $0.count >= 3 ? [$0] : $0.map { [$0] } } }
        func gather(_ g: [Int]) { take(g); bare = bare.map { $0.filter { !g.contains($0) } }.filter { !$0.isEmpty }; bare.append(g) }
        if !besideHead.isEmpty { gather(besideHead) }
        // brothers of one marked list share the question about their father, also those with children
        if context == nil {
            var lists: [Int: [Int]] = [:]
            for t in tops where bound[t] == nil && !unclear[t] && e[t].grandfather == nil && e[t].id != oldest && answers["p\(e[t].id)"] == nil && (byName[key[t]] ?? []).isEmpty { if let l = peers[e[t].id] { lists[l, default: []].append(t) } }
            for l in lists.keys.sorted() { let g = lists[l]!; if g.count > 1 { gather(g) } }
        }
        if family.rootID == nil, bound.allSatisfy({ $0 == nil }), let t = oldestTop(tops), e[t].grandfather == nil, size(t) > 1 || tops.filter({ e[$0].grandfather == nil }).count == 1 || e[t].id == oldest, e[t].id == oldest || !areBrothers(tops) {
            start(t, .root); take([t]); bare = bare.map { $0.filter { $0 != t } }.filter { !$0.isEmpty }; begun = t
        }
        for q in either { let g = tops.filter { q.children.contains(e[$0].id) }; if !g.isEmpty { gather(g) } }
        for t in tops where bound[t] != nil { align(t, bound[t]!) }
        // fathers of whom nobody knows whose sons they are share a question as well
        var lost: [Int] = []
        for t in tops where bound[t] == nil && !(listed(t) && kids[t].isEmpty) { if !isTable, context == nil, isLost(t) { lost.append(t) } else { top(t) } }
        if lost.count > 1, !lost.contains(where: { said($0) == .separate }) { withoutFather(lost, "h") } else { lost.forEach { top($0) } }
        for g in bare { withoutFather(g, "f") }
        olderForefathers()
        finishSame()
    }
    /// Who began the empty tree.
    private var begun: Int?
    /// «أبناء سالم: …» and «أبناء فهد: …» in an empty tree, and nothing says that one of them is the older one: they may be brothers.
    private func areBrothers(_ tops: [Int]) -> Bool {
        let g = tops.filter { !kids[$0].isEmpty && !unclear[$0] }
        func height(_ i: Int) -> Int { 1 + (kids[i].map(height).max() ?? 0) }
        return !isTable && oldest == nil && g.count > 1 && !g.contains(where: listed) && Set(g.map(height)).count == 1
    }
    /// A father of whom neither the tree nor the list knows anything.
    private func isLost(_ t: Int) -> Bool { !unclear[t] && candidates[t] == nil && answers["p\(e[t].id)"] == nil && (byName[key[t]] ?? []).isEmpty && founderBelow(t) == nil }

    /// Names without a father: one question for all of them, or for each if the user wants that.
    private mutating func withoutFather(_ g: [Int], _ c: String) {
        if let p = context, !g.contains(where: { e[$0].grandfather.map { $0 >= 0 } ?? false }) {
            // «أحفاده: …» on the page of a person
            if !g.contains(where: { e[$0].grandfather != nil }) { g.forEach { child($0, of: p) }; return }
        }
        var open: [Int] = [], apart: [Int] = []
        for t in g {
            switch said(t) {
            case .childOf(let p)? where family.contains(p): child(t, of: p)
            case .person(let p)? where family.contains(p): align(t, p)
            case .separate?: apart.append(t)
            case .leaveOut? where either.contains { $0.spouse && $0.children.contains(e[t].id) }: leave(t)
            default: open.append(t)
            }
        }
        for (n, a) in ([open] + apart.map { [$0] }).enumerated() where !a.isEmpty {
            let t = a[0], id = (n == 0 ? c : "n") + "\(e[t].id)", many = a.count > 1
            var choices: [ImportQuestion.Choice], elder = "", closed = false
            if let x = eitherChoice(t) { choices = x; closed = true }
            else if let x = e[t].grandfather { (elder, choices) = grandchildren(x) }
            else if !many, let r = family.rootID, isName(e[t].name, of: r) {          // perhaps he is the oldest ancestor himself, but surely not his son
                let n = founderChoice[0].title; choices = [.init(id: "himself", title: Text3(ar: "هو نفسه \(n.ar)", tr: "\(Turkish.genitive(n.tr)) kendisi", en: "\(n.en) himself"), answer: .person(r))] + above(t).filter { $0.answer != .childOf(r) }
            }
            else { choices = c == "f" ? above(t) : []; choices += founderChoice.filter { f in !choices.contains { $0.answer == f.answer } }; if c == "h" || !many { choices += oldestChoice(many ? t : nil) } }
            if many, !closed { choices.append(separateChoice) }
            let names = a.map { e[$0].name }
            ask(ImportQuestion(id: id, kind: .fatherMissing, subject: ImportQuestion.subject(names, family.language), names: names, lines: lines(a), sharedName: "", count: a.count, choices: choices, allowsSearch: true, isTable: isTable, entries: a.map { e[$0].id }, elder: elder, isClosed: closed, reason: either.first { $0.children.contains(e[t].id) }?.reason), a)
        }
    }
    /// «أحفاد خالد: فهد، سعد»: his name, and his sons to choose from.
    private func grandchildren(_ id: Int) -> (String, [ImportQuestion.Choice]) {
        let i = id < 0 ? nil : at[id].map(find), l = family.language
        guard let p = i.map({ i in bound[i].map { [$0] } ?? (candidates[i] ?? byName[key[i]].map { $0.map { .person($0) } } ?? []).compactMap { if case .person(let p) = $0 { return p } else { return nil } } }) ?? (context ?? family.rootID).map({ [$0] }) else { return ("", []) }
        let new = i.map { kids[$0].filter { bound[$0] == nil } } ?? [], old = p.flatMap { family.childIDs(of: $0) }.filter { q in p.count > 1 || !new.contains { key[$0] == personKey[q] } }
        let sons = old.filter { family[$0]!.sex == .male }, boys = new.filter { e[$0].sex != .female }
        let some = sons.isEmpty && boys.isEmpty ? (old, new) : (sons, boys)
        return (i.map { lineage($0, 2, l) } ?? p.first.map { Lineage.text($0, in: family, l, names: 2) } ?? "", some.0.prefix(30).map { q in .init(id: "c\(q)", title: text3 { Lineage.text(q, in: family, $0, names: 2) }, answer: .childOf(q)) } + some.1.prefix(30).map { n in entryChoice(n) })
    }
    private func entryChoice(_ n: Int) -> ImportQuestion.Choice { .init(id: "e\(e[n].id)", title: text3 { lineage(n, 2, $0) }, answer: .childOfEntry(e[n].id)) }
    /// «أبناء سالم: محمد» and «علي» on the next line: most likely one more son of سالم.
    private func above(_ t: Int) -> [ImportQuestion.Choice] {
        guard let i = nearest(t) else { return [] }
        // «راشد بن محمد» on its own line: he may be the father just as well as the brother
        if e[t].near == nil, !rows, restated.contains(entries[t - 1].id), case let h = find(t - 1), e[h].sex != .female, entries[t - 1].line < e[t].line, key[h] != key[t] { return (bound[h] != nil ? (bound[h] == family.rootID ? founderChoice : [entryChoice(h)]) : [entryChoice(h)]) + (absorbed.contains(i) ? [] : [entryChoice(i)]) }
        if let p = bound[i] { return p == family.rootID ? founderChoice : [.init(id: "c\(p)", title: text3 { Lineage.text(p, in: family, $0, names: 2) }, answer: .childOf(p))] }
        return [entryChoice(i)]
    }
    /// The father whose children the list was just speaking of.
    private func nearest(_ t: Int) -> Int? {
        if let n = e[t].near { return at[n].map(find) }
        guard passed != nil, !rows, !isTable, t > 0, t < entries.count, !entries[t - 1].isReference, let f = entries[t - 1].father, let i = at[f].map(find), key[i] != key[t] else { return nil }
        return i
    }
    /// Who begins an empty tree: the one the user chose; in a list of lineages the only man without a father; else the one with most names below him.
    private func oldestTop(_ tops: [Int]) -> Int? {
        if let o = oldest, let t = tops.first(where: { e[$0].id == o }) { return t }
        // of whom it is asked which of two men is his father, he is not the first, unless both are below him
        let tops = tops.filter { t in !either.contains { $0.children.contains(e[t].id) && !$0.fathers.contains { id in at[id].map { let i = find($0); return i == t || isBelow(i, t) } ?? false } } }
        if rows, let t = tops.filter({ listed($0) }).only, !unclear[t] { return t }
        return tops.filter { !unclear[$0] }.max { (size($0), -$0) < (size($1), -$1) }
    }
    /// There is only one of them: once he was chosen, nobody else can be it. `first`: said about the first of several.
    private func oldestChoice(_ first: Int? = nil) -> [ImportQuestion.Choice] {
        guard family.rootID == nil, oldest == nil else { return [] }
        let n = first.map { e[$0].name }
        return [.init(id: "oldest", title: n.map { Text3(ar: "\($0) هو أكبر الأجداد", tr: "Ağacın en büyüğü \($0)", en: "\($0) is the oldest ancestor") } ?? Text3(ar: "هو أكبر الأجداد", tr: "Ağacın en büyüğü o", en: "He is the oldest ancestor"), answer: .oldest)]
    }
    private var separateChoice: ImportQuestion.Choice { .init(id: "separate", title: Text3(ar: "ليسوا إخوة، اسأل عن كل اسم", tr: "Kardeş değiller, tek tek sor", en: "Not brothers, ask one by one"), answer: .separate) }
    private func eitherChoice(_ t: Int) -> [ImportQuestion.Choice]? {
        guard let q = either.first(where: { $0.children.contains(e[t].id) }), !q.fathers.isEmpty else { return nil }
        if q.spouse, let f = q.fathers.first, let i = e.firstIndex(where: { $0.id == f }) {
            let n = e[i].name
            return [.init(id: "e\(f)", title: Text3(ar: "\(e[t].sex == .male ? "ابن" : "بنت") \(n)", tr: "\(Turkish.genitive(n)) çocuğu", en: "Child of \(n)"), answer: .entry(f)), .init(id: "no", title: SkippedLine.Reason.wife.text, answer: .leaveOut)]
        }
        return ImportQuestion.Choice.distinct(q.fathers.compactMap { id in e.firstIndex { $0.id == id }.map { i in (.init(id: "e\(id)", title: text3 { written(find(i), 2, $0) }, answer: .entry(id)), e[i].line) } }, isTable: isTable)
    }
    /// The most likely father of names without one, unless the user looks for another.
    private var founderChoice: [ImportQuestion.Choice] { family.rootID.map { r in let n = family.founder.isEmpty ? family[r]!.name : family.founder; return [.init(id: "root", title: Text3(ar: n, tr: n, en: n), answer: .childOf(r))] } ?? begun.map { [entryChoice($0)] } ?? [] }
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
        if let p = said(t) ?? (answers["above"].flatMap { a in founderBelow(t) == nil ? nil : a }), case .childOf(let q) = p, family.contains(q) { child(t, of: q); return }
        if let c = context, listed(t), key[t] != personKey[c] { child(t, of: c); return }
        var persons = candidates[t].map { $0.compactMap { if case .person(let p) = $0 { return p } else { return nil } } } ?? byName[key[t]] ?? []
        let nodes = (candidates[t] ?? []).compactMap { c -> Int? in if case .node(let i) = c { return find(i) } else { return nil } }
        for i in nodes { if let p = willBe(i), !persons.contains(p) { persons.append(p) } }
        let free = Array(Set(nodes.filter { willBe($0) == nil && $0 != t })).sorted()
        if persons.count + free.count == 1, !persons.isEmpty { align(t, persons[0]); return }
        if persons.isEmpty && free.isEmpty {
            if let (x, r) = founderBelow(t) {
                if !founderExtra.isEmpty, agreesWithPlate(x) { above = father(x); rootLinks = [:]; olderAsked = (t, x, r); alignFounder(x, r); return }
                if let c = context, overlap(x, r, 6) == 0 || e.indices.contains(where: { $0 != t && rep[$0] == $0 && father($0) < 0 && key[$0] != key[t] && !absorbed.contains($0) }) { child(t, of: c); return }
                // "Ramazan'ın babası Bekir": nobody else is his child
                let up = ImportQuestion.Choice(id: "above", title: Text3(ar: "هو فوق \(family.founder)", tr: "\(family.founder) üstünde", en: "Above \(family.founder)"), answer: .aboveFounder)
                ask(question(t, .fatherMissing, id, [], extra: kids[t] == [x] && !listed(t) && size(x) > 1 ? [up] + founderChoice : founderChoice + [up]), [t]); return
            }
            if let c = context { child(t, of: c); return }
            ask(question(t, .fatherMissing, id, [], extra: founderChoice + oldestChoice()), [t]); return
        }
        // children both sides know decide
        let score = persons.map { (overlap(t, $0, 6), $0) }.sorted { $0.0 > $1.0 }
        if free.isEmpty, let best = score.first, score.count == 1 && best.0 > 0 || !rows && sameChildren(kids[t], best.1, others: score.dropFirst().map(\.1)) { align(t, best.1); return }
        ask(question(t, .whichPerson, id, score.map { .person($0.1) } + free.map { .node($0) }), [t])
    }
    /// Is the list of children the one this person has in the tree, or the same list with some more names, and nobody
    /// else of his name comes near? One or two common names prove nothing. New names are only added if the children of
    /// the others are known as well: brothers and cousins often give their sons the same names.
    private func sameChildren(_ kids: [Int], _ p: Person.ID, others: [Person.ID]) -> Bool {
        let mine = Set(kids.map { key[$0] })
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
                .init(id: "above", title: Text3(ar: "أضفه فوق \(family.founder)", tr: "\(Turkish.genitive(family.founder)) üstüne ekle", en: "Add above \(family.founder)"), answer: .aboveFounder)] + founderChoice + [.init(id: "no", title: Text3(ar: "لا تضفه", tr: "Ekleme", en: "Do not add"), answer: .leaveOut)], allowsSearch: false, isTable: isTable, isClosed: true))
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
            for c in kids[n] {
                if let b = bound[c] { work.append((c, b)); continue }
                let m = have[key[c]] ?? [], solid = e[c].isReference || !kids[c].isEmpty
                if m.isEmpty {
                    if let r = mayBeFounder(c, q) {
                        let id = "p\(e[c].id)"
                        if answers[id] == .person(r) { work.append((c, r)); continue }
                        if answers[id] == .leaveOut { leave(c); continue }
                        if answers[id] != .different { ask(question(c, .whichPerson, id, [.person(r)], extra: [.init(id: "different", title: Text3(ar: "شخص آخر", tr: "Başka biri", en: "Someone else"), answer: .different)]), [c]); continue }
                    }
                    newChild(c, .under(q), q); continue
                }
                if let a = answers["s\(e[c].id)"] {
                    if a == .same { work.append((c, m[0])); continue }
                    if case .person(let x) = a, m.contains(x) { work.append((c, x)); continue }
                    if a == .different { start(c, .under(q)); continue }
                    if a == .leaveOut { leave(c); continue }
                }
                if solid, m.count == 1 { work.append((c, m[0])); continue }
                if solid {
                    let s = m.map { (overlap(c, $0, 6), $0) }.sorted { $0.0 > $1.0 }
                    if s[0].0 > 0, s[1].0 == 0 { work.append((c, s[0].1)); continue }
                    let id = "p\(e[c].id)"
                    if case .person(let x)? = answers[id], m.contains(x) { work.append((c, x)); continue }
                    if answers[id] == .leaveOut { leave(c); continue }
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
        let u = ImportProposal.Update(id: q, passedAway: late, birth: p.birth == nil ? x.birth : nil, death: p.death == nil ? x.death : nil, mother: p.mother == nil ? x.mother : nil, note: x.note.isEmpty || Letters.fold(p.note).contains(Letters.fold(x.note)) ? nil : x.note)
        if (u.passedAway || u.birth != nil || u.death != nil || u.mother != nil || u.note != nil), !updates.contains(where: { $0.id == q }) { updates.append(u) }
    }
    /// The names above him said nothing about his father: the user did, or the page he comes from.
    private mutating func child(_ c: Int, of p: Person.ID) {
        let m = family.childIDs(of: p).filter { personKey[$0] == key[c] }, id = "s\(e[c].id)", a = answers[id]
        if a == .different { start(c, .under(p)); return }
        if a == .leaveOut { leave(c); return }
        if let q = m.first {
            if e[c].isReference || !kids[c].isEmpty || a == .same { align(c, q) } else { same.append((c, q, nil, .under(p), p)) }
        } else if key[c] == personKey[p], listed(c) {
            // nobody is his own father without a question
            if a == .same { align(c, p) } else { ask(sameQuestion(c), [c]) }
        } else if let first = placed[.under(p)]?[key[c]], first != c, e[c].isReference || !kids[c].isEmpty || !kids[first].isEmpty { join(c, first) }          // he was listed there already
        else { newChild(c, .under(p), p) }
    }
    /// A child who is not in the tree. The same name twice below one new father needs an answer.
    private mutating func newChild(_ c: Int, _ place: ImportProposal.Place, _ fatherID: Person.ID?) {
        if isTwin(c, at: place, fatherID) { return }
        start(c, place)
    }
    /// The name stands below this father already, from another line. True: he was joined with that one, or it is a question now.
    private mutating func isTwin(_ c: Int, at place: ImportProposal.Place, _ fatherID: Person.ID?) -> Bool {
        guard let first = placed[place]?[key[c]], first != c, answers["s\(e[c].id)"] != .different else { return false }
        // named again under a second heading of his father: «Ali: Veli» and later «Ali: Veli, Can»
        if answers["s\(e[c].id)"] == .same || e[c].isReference || up[c] >= 0 && up[first] >= 0 && up[c] != up[first] { join(c, first) } else { same.append((c, nil, first, place, fatherID)) }
        return true
    }
    /// One man, mentioned twice: his children come together.
    private mutating func join(_ c: Int, _ first: Int) {
        let more = kids[c]; absorb(c, into: first); kids[first] += more; updateAddition(first)
        if done.contains(first) { for k in more { if let b = bound[k] { align(k, b) } else { newChild(k, .underNew(e[first].id), nil) } } }
    }
    /// A new person with everybody below.
    private mutating func start(_ t: Int, _ place: ImportProposal.Place) {
        var work = [(t, place)], i = 0
        if placed[place]?[key[t]] == nil { placed[place, default: [:]][key[t]] = t }
        while i < work.count {
            let (n, pl) = work[i], here = ImportProposal.Place.underNew(e[n].id); i += 1
            add(n, pl); done.insert(n); var c = 0
            while c < kids[n].count {          // a brother of the same name may bring children along
                let k = kids[n][c]; c += 1
                if let b = bound[k] { align(k, b); continue }
                if isTwin(k, at: here, nil) { continue }
                if placed[here]?[key[k]] == nil { placed[here, default: [:]][key[k]] = k }
                work.append((k, here))
            }
        }
    }
    private mutating func add(_ n: Int, _ place: ImportProposal.Place) {
        let x = e[n]
        additions.append(.init(id: x.id, name: x.name, sex: x.sex ?? .male, passedAway: x.passedAway || x.death != nil, birth: x.birth, death: x.death, mother: x.mother, note: x.note, place: place, listed: !x.isReference, line: x.line))
    }
    private mutating func updateAddition(_ n: Int) { if let i = additions.firstIndex(where: { $0.id == e[n].id }) { let a = additions[i], x = e[n]; additions[i] = .init(id: a.id, name: a.name, sex: a.sex, passedAway: x.passedAway || x.death != nil, birth: x.birth, death: x.death, mother: x.mother, note: x.note, place: a.place, listed: a.listed, line: a.line) } }

    private mutating func leave(_ t: Int) { var s = [t]; while let x = s.popLast() { leftOut.insert(e[x].id); s += kids[x] } }

    // MARK: questions
    private func lines(_ a: [Int]) -> [Int] { Array(Set(a.map { e[$0].line }.filter { $0 > 0 })).sorted() }
    private func everybody(_ t: Int) -> [Int] { var o: [Int] = [], s = [t]; while let x = s.popLast() { o.append(x); s += kids[x].reversed() }; return o }
    /// Keeps the names below for later and remembers the question.
    private mutating func ask(_ q: ImportQuestion, _ nodes: [Int]) {
        questions.append(q)
        for t in nodes {
            // fathers above are kept as names only, so that the question can be asked again; so are the grandfather, and the father who was offered first
            if e[t].grandfather == nil, e[t].near == nil { e[t].near = nearest(t).map { e[$0].id } }
            keepLine(father(t)); spoken += [e[t].grandfather, e[t].near].compactMap { $0.flatMap { at[$0] } }
            for x in everybody(t) { keep(x, reference: false) }
        }
    }
    private var kept: Set<Int> = [], spoken: [Int] = []
    private mutating func keepLine(_ f: Int) { var a = f; while a >= 0 { keep(a, reference: true); a = father(a) } }
    private mutating func keep(_ i: Int, reference: Bool) {
        guard kept.insert(i).inserted else { return }
        var x = e[i]; let f = father(i); x.father = f >= 0 ? e[f].id : nil; if reference { x.isReference = true }; x.person = bound[i]
        x.grandfather = x.grandfather.map { id in at[id].map { e[find($0)].id } ?? -1 }; x.near = x.near.flatMap { id in at[id].map { e[find($0)].id } }; waiting.append(x)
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
    private func question(_ t: Int, _ kind: ImportQuestion.Kind, _ id: String, _ c: [Candidate], about: [Int] = [], extra: [ImportQuestion.Choice] = []) -> ImportQuestion {
        let who = !about.isEmpty ? about : e[t].isReference ? kids[t].filter(listed) : [t]; let about = who.isEmpty ? [t] : who
        // somebody of the list who looks exactly like a person of the tree is no second answer, unless his fathers are known to be others
        let looks = c.compactMap { x -> String? in if case .person(let p) = x { return Lineage.text(p, in: family, .ar, names: 3) } else { return nil } }
        func isTied(_ n: Int) -> Bool { var a = find(n); while a >= 0 { if bound[a] != nil { return true }; a = father(a) }; return false }
        let c = c.filter { x in if case .node(let n) = x { return isTied(n) || !looks.contains(written(n, 3, .ar)) }; return true }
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
        let extra = extra + (kind == .whichPerson && apart && choices.count > 1 ? [separateChoice] : [])
        return ImportQuestion(id: id, kind: kind, subject: lineage(about[0], 2, family.language), names: about.map { e[$0].name }, lines: lines(about), sharedName: e[t].name, count: c.count, choices: choices + extra, allowsSearch: true, isTable: isTable, entries: about.map { e[$0].id })
    }

    /// Names that already stand below the same father, or stand twice in the list. Two brothers hardly ever have the same name, so a name
    /// that is there is the same person; it is shown, but nobody is asked. Only when the list has it once more there is a question.
    private mutating func finishSame() {
        let open = same; same = []; var met: [Person.ID: Int] = [:]          // person and the heading he was found under
        for s in open {
            let id = "s\(e[s.node].id)"
            if let p = s.person {
                let other = met[p] ?? there.first { $0.value == p && answers["s\($0.key)"] != .same }.map { at[$0.key].map { up[$0] } ?? -1 }, mine = up[s.node]
                if answers[id] == .same || answers[id] == nil && (other.map { $0 != mine && $0 >= 0 && mine >= 0 } ?? true) { align(s.node, p); if other == nil { known.append(e[s.node].name) }; met[p] = mine; continue }
                if answers[id] == .different { start(s.node, s.under); continue }
                if answers[id] == .leaveOut { leave(s.node); continue }
            } else if answers[id] == .leaveOut { leave(s.node); continue }
            ask(sameQuestion(s.node), [s.node])
        }
        for i in spoken { keepLine(find(i)) }          // last, because they may wait for an answer of their own
        makeGroups()
    }
    private func sameQuestion(_ c: Int) -> ImportQuestion {
        ImportQuestion(id: "s\(e[c].id)", kind: .samePerson, subject: lineage(c, 2, family.language), names: [e[c].name], lines: lines([c]), sharedName: e[c].name, count: 1, choices: [
            .init(id: "same", title: Text3(ar: "هو نفسه", tr: "Aynı kişi", en: "The same person"), answer: .same), .init(id: "other", title: Text3(ar: "شخص آخر", tr: "Başka biri", en: "Someone else"), answer: .different)], allowsSearch: false, isTable: isTable, entries: [e[c].id])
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
        questions.sort { ($0.lines.first ?? Int.max) < ($1.lines.first ?? Int.max) }
    }
}

extension Array { var only: Element? { count == 1 ? self[0] : nil } }
