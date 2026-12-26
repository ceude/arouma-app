import XCTest
@testable import AroumaCore

/// The tree as one line: "ناصر†(راشد(علي),مها♀)".
func shape(_ f: Family, _ id: Person.ID? = nil) -> String {
    guard let r = id ?? f.rootID, let p = f[r] else { return "" }
    let k = f.childIDs(of: r).map { shape(f, $0) }.joined(separator: ",")
    return p.name + (p.sex == .female ? "♀" : "") + (p.passedAway ? "†" : "") + (k.isEmpty ? "" : "(\(k))")
}
/// A family from the same notation.
func family(_ s: String, title: String = "", language: Language? = nil, script: Script? = nil) -> Family {
    let ar = Letters.hasArabic(s), l = language ?? (ar ? .ar : .tr)
    var list: [Person] = [], stack: [Int] = [], name = "", id = 0, order: [Int: Int] = [:]
    func flush() {
        guard !name.isEmpty else { return }
        var n = name, sex = Sex.male, late = false
        while let c = n.last, c == "♀" || c == "†" { if c == "♀" { sex = .female } else { late = true }; n.removeLast() }
        let up = stack.last; list.append(Person(id: id, name: n, sex: sex, father: up, order: order[up ?? -1, default: 0], passedAway: late)); order[up ?? -1, default: 0] += 1; id += 1; name = ""
    }
    for c in s { if c == "(" { flush(); stack.append(id - 1) } else if c == ")" { flush(); stack.removeLast() } else if c == "," { flush() } else { name.append(c) } }
    flush()
    var f = Family(title: title, founder: list.first?.name ?? "", language: l, script: script, now: Date(timeIntervalSince1970: 1_780_000_000)); f.rootID = 0; f.load(list); f.founder = list.first?.name ?? ""
    return f
}
func empty(_ l: Language = .ar, founder: String = "") -> Family { Family(title: "", founder: founder, language: l) }

struct Read { var family: Family, proposal: ImportProposal, ids: [Person.ID] }
/// Reads a text, answers the given questions and puts the names into the family.
func read(_ t: String, into f: Family? = nil, childrenOf: Person.ID? = nil, answer: [(String, ImportAnswer)] = [], file: StaticString = #filePath, line: UInt = #line) -> Read {
    var p = ImportProposal(text: t, into: f ?? empty(Letters.hasArabic(t) ? .ar : .tr), childrenOf: childrenOf)
    for (q, a) in answer { p.answer(q, a) }
    var e = FamilyEditor(p.family), ids: [Person.ID] = []
    XCTAssertNoThrow(ids = try p.apply(to: &e), file: file, line: line)
    return Read(family: e.family, proposal: p, ids: ids)
}
func table(_ rows: [[String]], into f: Family? = nil, answer: [(String, ImportAnswer)] = [], file: StaticString = #filePath, line: UInt = #line) -> Read {
    let ar = rows.contains { $0.contains(where: Letters.hasArabic) }
    var p = ImportProposal(table: Table(rows: rows), into: f ?? empty(ar ? .ar : .tr))
    for (q, a) in answer { p.answer(q, a) }
    var e = FamilyEditor(p.family), ids: [Person.ID] = []
    XCTAssertNoThrow(ids = try p.apply(to: &e), file: file, line: line)
    return Read(family: e.family, proposal: p, ids: ids)
}
func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { Date(timeIntervalSince1970: Double(Hijri.gregorianDayNumber(y, m, d)) * 86400 + Double(h) * 3600) }
let utc = TimeZone(secondsFromGMT: 0)!

/// A large family with ordinary names, always the same for the same number.
func bigFamily(_ n: Int, _ l: Language = .ar) -> Family {
    let ar = ["محمد", "أحمد", "علي", "سعد", "ناصر", "خالد", "راشد", "فهد", "سلطان", "عبدالله", "عبدالرحمن", "إبراهيم", "يوسف", "حمد", "سالم", "ماجد", "تركي", "بندر", "نواف", "مشعل", "صالح", "حسن", "عمر", "زياد"]
    let tr = ["Mehmet", "Ahmet", "Ali", "Hasan", "Hüseyin", "Mustafa", "Osman", "İbrahim", "Yusuf", "Ömer", "Halil", "Kemal", "Murat", "Selim", "Veli", "Bekir", "Rıza", "Tahir", "Emre", "Kaan", "Ragıp", "Sadık", "Fuat", "Yaşar"]
    let names = l == .ar ? ar : tr; var seed: UInt64 = 7
    func next(_ k: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % UInt64(k)) }
    var list = [Person(id: 0, name: names[0], passedAway: true)], used: [Int: Set<String>] = [:], i = 0
    while list.count < n {
        let k = min(n - list.count, 2 + next(5))
        for j in 0..<k { var m = names[next(names.count)]; while used[i, default: []].contains(m) { m = names[next(names.count)] }; used[i, default: []].insert(m); list.append(Person(id: list.count, name: m, father: i, order: j, passedAway: i < 20)) }
        i += 1
    }
    var f = Family(title: "", founder: names[0], language: l); f.rootID = 0; f.load(list); f.founder = names[0]; return f
}
/// Seconds a piece of work takes.
func seconds(_ w: () throws -> Void) rethrows -> Double { let a = DispatchTime.now().uptimeNanoseconds; try w(); return Double(DispatchTime.now().uptimeNanoseconds - a) / 1e9 }

extension XCTestCase {
    /// Answers every question, with the first or the second choice: afterwards nothing may be open, and no name may be lost.
    @discardableResult func complete(_ start: ImportProposal, _ f: Family, _ k: Int, _ text: String, file: StaticString = #filePath, line: UInt = #line) -> Family {
        var p = start, n = 0, e = FamilyEditor(f)
        while let q = p.questions.first, n < 20 {
            // nobody to choose: he types the name of the father
            if case let c = q.choices.filter({ $0.answer != .leaveOut }), !c.isEmpty { p.answer(q.id, c[min(k, c.count - 1)].answer) } else if q.allowsNewFather { p.answer(q.id, .childOfNew(Letters.hasArabic(text) ? "عمر" : "Ömer")) } else { break }
            n += 1
        }
        XCTAssertEqual(p.questions.count, 0, text, file: file, line: line)
        XCTAssertNoThrow(try p.apply(to: &e), file: file, line: line); let there = Set(e.family.allPeople.map { Letters.key($0.name) })
        for x in p.reading.entries where !x.isReference { XCTAssertTrue(there.contains(Letters.key(x.name)) || there.contains { $0.hasPrefix(Letters.key(x.name) + " ") || Letters.key(x.name).hasPrefix($0 + " ") }, "\(x.name) is lost: \(text)", file: file, line: line) }
        return e.family
    }
}
