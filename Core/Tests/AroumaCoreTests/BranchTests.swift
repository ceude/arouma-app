import XCTest
@testable import AroumaCore

final class BranchTests: XCTestCase {
    let f = family("ناصر†(راشد(علي(فهد),سعد),خالد(علي))", title: "آل ناصر")
    /// Sends the branch of راشد (1), lets the relative work on it and takes it back.
    func round(_ work: (inout FamilyEditor) throws -> Void, meanwhile: (inout FamilyEditor) throws -> Void = { _ in }) throws -> (FamilyEditor, BranchReview) {
        var mine = FamilyEditor(f); let p = try mine.sendBranch(1, to: "سعد بن راشد"); guard case .branch(let q) = try FamilyFile.open(p.data()) else { throw FileProblem.damaged }
        var his = FamilyEditor(q.family()); try work(&his); try meanwhile(&mine)
        guard case .branch(let b) = try FamilyFile.open(his.family.returnBranch(by: "سعد بن راشد").data()) else { throw FileProblem.damaged }
        let s = try mine.receive(b); XCTAssertEqual(s.state, .returned); return (mine, try BranchReview(s, in: mine.family))
    }
    func id(_ n: String, _ f: Family) -> Int { f.allPeople.first { $0.name == n }!.id }

    func testOnlyTheBranchIsSent() throws {
        var e = FamilyEditor(f); try e.change(2) { $0.note = "سر" }; let p = try e.sendBranch(1, to: "سعد"), t = String(decoding: try p.data(), as: UTF8.self)
        XCTAssertFalse(t.contains("خالد")); XCTAssertFalse(t.contains("سر\"")); XCTAssertEqual(p.headLine, "راشد بن ناصر"); XCTAssertEqual(shape(p.family()), "راشد(علي(فهد),سعد)"); XCTAssertTrue(p.fileName().hasSuffix(".arouma")); XCTAssertFalse(p.isReturn)
    }
    func testNothingChanged() throws { let (_, r) = try round { _ in }; XCTAssertTrue(r.changes.isEmpty); XCTAssertEqual(r.summary(.ar).first, "لم يغيّر سعد شيئًا") }
    func testNewNames() throws {
        var (e, r) = try round { h in let a = try h.add("بدر", to: 1); try h.add("ماجد", to: a); try h.add("تركي", to: a); try h.add("هند", sex: .female, to: self.id("سعد", h.family)) }
        XCTAssertEqual(r.changes.map(\.kind), [.new, .new]); XCTAssertEqual(r.changes[0].title, "بدر بن راشد"); XCTAssertEqual(r.changes[0].detail.ar, "وله ابنان: ماجد وتركي"); XCTAssertEqual(r.changes[0].names, 3); XCTAssertEqual(r.summary(.ar).first, "أضاف سعد 4 أسماء"); XCTAssertEqual(r.summary(.tr).first, "سعد 4 isim ekledi")
        XCTAssertTrue(try r.apply(to: &e).isEmpty); XCTAssertEqual(shape(e.family), "ناصر†(راشد(علي(فهد),سعد(هند♀),بدر(ماجد,تركي)),خالد(علي))"); XCTAssertEqual(e.family.share(of: 1)?.state, .approved)
        e.undo(); XCTAssertEqual(shape(e.family), shape(f)); XCTAssertEqual(e.family.share(of: 1)?.state, .returned)
    }
    func testCorrections() throws {
        var (e, r) = try round { h in try h.rename(2, to: "عليّ الدين"); try h.setPassedAway(4, true); try h.change(4) { $0.birth = LifeDate(.hijri, 1370) } }
        XCTAssertEqual(r.changes.map(\.kind), [.changed, .changed]); XCTAssertTrue(r.changes.contains { $0.detail.ar.contains("صار: رحمه الله") }); XCTAssertEqual(r.corrected, 2); try r.apply(to: &e); XCTAssertTrue(e.family[4]!.passedAway); XCTAssertEqual(e.family[4]!.birth, LifeDate(.hijri, 1370))
    }
    func testMovedAndRemoved() throws {
        var (e, r) = try round { h in try h.move(3, to: 4); try h.delete(2, .deleteAll) }
        XCTAssertEqual(Set(r.changes.map(\.kind)), [.moved, .removed]); try r.apply(to: &e); XCTAssertEqual(shape(e.family), "ناصر†(راشد(سعد(فهد)),خالد(علي))")
    }
    func testRemovedTogether() throws { var (e, r) = try round { h in try h.delete(2, .deleteAll) }; XCTAssertEqual(r.changes.count, 1); XCTAssertEqual(r.changes[0].names, 2); XCTAssertEqual(r.removed, 2); XCTAssertEqual(r.summary(.ar).first, "حذف سعد اسمين"); try r.apply(to: &e); XCTAssertEqual(shape(e.family), "ناصر†(راشد(سعد),خالد(علي))") }
    func testLineByLine() throws { var (e, r) = try round { h in try h.add("بدر", to: 1); try h.delete(4, .deleteAll) }; r.accepted = Set(r.changes.filter { $0.kind == .new }.map(\.id)); try r.apply(to: &e); XCTAssertEqual(shape(e.family), "ناصر†(راشد(علي(فهد),سعد,بدر),خالد(علي))") }
    func testNothingAccepted() throws { var (e, r) = try round { h in try h.add("بدر", to: 1) }; r.accepted = []; try r.apply(to: &e); XCTAssertEqual(shape(e.family), shape(f)); XCTAssertEqual(e.family.share(of: 1)?.state, .approved) }
    func testOrder() throws { var (e, r) = try round { h in try h.reorder(4, to: 0) }; XCTAssertEqual(r.changes.map(\.kind), [.order]); try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(سعد,علي(فهد))") }
    func testOrderOfANewBrother() throws { var (e, r) = try round { h in try h.add("بدر", to: 1, at: 0) }; try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(بدر,علي(فهد),سعد)") }
    func testBothAddedTheSameName() throws { var (e, r) = try round({ h in let a = try h.add("بدر", to: 1); try h.add("ماجد", to: a) }, meanwhile: { m in try m.add("بدر", to: 1) }); XCTAssertNotNil(r.changes[0].conflict); try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(علي(فهد),سعد,بدر(ماجد))") }
    func testBothChangedTheSameName() throws { let (_, r) = try round({ h in try h.rename(4, to: "سعود") }, meanwhile: { m in try m.rename(4, to: "سعيد") }); XCTAssertNotNil(r.changes[0].conflict) }
    func testSameCorrectionTwiceIsNoChange() throws { let (_, r) = try round({ h in try h.rename(4, to: "سعود") }, meanwhile: { m in try m.rename(4, to: "سعود") }); XCTAssertTrue(r.changes.isEmpty) }
    func testOwnersAdditionsSurviveARemoval() throws { var (e, r) = try round({ h in try h.delete(2, .deleteAll) }, meanwhile: { m in try m.add("زيد", to: 2) }); XCTAssertNotNil(r.changes[0].conflict); try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(سعد,زيد)") }
    func testFatherDeletedMeanwhile() throws { var (e, r) = try round({ h in try h.add("زيد", to: 4) }, meanwhile: { m in try m.delete(4, .deleteAll) }); XCTAssertNotNil(r.changes[0].conflict); XCTAssertTrue(r.accepted.isEmpty); r.accepted = [r.changes[0].id]; XCTAssertEqual(try r.apply(to: &e).count, 1) }
    func testWrittenTwice() throws { let g = family("ناصر(راشد(علي,علي(فهد)))"); var e = FamilyEditor(g); let p = try e.sendBranch(1, to: "سعد"); var h = FamilyEditor(p.family()); try h.delete(2, .deleteAll); let r = try BranchReview(e.receive(h.family.returnBranch(by: "سعد")), in: e.family); XCTAssertEqual(r.changes.first?.detail.ar, "كان مكتوبًا مرتين") }
    func testMoveBelowNewName() throws { var (e, r) = try round { h in let a = try h.add("بدر", to: 1); try h.move(3, to: a) }; try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(علي,سعد,بدر(فهد))") }
    func testSendBack() throws { var (e, r) = try round { h in try h.add("بدر", to: 1) }; let p = try e.sendBack(r.share.id, message: "أكمل أبناء سعد"); XCTAssertFalse(p.isReturn); XCTAssertEqual(p.family().origin?.message, "أكمل أبناء سعد"); XCTAssertEqual(e.family.share(of: 1)?.state, .sent); var h = FamilyEditor(p.family()); try h.add("زيد", to: 4); let q = try BranchReview(e.receive(h.family.returnBranch(by: "سعد")), in: e.family); XCTAssertEqual(q.added, 2) }
    func testStrangers() throws { var e = FamilyEditor(f), o = FamilyEditor(family("ناصر(راشد)")); let p = try o.sendBranch(1, to: "x"); XCTAssertThrowsError(try e.receive(p)) { XCTAssertEqual($0 as? BranchProblem, .unknownBranch) }; XCTAssertThrowsError(try f.returnBranch(by: "x")) { XCTAssertEqual($0 as? BranchProblem, .notABranch) } }
    func testHostileReturn() throws {
        var e = FamilyEditor(f); var p = try e.sendBranch(1, to: "x"); p.returnedBy = "x"
        p.people[1].father = p.people[2].id; p.people[2].father = p.people[1].id; p.people.append(Person(id: 1, name: "z", father: 2)); p.people.append(Person(id: 5, name: "خالد", father: 1)); p.people.append(Person(id: -4, name: "q", father: 1))
        let r = try BranchReview(e.receive(p), in: e.family); try r.apply(to: &e); XCTAssertEqual(e.family.allPeople.count, e.family.count)
    }
    func testRows() throws {
        var e = FamilyEditor(f); XCTAssertEqual(BranchRow.all(f, .ar).map(\.who), ["لم يُرسل بعد", "لم يُرسل بعد"]); _ = try e.sendBranch(1, to: "سعد"); e.markOwnBranch(5); let r = BranchRow.all(e.family, .ar); XCTAssertEqual(r.map(\.title), ["فرع راشد", "فرع خالد"]); XCTAssertEqual(r.map(\.steps), [1, 3]); XCTAssertEqual(r[0].size, "4 أسماء"); XCTAssertEqual(r[0].status, "أُرسل، ذكّره"); XCTAssertEqual(r[1].who, "أنت")
    }
    func testSharesOfDeletedPeopleGo() throws { var e = FamilyEditor(f); _ = try e.sendBranch(1, to: "سعد"); try e.delete(1, .deleteAll); XCTAssertTrue(e.family.branches.isEmpty) }
    // MARK: as a message
    func text(_ edit: (String) -> String) throws -> (FamilyEditor, BranchReview) { var e = FamilyEditor(f); let p = try e.sendBranch(1, to: "سعد"); let s = try e.receive(text: edit(BranchText.write(p))); return (e, try BranchReview(s, in: e.family, careful: true)) }
    func testMessageUnchanged() throws { let (_, r) = try text { $0 }; XCTAssertTrue(r.changes.isEmpty, "\(r.changes)") }
    func testMessageWithNewNames() throws { var (e, r) = try text { $0.replacingOccurrences(of: "1.2 سعد", with: "1.2 سعد\n1.2.1 زيد\n1.3 بدر رحمه الله") }; XCTAssertEqual(r.changes.map(\.kind), [.new, .new], "\(r.changes)"); try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(علي(فهد),سعد(زيد),بدر†)") }
    func testMessageCorrected() throws { let (_, r) = try text { $0.replacingOccurrences(of: "1.2 سعد", with: "1.2 سعود") }; XCTAssertEqual(r.changes.map(\.kind), [.changed], "\(r.changes)"); XCTAssertEqual(r.changes.first?.detail.ar, "كان: سعد") }
    func testMessageCutOff() throws { let (_, r) = try text { $0.replacingOccurrences(of: "1.2 سعد\n", with: "") }; XCTAssertEqual(r.changes.map(\.kind), [.removed]); XCTAssertTrue(r.accepted.isEmpty) }
    func testMessageThroughWhatsApp() throws { let (_, r) = try text { "[12/3/2024, 9:41:07 PM] سعد: " + $0.replacingOccurrences(of: "1.2 سعد", with: "1.2 سعد\n1.2.1 زيد") }; XCTAssertEqual(r.changes.map(\.kind), [.new], "\(r.changes)") }
    func testMessageOnlyWithTheMissing() throws { var (e, r) = try text { t in "أبناء سعد: زيد، عمر\n" + t.split(separator: "\n").last! }; XCTAssertEqual(r.changes.map(\.kind), [.new, .new], "\(r.changes)"); try r.apply(to: &e); XCTAssertEqual(shape(e.family, 1), "راشد(علي(فهد),سعد(زيد,عمر))") }
    func testMessageWithoutNames() throws { var e = FamilyEditor(f); let p = try e.sendBranch(1, to: "سعد"); XCTAssertThrowsError(try e.receive(text: "شكرًا لكم " + BranchText.write(p).suffix(6))); XCTAssertThrowsError(try e.receive(text: "أبناء سعد: زيد")) }
    func testTurkishMessage() throws { let g = family("Nasuh(Raşit(Ali†,Elif♀),Halit)", title: "Çınar"); var e = FamilyEditor(g); let p = try e.sendBranch(1, to: "Ali"); let t = BranchText.write(p); XCTAssertTrue(t.contains("1.1 Ali, rahmetli")); let r = try BranchReview(e.receive(text: t + "\n1.3 Can"), in: e.family); XCTAssertEqual(r.changes.map(\.title), ["Raşit oğlu Can"]) }
    func testLargeBranch() throws {
        let b = bigFamily(2000); var e = FamilyEditor(b); let id = b.childIDs(of: 0)[0]; let n = b.branchCount(id); let p = try e.sendBranch(id, to: "x"); var r: BranchReview?
        XCTAssertLessThan(try seconds { r = try BranchReview(e.receive(text: BranchText.write(p)), in: e.family) }, 15); XCTAssertTrue(r!.changes.isEmpty, "\(n): \(r!.changes.prefix(3))")
    }
}

final class KinshipTests: XCTestCase {
    /// me = أنا
    let f = family("جد٤(جد٣(جدب†(جد†(والدي(أنا(ابني(حفيدي(ابنه))),أخي(ابن أخي(ابنه٢)),أختي♀(ابنها)),عمي(ابن عمي(ابن ابن عمي),بنت عمي♀),عمتي♀(ابن عمتي)),عم والدي(ابن عم والدي(هو))),عم جدي(بعيد(بعيد٢(بعيد٣)))))")
    func word(_ n: String, _ l: Language = .ar, _ g: Family? = nil, me: String = "أنا") -> String { let g = g ?? f; let a = g.allPeople.first { $0.name == me }!.id, b = g.allPeople.first { $0.name == n }!.id; return Kinship(a, b, in: g)!.title(l) }
    func testArabic() {
        for (n, w) in [("والدي", "والدك"), ("جد", "جدّك"), ("جدب", "جدّ والدك"), ("جد٣", "جدّ جدّك"), ("ابني", "ابنك"), ("حفيدي", "حفيدك"), ("ابنه", "ابن حفيدك"), ("أخي", "أخوك"), ("أختي", "أختك"), ("ابن أخي", "ابن أخيك"), ("ابنها", "ابن أختك"), ("عمي", "عمّك"), ("عمتي", "عمّتك"), ("ابن عمي", "ابن عمّك"), ("بنت عمي", "ابنة عمّك"), ("ابن عمتي", "ابن عمّتك"), ("ابن ابن عمي", "ابن ابن عمّك"), ("عم والدي", "عمّ والدك"), ("ابن عم والدي", "ابن عمّ والدك"), ("هو", "ابن ابن عمّ والدك"), ("عم جدي", "عمّ جدّك")] { XCTAssertEqual(word(n), w, n) }
        XCTAssertEqual(word("بعيد٣"), "من أبناء عمومتك"); XCTAssertEqual(word("أنا"), "أنت")
    }
    func testTurkish() { for (n, w) in [("والدي", "babanız"), ("جد", "dedeniz"), ("عمي", "amcanız"), ("عمتي", "halanız"), ("ابن عمي", "amcanızın oğlu"), ("بنت عمي", "amcanızın kızı"), ("ابن عمتي", "halanızın oğlu"), ("ابن ابن عمي", "amcanızın torunu"), ("عم والدي", "babanızın amcası"), ("ابن عم والدي", "babanızın amcasının oğlu"), ("أخي", "kardeşiniz"), ("أختي", "kız kardeşiniz"), ("ابن أخي", "yeğeniniz"), ("حفيدي", "torununuz"), ("بعيد٣", "amca soyundan")] { XCTAssertEqual(word(n, .tr), w, n) } }
    func testEnglish() { for (n, w) in [("والدي", "your father"), ("جدب", "your great-grandfather"), ("عمي", "your uncle"), ("عمتي", "your aunt"), ("ابن عمي", "your cousin"), ("أخي", "your brother"), ("ابن أخي", "your nephew"), ("هو", "your second cousin")] { XCTAssertEqual(word(n, .en), w, n) } }
    func testThroughTheMother() { let g = family("جد(أمي♀(أنا),خالي(ابنه),خالتي♀)"); XCTAssertEqual(word("خالي", .ar, g), "خالك"); XCTAssertEqual(word("خالتي", .ar, g), "خالتك"); XCTAssertEqual(word("ابنه", .ar, g), "ابن خالك"); XCTAssertEqual(word("خالي", .tr, g), "dayınız"); XCTAssertEqual(word("خالتي", .tr, g), "teyzeniz"); XCTAssertEqual(word("ابنه", .tr, g), "dayınızın oğlu"); XCTAssertEqual(word("جد", .ar, g), "جدّك لأمك") }
    func testPathAndWords() throws {
        let g = family("حمد(ناصر†(سعد(عبدالله),راشد))"); let k = try XCTUnwrap(Kinship(3, 4, in: g)); XCTAssertEqual(k.path, [3, 2, 1, 4]); XCTAssertEqual(k.ancestor, 1); XCTAssertEqual(k.headline(.ar), "راشد عمّك، أخو والدك سعد"); XCTAssertEqual(k.detailed(.ar, withName: true), "عمّك، أخو والدك سعد"); XCTAssertEqual(k.meeting(.ar), "ناصر بن حمد، رحمه الله: جدّك، ووالد راشد")
        let t = family("Hamdi(Nasuh†(Sadık(Ayhan),Raşit))"), q = try XCTUnwrap(Kinship(3, 4, in: t)); XCTAssertEqual(q.detailed(.tr, withName: true), "Amcanız, babanız Sadık’ın kardeşi"); XCTAssertEqual(q.headline(.tr), "Raşit, babanızın kardeşi"); XCTAssertEqual(q.meeting(.tr), "Hamdi oğlu Nasuh, rahmetli: sizin dedeniz, onun babası")
        XCTAssertNil(Kinship(3, 1, in: g)!.meeting(.ar)); XCTAssertNil(Kinship(3, 99, in: g))
    }
    func testEverybodyInALargeFamily() { let b = bigFamily(2000); XCTAssertLessThan(seconds { for p in b.allPeople { let k = Kinship(1500, p.id, in: b)!; XCTAssertEqual(k.path.first, 1500); XCTAssertEqual(k.path.last, p.id); for l in Language.allCases { XCTAssertFalse(k.title(l).isEmpty); XCTAssertFalse(k.inList(l).contains("  ")) } } }, 15) }
}

final class SearchTests: XCTestCase {
    let f: Family = { var e = FamilyEditor(family("حمد†(ناصر†(راشد(علي,ناصر(أحمد)),خالد(علي,محمد علي)),إبراهيم(علي))", title: "آل حمد")); e.setMe(3); return e.family }()
    func names(_ q: String) -> [String] { let s = NameSearch(f); return s.ids(q).map { Lineage.text($0, in: f, .ar, names: 2) } }
    func testByName() { XCTAssertEqual(names("علي").prefix(3), ["علي بن راشد", "علي بن خالد", "علي بن إبراهيم"]); XCTAssertTrue(names("علي").contains("محمد علي بن خالد")) }
    func testSpellings() { XCTAssertEqual(names("ابراهيم"), ["إبراهيم بن حمد"]); XCTAssertEqual(names("احمد"), ["أحمد بن ناصر"]); XCTAssertEqual(names("إبراهـــيم"), ["إبراهيم بن حمد"]) }
    func testBeginning() { XCTAssertEqual(names("إبر"), ["إبراهيم بن حمد"]); XCTAssertEqual(names("را"), ["راشد بن ناصر"]) }
    func testByLineage() { XCTAssertEqual(names("علي بن خالد"), ["علي بن خالد"]); XCTAssertEqual(names("ناصر بن راشد"), ["ناصر بن راشد"]); XCTAssertEqual(names("علي بن راشد بن ناصر"), ["علي بن راشد"]); XCTAssertEqual(names("علي خالد"), ["علي بن خالد"]) }
    func testTurkishLineage() { let t = family("Hamdi(Nasuh(Raşit(Nasuh),Halit(Ali)))"), s = NameSearch(t); XCTAssertEqual(s.ids("Raşit oğlu Nasuh"), [3]); XCTAssertEqual(s.ids("raşit"), [2]); XCTAssertEqual(s.ids("RAŞİT"), [2]); XCTAssertEqual(s.ids("Halit'in oğlu Ali"), [5]) }
    func testMistyped() { let s = NameSearch(f); XCTAssertEqual(s.ids("براهيم"), []); XCTAssertEqual(s.similar("إبراهم").count, 1); XCTAssertEqual(s.ids("زيد"), []); XCTAssertEqual(s.ids(""), []); XCTAssertEqual(s.ids("123"), []) }
    func testHits() { let h = NameSearch(f).hits("علي", .ar); XCTAssertEqual(h[0].generation, "الجيل الرابع"); XCTAssertEqual(h[1].relation, "ابن عمّك"); XCTAssertEqual(Set(h.map(\.lineage)).count, h.count); XCTAssertTrue(NameSearch(f).hits("ناصر", .ar).contains { $0.relation == "رحمه الله · جدّك" }) }
    func testHeading() { XCTAssertEqual(NameSearch.heading(9, "ناصر", .ar), "تسعة باسم ناصر"); XCTAssertEqual(NameSearch.heading(6, "Nasuh", .tr), "Altı Nasuh var"); XCTAssertEqual(NameSearch.heading(1, "Ali", .en), "One person named Ali") }
    func testDuplicates() { let g = family("ناصر(راشد(علي,علي),خالد(سعد(عمر,فهد)),بدر(سعد),سالم(خالد(عمر,زيد,فهد)))"); let d = DuplicatePair.find(in: g); XCTAssertEqual(d.count, 1); XCTAssertEqual(d[0].reason, .sameFather); XCTAssertFalse(d[0].text(in: g, .tr).isEmpty); XCTAssertTrue(DuplicatePair.find(in: f).isEmpty) }
    func testDuplicateBranches() { let g = family("ناصر(راشد(علي(عمر,فهد)),سالم(راشد(علي(عمر,فهد,زيد))))"); XCTAssertTrue(DuplicatePair.find(in: g).contains { $0.reason == .sameLineage }) }
    func testLists() { XCTAssertEqual(NameList.headline(f, .ar), "11 اسمًا · 5 أجيال"); XCTAssertEqual(NameList.sections(f, .ar).first?.people.count, 2); XCTAssertEqual(NameList.next(after: 0, in: f)?.name, "علي") }
    func testMessageIsReadAgain() { for g in [f, family("Nasuh†(Raşit(Ali,Elif♀),Halit†(Can))")] { let m = NameList.message(g, g.language); let r = read(m, into: empty(g.language)); XCTAssertEqual(shape(r.family), shape(g), m) } }
    // MARK: speed
    func testSearchSpeed() { let b = bigFamily(2000); var s: NameSearch?; XCTAssertLessThan(seconds { s = NameSearch(b) }, 2); XCTAssertLessThan(seconds { for q in ["علي", "ناصر", "محمد بن علي", "عبد", "سع"] { _ = s!.hits(q, .ar) } }, 6); XCTAssertLessThan(seconds { _ = DuplicatePair.find(in: b) }, 5) }
    func testLargeText() throws {
        for l in [Language.ar, .tr] { let b = bigFamily(2000, l); var out = "", stack = [(0, 0)]; while let (i, d) = stack.popLast() { out += String(repeating: "  ", count: d) + b[i]!.name + "\n"; stack += b.childIDs(of: i).reversed().map { ($0, d + 1) } }
            var p: ImportProposal?; let t = seconds { p = ImportProposal(text: out, into: empty(l)) }; XCTAssertLessThan(t, 15); XCTAssertEqual(p!.additions.count, 2000); XCTAssertTrue(p!.questions.isEmpty); var e = FamilyEditor(empty(l)); try p!.apply(to: &e); XCTAssertEqual(shape(e.family).replacingOccurrences(of: "†", with: ""), shape(b).replacingOccurrences(of: "†", with: "")); print("text 2000 \(l): \(t) s") }
    }
    func testLargeLineages() throws { let b = bigFamily(2000); let t = b.allPeople.map { p in ([p] + b.ancestors(of: p.id)).map(\.name).joined(separator: " بن ") }.joined(separator: "\n"); var p: ImportProposal?; let s = seconds { p = ImportProposal(text: t, into: empty()) }; XCTAssertLessThan(s, 20); XCTAssertEqual(p!.additions.count, 2000); print("lineages 2000: \(s) s") }
    func testLargeTable() throws { let b = bigFamily(2000); let d = NameList.workbook(b, .ar); var e = FamilyEditor(empty()); let s = try seconds { let p = try ImportProposal(file: d, name: "a.xlsx", into: e.family); try p.apply(to: &e) }; XCTAssertLessThan(s, 20); XCTAssertEqual(shape(e.family), shape(b)); print("table 2000: \(s) s") }
    func testLargeNameFatherTable() throws { let b = bigFamily(2000); let r = [["الاسم", "الأب", "الجد"]] + b.allPeople.dropFirst().map { p in [p.name, b.father(of: p.id)!.name, b.father(of: p.father!)?.name ?? ""] }; var p: ImportProposal?; let s = seconds { p = ImportProposal(table: Table(rows: r), into: empty()) }; XCTAssertLessThan(s, 30); XCTAssertGreaterThanOrEqual(p!.total, 1999); print("name/father 2000: \(s) s, questions \(p!.questions.count)") }
}
