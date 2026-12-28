import AroumaCore
import XCTest
@testable import AppModel

@MainActor final class AppModelTests: XCTestCase {
    /// Apple wants the privacy page to open from inside the app too; every language opens at its own part of the page.
    func testPrivacyPage() {
        for l in [Language.ar, .tr, .en] { let u = T.privacyPage(l); XCTAssertEqual(u.scheme, "https"); XCTAssertEqual(u.path, "/arouma/privacy"); XCTAssertEqual(u.fragment, l.rawValue) }
    }
    func testFirstLanguage() async {
        XCTAssertEqual(AppModel.firstLanguage(["ar-SA"], region: "SA"), .ar)
        XCTAssertEqual(AppModel.firstLanguage(["en-SA"], region: "SA"), .ar)
        XCTAssertEqual(AppModel.firstLanguage(["en-US", "ar"], region: "US"), .ar)
        XCTAssertEqual(AppModel.firstLanguage(["tr-TR", "ar"], region: "TR"), .tr)
        XCTAssertEqual(AppModel.firstLanguage(["en-GB"], region: "TR"), .tr)
        XCTAssertEqual(AppModel.firstLanguage(["en-GB"], region: "GB"), .en)
        XCTAssertEqual(AppModel.firstLanguage([], region: nil), .ar)
    }
    func testDemoFamilies() async {
        for l in Language.allCases { let f = Demo.family(l); XCTAssertEqual(f.count, 53, "\(l)"); XCTAssertNotNil(f.me); XCTAssertTrue(f.hasDaughters); XCTAssertEqual(f.generations, 4) }
        XCTAssertTrue(SpellingItem.open(in: Demo.family(.tr, script: .arab)).isEmpty)
    }
    func testBeginAddAndComeBack() async {
        let d = bench.appendingPathComponent(UUID().uuidString), p = MemoryPrefs(), a = newApp(prefs: p, folder: d)
        XCTAssertNil(a.family)
        a.begin(title: "آل وارف", founder: "حمد بن راشد", script: nil)
        let root = a.family!.rootID!, m = Adding(a, father: root)
        XCTAssertTrue(m.isFirst); XCTAssertFalse(m.canAdd); XCTAssertFalse(m.add())
        m.text = "ناصر، علي ، عمر"; XCTAssertTrue(m.canAdd); XCTAssertTrue(m.add()); XCTAssertEqual(m.text, "")
        m.text = "نورة"; m.sex = .female; m.late = true; XCTAssertTrue(m.add())
        XCTAssertEqual(m.children.map(\.name), ["ناصر", "علي", "عمر", "نورة"]); XCTAssertEqual(m.children.last?.sex, .female); XCTAssertEqual(m.children.last?.passedAway, true)
        // what was pressed stays for the next name, unless the name itself says something else
        XCTAssertEqual(m.sex, .female); m.text = "فهد"; XCTAssertEqual(m.sex, .male); m.text = ""; m.sex = .male
        m.moved(from: IndexSet(integer: 0), to: 3); XCTAssertEqual(m.children.map(\.name), ["علي", "عمر", "ناصر", "نورة"])
        m.shift(m.children[3].id, by: -1); XCTAssertEqual(m.children.map(\.name), ["علي", "عمر", "نورة", "ناصر"])
        m.shift(m.children[3].id, by: 1); XCTAssertEqual(m.children.count, 4)
        XCTAssertNotNil(m.next)
        await a.waitForSaving()
        let b = newApp(.en, prefs: p, folder: d)
        XCTAssertEqual(b.family?.count, 5); XCTAssertEqual(b.family?.title, "آل وارف")
        a.undo(); a.undo(); a.undo(); XCTAssertEqual(a.family?.count, 4)
    }
    func testLanguageIsKept() async {
        let p = MemoryPrefs(), a = newApp(.ar, prefs: p); a.adopt(Demo.family(.tr)); a.setLanguage(.tr); XCTAssertEqual(a.family?.language, .tr); XCTAssertEqual(p.text("language"), "tr"); await a.waitForSaving()
    }
    func testNoticeAndMistakes() async {
        let a = newApp(); a.adopt(Demo.family(.ar)); let f = a.family!, s = f.allPeople.first { $0.name == "سليمان" }!, y = f.allPeople.first { $0.name == "يوسف" }!
        XCTAssertNotNil(a.edit(announce: true) { try $0.move(s.id, to: y.id) }); XCTAssertEqual(a.notice?.canUndo, true); XCTAssertTrue(a.notice!.text.contains("سليمان"))
        a.undo(); XCTAssertNil(a.notice); XCTAssertEqual(a.family?.father(of: s.id)?.id, f.rootID)
        // nobody can stand below his own son
        XCTAssertNil(a.edit { try $0.move(f.rootID!, to: y.id) }); if case .message(let t)? = a.alert { XCTAssertFalse(t.isEmpty) } else { XCTFail() }
    }
    func testPasteAnswerAndApply() async {
        let a = newApp(); a.adopt(Demo.family(.ar)); let n = a.family!.count
        let i = Importing(textInto: a.family!, childrenOf: nil); i.set("هزاع بن سليمان بن حمد\nزياد بن خالد بن ناصر\nنايف بن راشد\nقصي بن فلان الفلاني"); a.importing = i
        XCTAssertTrue(i.canAdd); XCTAssertFalse(i.questions.isEmpty)
        let q = i.questions[0]; XCTAssertFalse(q.text(.ar).isEmpty)
        if let c = q.choices.first { i.answer(q.id, c.answer); XCTAssertNil(i.question(q.id)) ; i.withdraw(q.id); XCTAssertNotNil(i.question(q.id)); i.answer(q.id, c.answer) }
        XCTAssertTrue(i.apply(in: a)); XCTAssertGreaterThan(a.family!.count, n); XCTAssertNotNil(a.notice)
        a.undo(); XCTAssertEqual(a.family!.count, n)
    }
    func testPersonDraft() async throws {
        var e = FamilyEditor(Demo.family(.ar)); let p = e.family.allPeople.first { $0.name == "راشد" }!
        var d = PersonDraft(p, .ar); XCTAssertTrue(d.canSave); XCTAssertTrue(d.late); XCTAssertTrue(d.birth.contains("1372"))
        let same = e.family; try d.save(p.id, in: &e); XCTAssertEqual(e.family, same, "opening and saving changes nothing")
        d.birth = "كلام"; XCTAssertTrue(d.birthIsWrong); XCTAssertFalse(d.canSave)
        d.birth = "1370"; d.late = false; d.name = "راشد الكبير"; d.mother = " نورة "; XCTAssertTrue(d.canSave)
        try d.save(p.id, in: &e); let q = e.family[p.id]!
        XCTAssertEqual(q.name, "راشد الكبير"); XCTAssertEqual(q.birth?.year, 1370); XCTAssertFalse(q.passedAway); XCTAssertNil(q.death); XCTAssertEqual(q.mother, "نورة")
    }
    func testDictation() async {
        func w(_ t: String, _ s: Double, _ l: Double = 0.3) -> Dictation.Word { .init(text: t, start: s, length: l) }
        XCTAssertEqual(Dictation.names([w("فهد", 0), w("عبد", 1.5), w("العزيز", 1.8), w("ناصر", 3), w("و", 3.35, 0.1), w("سعد", 3.5)]), ["فهد", "عبد العزيز", "ناصر", "سعد"])
        XCTAssertEqual(Dictation.names([w("عبد", 0), w("الله", 1.2)]), ["عبد الله"])
        XCTAssertEqual(Dictation.names([]), [])
    }
    func testBranchThereAndBack() async throws {
        let owner = newApp(); owner.adopt(Demo.family(.ar)); let head = owner.family!.children(of: owner.family!.rootID!)[4]
        let p = owner.edit { try $0.sendBranch(head.id, to: "أحمد") }!
        let cousin = newApp(); cousin.receive(try p.data(), name: "فرع.arouma"); XCTAssertTrue(cousin.isBranch); XCTAssertNil(cousin.alert)
        let root = cousin.family!.rootID!, first = cousin.family!.children(of: root)[1]
        let m = Adding(cousin, father: first.id); m.text = "وائل، غازي"; XCTAssertTrue(m.add())
        // opening the same file again keeps the work
        cousin.flush(); cousin.receive(try p.data(), name: "فرع.arouma"); XCTAssertEqual(cousin.family!.children(of: first.id).count, 2)
        let back = try cousin.family!.returnBranch(by: "أحمد")
        owner.receive(try back.data(), name: "x.arouma"); XCTAssertNil(owner.alert)
        guard case .branchReview(let id)? = owner.path.last else { return XCTFail() }
        let r = Reviewing(id, in: owner.family!)!; XCTAssertEqual(r.review.added, 2)
        r.set(r.review.changes[0], false); XCTAssertFalse(r.takes(r.review.changes[0])); r.set(r.review.changes[0], true)
        let n = owner.family!.count; XCTAssertTrue(r.approve(in: owner)); XCTAssertEqual(owner.family!.count, n + 2); XCTAssertEqual(owner.family!.share(of: head.id)?.state, .approved)
        // a stranger's branch
        let other = newApp(); other.receive(try back.data(), name: "x.arouma"); XCTAssertNotNil(other.alert)
    }
    /// A new family leaves the first one as it is, and both can be opened in turn.
    func testSeveralFamilies() {
        let a = newApp(); a.adopt(Demo.family(.tr)); let one = a.family!; XCTAssertTrue(a.others.isEmpty)
        a.begin(title: "Yıldız", founder: "Murat Yıldız", script: .latn, late: true); let two = a.family!; a.edit { e in _ = try e.add("Kerem", sex: .male, to: two.rootID!) }
        XCTAssertEqual(a.others.map(\.id), [one.id]); a.tree.selected = two.rootID
        a.open(one.id); a.home(); XCTAssertEqual(a.family, one); XCTAssertNil(a.tree.selected); XCTAssertEqual(a.others.map(\.count), [2])
        a.open(two.id); XCTAssertEqual(a.family?.count, 2); XCTAssertEqual(a.family?.title, "Yıldız")
    }
    func testBackup() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); a.flush()
        let u = try XCTUnwrap(a.backupFile()), d = try Data(contentsOf: u); XCTAssertEqual(u.pathExtension, "arouma")
        let keep = a.family!; a.edit { $0.setTitle("آل فلان") }; a.flush()
        a.receive(d, name: u.lastPathComponent); XCTAssertEqual(a.alert, .replace(keep))
        a.restoreBeside(keep); XCTAssertEqual(a.family?.title, keep.title); XCTAssertNotEqual(a.family?.id, keep.id); a.flush(); XCTAssertEqual(a.others.count, 1)
        a.restore(keep, replacing: true); XCTAssertEqual(a.family?.id, keep.id); XCTAssertEqual(a.family?.title, keep.title)
        let b = newApp(); b.receive(d, name: "x.arouma"); XCTAssertEqual(b.family?.count, keep.count); XCTAssertNil(b.alert)
        b.receive(Data("x".utf8), name: "y.arouma"); XCTAssertNotNil(b.alert)
        XCTAssertNotNil(a.workbookFile())
        a.deleteFamily(); XCTAssertEqual(a.others.count, 0); XCTAssertNotNil(a.family)
    }
    func testShop() async {
        let s = Shopping(PracticeShop()); await s.loadPrices(); await s.refresh()
        XCTAssertNotNil(s.onePrice); XCTAssertNotNil(s.allPrice); XCTAssertTrue(s.owned.isEmpty)
        let ok = await s.buy(Shop.product(.layl)); XCTAssertTrue(ok); XCTAssertEqual(s.owned, [.layl]); XCTAssertFalse(s.owns(.sadu))
        let all = await s.buy(Shop.allProduct); XCTAssertTrue(all); XCTAssertEqual(s.owned.count, 6); XCTAssertNil(s.allPrice)
        let w = Shopping(PracticeShop(answer: .pending)); let p = await w.buy(Shop.product(.layl)); XCTAssertFalse(p); XCTAssertEqual(w.message, T.buyPending)
        let x = Shopping(PracticeShop(fails: true)); await x.loadPrices(); XCTAssertTrue(x.missing); let y = await x.buy(Shop.product(.layl)); XCTAssertFalse(y); XCTAssertEqual(x.message, T.buyFailed); await x.restore(); XCTAssertEqual(x.message, T.pricesMissing)
        let z = Shopping(PracticeShop()); await z.restore(); XCTAssertEqual(z.message, T.restoredNone)
    }
    /// The button that was pressed shows that the store is asked, and no other.
    func testWhatIsBeingBought() async throws {
        let s = Shopping(PracticeShop(pause: 0.3)); XCTAssertNil(s.buying)
        let t = Task { await s.buy(Shop.product(.najd)) }; try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(s.busy); XCTAssertEqual(s.buying, Shop.product(.najd)); let second = await s.buy(Shop.allProduct); XCTAssertFalse(second)
        let ok = await t.value; XCTAssertTrue(ok); XCTAssertNil(s.buying); XCTAssertFalse(s.busy)
    }
    func testSteps() async {
        let a = newApp(); a.adopt(Demo.family(.ar)); let o = a.order
        XCTAssertEqual(o.steps.count, 5); XCTAssertEqual(o.step(.phrase)?.number, 2); XCTAssertEqual(o.next(after: .artwork(.layl)), .daughters); XCTAssertEqual(o.next(after: .check), .buy)
        a.setLanguage(.tr); XCTAssertEqual(o.steps.count, 4); XCTAssertEqual(o.step(.phrase)?.number, 1); XCTAssertEqual(o.next(after: .artwork(.layl)), .phrase)
        a.setLanguage(.ar); a.begin(title: "x", founder: "حمد", script: nil); XCTAssertEqual(o.steps.count, 4)
        XCTAssertEqual(OrderModel.room(.mahtut, .wall), "wall"); XCTAssertEqual(OrderModel.room(.layl, .wall), "huge"); XCTAssertEqual(OrderModel.room(.sadu, .a4), "desk")
        XCTAssertEqual(OrderModel.sized(.wall, .mahtut).title, "300 × 200"); XCTAssertEqual(OrderModel.sized(.wall, .layl).title, "140 × 200")
    }
    /// Words that are chosen are seen, even if they had been switched off.
    func testChosenWordsAreShown() async {
        let a = newApp(); a.adopt(Demo.family(.tr)); a.order.choose(.najd); a.edit { $0.setOrnament("dua", of: .najd, on: false) }
        a.order.write(Phrase(kind: .none)); XCTAssertTrue(a.family!.artworks[.najd]!.off.contains("dua"))
        a.order.write(Phrase(kind: .poem, first: "Biz bir aileyiz")); XCTAssertFalse(a.family!.artworks[.najd]!.off.contains("dua")); XCTAssertEqual(a.family?.phrase.first, "Biz bir aileyiz")
    }
    /// The artwork on a photo is as large as it would be on that wall.
    func testSizeOnPhoto() async {
        // a phone held upright, 2.5 m away, 26 mm: 2.5 m of wall from side to side
        let k = TrueSize.pointsPerMetre(photo: 3024, 4032, view: 390, 520, metres: 2.5, lens: 26); XCTAssertEqual(390 / k, 2.5, accuracy: 0.05)
        XCTAssertEqual(TrueSize.pointsPerMetre(photo: 3024, 4032, view: 390, 520, metres: 5, lens: 26), k / 2, accuracy: 0.01); XCTAssertEqual(TrueSize.pointsPerMetre(photo: 3024, 4032, view: 390, 520, metres: 5, lens: 52), k, accuracy: 0.01)
        XCTAssertEqual(TrueSize.pointsPerMetre(photo: 1512, 2016, view: 390, 520, metres: 2.5, lens: nil), k, accuracy: 0.01); XCTAssertEqual(TrueSize.pointsPerMetre(photo: 0, 0, view: 390, 520, metres: 2, lens: nil), 0)
        XCTAssertEqual(TrueSize.lens(["{Exif}": ["FocalLenIn35mmFilm": 77]]), 77); XCTAssertNil(TrueSize.lens([:])); XCTAssertEqual(T.metres(2.5, .tr), "\u{2066}2,5\u{2069} m"); XCTAssertEqual(T.centimetres(297, .ar), "30 سم")
    }
    func testIcons() async {
        for i in Icon.allCases {
            let p = VectorPath.read(i.rawValue); XCTAssertGreaterThan(p.count, 1, "\(i)"); guard case .move = p[0] else { XCTFail("\(i)"); continue }
            for s in p { switch s { case .move(let x, let y), .line(let x, let y), .curve(_, _, _, _, let x, let y): XCTAssertTrue((0...24).contains(x) && (0...24).contains(y), "\(i) \(x) \(y)"); case .close: break } }
        }
        XCTAssertEqual(VectorPath.read("M1 2h3v-1l.5.5z"), [.move(1, 2), .line(4, 2), .line(4, 1), .line(4.5, 1.5), .close])
    }
    func testTexts() async {
        // no text is missing, and nobody forgot a language
        for l in Language.allCases {
            for s in [T.addCount(1, l), T.addCount(3, l), T.linesLeft(0, l), T.linesLeft(2, l), T.moreQuestions(5, l), T.pendingNames(2, l), T.pendingNames(12, l), T.step(1, of: 4, l), T.branchInText("", l), T.sendBranchOf("Yusuf", l)] { XCTAssertFalse(s.isEmpty); XCTAssertFalse(s.contains("Optional")) }
        }
        XCTAssertEqual(T.treeOf("آل وارف", .ar), "شجرة آل وارف"); XCTAssertEqual(T.treeOf("شجرة الوارف", .ar), "شجرة الوارف")
    }
}
