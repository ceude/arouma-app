import XCTest
@testable import AroumaCore

final class ModelTests: XCTestCase {
    let f = family("ناصر†(راشد(علي(فهد),سعد),خالد(علي),نورة♀)")
    func id(_ n: String, _ f: Family? = nil, _ nth: Int = 0) -> Int { (f ?? self.f).allPeople.filter { $0.name == n }[nth].id }

    func testLookups() {
        XCTAssertEqual(f.count, 8); XCTAssertEqual(f.generations, 4); XCTAssertEqual(f.children(of: 0).map(\.name), ["راشد", "خالد", "نورة"]); XCTAssertEqual(f.ancestors(of: id("فهد")).map(\.name), ["علي", "راشد", "ناصر"])
        XCTAssertEqual(f.generation(of: id("فهد")), 4); XCTAssertEqual(f.mainBranch(of: id("فهد"))?.name, "راشد"); XCTAssertEqual(f.branchCount(id("راشد")), 4); XCTAssertTrue(f.hasDaughters); XCTAssertTrue(f.isAncestor(0, of: id("فهد"))); XCTAssertFalse(f.isAncestor(id("فهد"), of: 0))
    }
    func testAddAndUndo() throws {
        var e = FamilyEditor(f); let a = try e.add("بدر", to: id("خالد")); XCTAssertEqual(e.family.childIDs(of: id("خالد")).last, a); try e.add("هند", sex: .female, to: id("خالد"), at: 0)
        XCTAssertEqual(shape(e.family, id("خالد")), "خالد(هند♀,علي,بدر)"); e.undo(); e.undo(); XCTAssertEqual(e.family.allPeople, f.allPeople); e.redo(); e.redo(); XCTAssertEqual(shape(e.family, id("خالد")), "خالد(هند♀,علي,بدر)")
    }
    func testNamesAreCleaned() throws { var e = FamilyEditor(f); let a = try e.add("  بـــدر\u{200F} ", to: 0); XCTAssertEqual(e.family[a]!.name, "بدر"); XCTAssertThrowsError(try e.add("  \u{200F} ", to: 0)) }
    func testAddToNobody() { var e = FamilyEditor(f); XCTAssertThrowsError(try e.add("بدر", to: 999)) }
    func testMove() throws { var e = FamilyEditor(f); try e.move(id("علي"), to: id("خالد"), at: 0); XCTAssertEqual(shape(e.family), "ناصر†(راشد(سعد),خالد(علي(فهد),علي),نورة♀)"); e.undo(); XCTAssertEqual(shape(e.family), shape(f)) }
    func testNeverBelowOwnDescendant() { var e = FamilyEditor(f); XCTAssertThrowsError(try e.move(id("راشد"), to: id("فهد"))); XCTAssertThrowsError(try e.move(id("راشد"), to: id("راشد"))); XCTAssertThrowsError(try e.move(0, to: id("راشد"))); XCTAssertEqual(shape(e.family), shape(f)); XCTAssertNil(e.undo()) }
    func testReorder() throws { var e = FamilyEditor(f); try e.reorder(id("خالد"), to: 0); XCTAssertEqual(e.family.children(of: 0).map(\.name), ["خالد", "راشد", "نورة"]); try e.reorder(id("خالد"), to: 99); XCTAssertEqual(e.family.children(of: 0).last?.name, "خالد") }
    func testMerge() throws {
        let g = family("ناصر(راشد(علي(فهد),سعد),راشد†(علي(بدر),ماجد))"); var e = FamilyEditor(g); try e.merge(g.childIDs(of: 0)[1], into: g.childIDs(of: 0)[0])
        XCTAssertEqual(shape(e.family), "ناصر(راشد†(علي(فهد,بدر),سعد,ماجد))"); e.undo(); XCTAssertEqual(shape(e.family), shape(g))
    }
    func testDeleteAll() throws { var e = FamilyEditor(f); try e.delete(id("راشد"), .deleteAll); XCTAssertEqual(shape(e.family), "ناصر†(خالد(علي),نورة♀)"); e.undo(); XCTAssertEqual(shape(e.family), shape(f)) }
    func testDeleteKeepsChildren() throws { var e = FamilyEditor(f); try e.delete(id("راشد"), .keepChildren); XCTAssertEqual(shape(e.family), "ناصر†(علي(فهد),سعد,خالد(علي),نورة♀)"); XCTAssertEqual(e.family.count, 7) }
    func testDeleteFounderKeepsOneTree() throws { let g = family("ناصر(راشد(علي))"); var e = FamilyEditor(g); try? e.delete(0, .keepChildren); XCTAssertEqual(e.family.allPeople.count, e.family.count); XCTAssertNotNil(e.family.root) }
    func testPassedAway() throws { var e = FamilyEditor(f); try e.setPassedAway(id("علي"), true, death: LifeDate(.hijri, 1440)); XCTAssertTrue(e.family[id("علي")]!.passedAway); XCTAssertEqual(e.family[id("علي")]!.death?.year, 1440); e.undo(); XCTAssertFalse(e.family[id("علي")]!.passedAway) }
    func testAncestorAbove() throws { var e = FamilyEditor(f); let a = try e.addAncestor("حمد بن راشد"); XCTAssertEqual(e.family.rootID, a); XCTAssertEqual(e.family.count, 9); XCTAssertEqual(e.family.root?.name, "حمد"); XCTAssertEqual(e.family.founder, "حمد بن راشد"); e.undo(); XCTAssertEqual(e.family.rootID, 0); XCTAssertEqual(shape(e.family), shape(f)) }
    func testNotesInThreeLanguages() throws {
        var e = FamilyEditor(f); try e.rename(id("سعد"), to: "سعود"); let n = try XCTUnwrap(e.undo()); for l in Language.allCases { XCTAssertFalse(n.text(l).isEmpty) }
        for l in Language.allCases { XCTAssertFalse(EditProblem.unknownPerson.text(l).isEmpty) }
    }
    func testManyRandomStepsAndBack() throws {
        var e = FamilyEditor(bigFamily(120)); let start = shape(e.family); var s: UInt64 = 21; func n(_ k: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(max(1, k))) }
        var steps = 0
        for _ in 0..<180 {
            let all = e.family.allPeople.map(\.id), a = all[n(all.count)], b = all[n(all.count)]
            do { switch n(7) { case 0: try e.add("زيد", to: a); case 1: try e.move(a, to: b, at: n(5)); case 2: try e.reorder(a, to: n(6)); case 3: try e.merge(a, into: b); case 4: try e.delete(a, n(2) == 0 ? .deleteAll : .keepChildren); case 5: try e.rename(a, to: "عمر"); default: try e.setPassedAway(a, true) }; steps += 1 } catch is EditProblem {}
            XCTAssertEqual(e.family.allPeople.count, e.family.count)
            for p in e.family.allPeople { let k = e.family.children(of: p.id); XCTAssertTrue(k.allSatisfy { $0.father == p.id }); XCTAssertTrue(zip(k, k.dropFirst()).allSatisfy { $0.order < $1.order }) }
            if e.family.count < 20 { break }
        }
        let end = shape(e.family); XCTAssertGreaterThan(steps, 10)
        while e.undo() != nil {}; XCTAssertEqual(shape(e.family), start); while e.redo() != nil {}; XCTAssertEqual(shape(e.family), end)
    }
    // MARK: files
    /// Files from the days when the poet had a line of his own still open.
    func testOldPhrase() throws { let p = try JSONDecoder().decode(Phrase.self, from: Data("{\"kind\":\"poem\",\"first\":\"أ\",\"second\":\"ب\",\"poet\":\"ج\"}".utf8)); XCTAssertEqual(p, Phrase(kind: .poem, first: "أ", second: "ب")) }
    func testSaveAndLoad() throws {
        var e = FamilyEditor(f); e.setTitle("آل ناصر"); e.setDaughters(.count); e.setMe(id("فهد")); e.setPhrase(Phrase(kind: .poem, first: "أ", second: "ب")); e.setOrnament("dua", of: .najd, on: false); e.setPaper("a3", of: .najd); try e.change(1) { $0.birth = LifeDate(.hijri, 1350); $0.note = "x"; $0.mother = "منيرة" }
        _ = try e.sendBranch(id("راشد"), to: "سعد"); let d = try FamilyFile.data(e.family), g = try FamilyFile.family(d)
        XCTAssertEqual(g.allPeople, e.family.allPeople); XCTAssertEqual(g.title, "آل ناصر"); XCTAssertEqual(g.daughters, .count); XCTAssertEqual(g.artworks, e.family.artworks); XCTAssertEqual(g.phrase, e.family.phrase); XCTAssertEqual(g.branches, e.family.branches); XCTAssertEqual(try FamilyFile.data(g), d)
    }
    func testNewerFile() throws { var o = try JSONSerialization.jsonObject(with: FamilyFile.data(f)) as! [String: Any]; o["version"] = 99; XCTAssertThrowsError(try FamilyFile.family(JSONSerialization.data(withJSONObject: o))) { XCTAssertEqual($0 as? FileProblem, .newerVersion) } }
    func testMigration() throws {
        // an older format: "dead" instead of "late"
        var o = try JSONSerialization.jsonObject(with: FamilyFile.data(f)) as! [String: Any]; o["version"] = 0; o["people"] = (o["people"] as! [[String: Any]]).map { p -> [String: Any] in var q = p; q["dead"] = q.removeValue(forKey: "late"); return q }
        let g = try FamilyFile.family(JSONSerialization.data(withJSONObject: o), steps: [0: { o in o["people"] = (o["people"] as? [[String: Any]] ?? []).map { p -> [String: Any] in var q = p; if let d = q.removeValue(forKey: "dead") { q["late"] = d }; return q } }])
        XCTAssertEqual(shape(g), shape(f))
    }
    func testBrokenLinksLoseNobody() throws {
        var o = try JSONSerialization.jsonObject(with: FamilyFile.data(f)) as! [String: Any]; var p = o["people"] as! [[String: Any]]
        p[2]["father"] = 777; p[3]["father"] = p[3]["id"]; p.append(p[1]); o["people"] = p; let g = try FamilyFile.family(JSONSerialization.data(withJSONObject: o))
        XCTAssertEqual(g.allPeople.count, g.count); let kept = Set(g.allPeople.map(\.name)).union(g.pending.map(\.name)); XCTAssertTrue(Set(f.allPeople.map(\.name)).isSubset(of: kept), "\(kept)")
    }
    func testBackup() throws {
        let d = try FamilyFile.backup(f); guard case .family(let g) = try FamilyFile.open(d) else { return XCTFail() }; XCTAssertEqual(g.allPeople, f.allPeople); XCTAssertEqual(g.id, f.id)
        XCTAssertTrue(FamilyFile.backupName(family("ناصر", title: "آل/ناصر"), date: at(2026, 12, 5), zone: utc).hasSuffix(".arouma")); XCTAssertFalse(FamilyFile.backupName(family("ناصر", title: "آل/ناصر"), date: at(2026, 12, 5), zone: utc).contains("/"))
        for b in [Data(), Data("{}".utf8), Data("not json".utf8), Data("{\"kind\":\"arouma.family\"}".utf8), d.prefix(d.count / 2), Data("[1,2]".utf8)] { XCTAssertThrowsError(try FamilyFile.open(b)) { XCTAssertNotNil($0 as? FileProblem) } }
    }
    // MARK: folder
    func store(_ work: (FamilyStore, URL) throws -> Void) rethrows { let u = FileManager.default.temporaryDirectory.appendingPathComponent("arouma-\(UUID().uuidString)"); defer { try? FileManager.default.removeItem(at: u) }; try work(FamilyStore(folder: u), u) }
    func testStore() throws { try store { s, _ in try s.save(f); XCTAssertEqual(try s.load(f.id).family.allPeople, f.allPeople); XCTAssertNil(try s.load(f.id).recoveredFrom); XCTAssertEqual(s.list().count, 1); try s.delete(f.id); XCTAssertTrue(s.list().isEmpty); XCTAssertThrowsError(try s.load(f.id)) { XCTAssertEqual($0 as? FileProblem, .notFound) } } }
    func testDamagedFileIsRecovered() throws {
        try store { s, u in
            var e = FamilyEditor(f); try s.save(e.family, now: at(2026, 1, 1)); try e.add("بدر", to: 0); try s.save(e.family, now: at(2026, 1, 1, 13)); let file = s.home(f.id).appendingPathComponent("family.json")
            for bad in [Data(), Data("{".utf8), try Data(contentsOf: file).prefix(300)] {
                try bad.write(to: file); let l = try s.load(f.id, now: at(2026, 1, 2)); XCTAssertNotNil(l.recoveredFrom); XCTAssertGreaterThanOrEqual(l.family.count, f.count)
                XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: s.home(f.id).appendingPathComponent("damaged").path).isEmpty)          // the broken file is kept
                XCTAssertNil(try s.load(f.id).recoveredFrom)
            }
        }
    }
    func testNewerFileIsNotReplaced() throws {
        try store { s, u in
            try s.save(f); let file = s.home(f.id).appendingPathComponent("family.json"); var o = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]; o["version"] = 99; let d = try JSONSerialization.data(withJSONObject: o); try d.write(to: file)
            XCTAssertThrowsError(try s.load(f.id)) { XCTAssertEqual($0 as? FileProblem, .newerVersion) }; XCTAssertEqual(try Data(contentsOf: file), d)
        }
    }
    func testHistory() throws { try store { s, _ in var e = FamilyEditor(f); for d in 1...14 { try e.add("بدر \(["أ", "ب", "ج"][d % 3])", to: 0); try s.save(e.family, now: at(2026, 3, d)) }; let h = s.history(f.id); XCTAssertGreaterThan(h.count, 5); XCTAssertLessThanOrEqual(h.count, 12) } }
    func testRestore() throws { try store { s, _ in try s.save(f); var e = FamilyEditor(f); try e.add("بدر", to: 0); XCTAssertNil(try s.restore(e.family)); XCTAssertEqual(try s.load(f.id).family.count, f.count); XCTAssertNotNil(try s.restore(e.family, replacing: true)); XCTAssertEqual(try s.load(f.id).family.count, f.count + 1); XCTAssertNotEqual(f.asNewCopy().id, f.id) } }
    func testBackupLineAndLayouts() throws { try store { s, _ in try s.save(f); XCTAssertNil(s.lastBackup(f.id)); s.noteBackup(f.id, at: at(2026, 5, 1)); XCTAssertEqual(s.lastBackup(f.id), at(2026, 5, 1)); for l in Language.allCases { XCTAssertFalse(FamilyStore.backupLine(nil, l).isEmpty); XCTAssertNotEqual(FamilyStore.backupLine(nil, l), FamilyStore.backupLine(at(2026, 5, 1), l)) }; try s.saveLayout("{}", key: "ab12", of: f.id); XCTAssertEqual(s.layout(key: "ab12", of: f.id), "{}"); XCTAssertNil(s.layout(key: "zz", of: f.id)) } }
    // MARK: speed
    func testLargeFamily() throws {
        let big = bigFamily(2000); XCTAssertEqual(big.count, 2000); var d = Data(), g = big
        XCTAssertLessThan(try seconds { d = try FamilyFile.data(big) }, 3); XCTAssertLessThan(try seconds { g = try FamilyFile.family(d) }, 3); XCTAssertEqual(g.allPeople, big.allPeople)
        var e = FamilyEditor(big); XCTAssertLessThan(try seconds { for i in 0..<100 { try e.add("زيد", to: i); try e.move(1999 - i, to: i) }; while e.undo() != nil {} }, 5); XCTAssertEqual(shape(e.family), shape(big))
    }
    func testVeryDeepFamily() throws { var l = [Person(id: 0, name: "أ")]; for i in 1..<4000 { l.append(Person(id: i, name: "ب", father: i - 1)) }; var f = Family(title: "", founder: "أ", language: .ar); f.rootID = 0; f.load(l); XCTAssertEqual(f.generations, 4000); let g = try FamilyFile.family(FamilyFile.data(f)); XCTAssertEqual(g.count, 4000); _ = try ArtRequest(f, art: .najd, app: .ar) }
}
