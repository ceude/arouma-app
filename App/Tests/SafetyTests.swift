import AroumaCore
import Foundation
import XCTest
@testable import AppModel

/// What must never happen: names that disappear, a purchase that is forgotten, a page or a file that belongs to another family.
@MainActor final class SafetyTests: XCTestCase {
    private func family(_ title: String, _ sons: [String]) -> Family {
        var e = FamilyEditor(Family(title: title, founder: "ناصر", language: .ar)); let r = e.family.rootID!
        for s in sons { _ = try? e.add(s, to: r) }
        return e.family
    }
    private func place() -> URL { bench.appendingPathComponent(UUID().uuidString, isDirectory: true) }

    // MARK: saving
    func testOlderStateNeverWins() async throws {
        let store = FamilyStore(folder: place()), s = Saver(store), old = family("آل وارف", ["راشد"]); var e = FamilyEditor(old); try e.add("خالد", to: old.rootID!); let new = e.family
        XCTAssertNil(s.save(new, 2)); XCTAssertNil(s.save(old, 1)); XCTAssertEqual(try store.load(new.id).family, new)
        try s.alone(new.id, 3) { try store.delete(new.id) }
        XCTAssertNil(s.save(new, 2)); XCTAssertFalse(store.contains(new.id), "a save that was still on its way brings nothing back")
    }
    func testFullPhone() async throws {
        let d = place(), a = newApp(folder: d); a.adopt(family("آل وارف", ["راشد"])); await a.waitForSaving(); let id = a.family!.id
        // a file in the place of the folder: nothing can be written
        let folder = a.store.folder, aside = d.appendingPathComponent("aside"); try FileManager.default.moveItem(at: folder, to: aside); try Data().write(to: folder)
        a.edit { e in try e.add("خالد", to: e.family.rootID!) }; await a.waitForSaving(); XCTAssertNotNil(a.alert); a.alert = nil
        let now = a.family!
        a.adopt(family("آل فلان", ["سعد"])); a.open(id); XCTAssertEqual(a.family, now, "the state that is not on the disk yet is not forgotten"); XCTAssertNotNil(a.alert)
        try FileManager.default.removeItem(at: folder); try FileManager.default.moveItem(at: aside, to: folder); a.alert = nil
        a.flush(); XCTAssertNil(a.alert); XCTAssertEqual(try a.store.load(id).family, now)
    }
    func testRestoreKeepsThePresent() async throws {
        let a = newApp(), old = family("آل وارف", ["راشد"]); a.adopt(old); a.flush()
        a.edit { e in try e.add("خالد", to: e.family.rootID!) }; let mine = a.family!          // not saved yet
        a.restore(old, replacing: true); XCTAssertEqual(a.family?.count, old.count)
        a.edit { $0.setTitle("آل فلان") }; a.flush(); a.edit { $0.setTitle("آل زيد") }; a.flush()
        let kept = a.store.history(old.id); XCTAssertTrue(kept.contains(mine), "the state before is still among the earlier ones")
        a.restore(mine, replacing: true); XCTAssertEqual(a.family?.count, mine.count)
    }
    func testStartWithoutTheLastFamily() async throws {
        let d = place(), p = MemoryPrefs(), a = newApp(prefs: p, folder: d); a.adopt(family("آل وارف", ["راشد"])); a.flush(); let id = a.family!.id
        p.set(UUID().uuidString, "family")
        let b = newApp(prefs: p, folder: d); XCTAssertEqual(b.family?.id, id); XCTAssertNil(b.alert)
        // a tree that cannot be read any more does not lock the others away
        let broken = UUID(), home = b.store.home(broken); try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true); try Data("x".utf8).write(to: home.appendingPathComponent("family.json")); p.set(broken.uuidString, "family")
        let c = newApp(prefs: p, folder: d); XCTAssertEqual(c.family?.id, id); XCTAssertNotNil(c.alert)
    }

    // MARK: from one tree to the other
    func testEmptyTreesAreNotKept() async {
        let a = newApp(); a.receive(Data([0x50, 0x4b, 3, 4, 0, 0]), name: "قائمة.xlsx"); XCTAssertNotNil(a.alert); XCTAssertNil(a.family); await a.waitForSaving(); XCTAssertTrue(a.store.list().isEmpty)
        a.begin(title: "آل وارف", founder: "", script: nil); a.closeFamily(); XCTAssertNil(a.family); XCTAssertEqual(a.others.count, 1, "a title that was typed stays")
    }
    func testBranchIsClosed() async throws {
        let owner = newApp(); owner.adopt(Demo.family(.ar)); let head = owner.family!.children(of: owner.family!.rootID!)[4], p = owner.edit { try $0.sendBranch(head.id, to: "أحمد") }!
        let a = newApp(); a.adopt(family("آل فلان", ["سعد"])); let own = a.family!
        a.receive(try p.data(), name: "فرع.arouma"); XCTAssertTrue(a.isBranch); a.edit { e in try e.add("ضاري", to: e.family.rootID!) }; let mine = a.family!
        a.receive(try p.data(), name: "فرع.arouma"); XCTAssertEqual(a.family, mine, "opened once more straight away: what was just typed stays")
        a.closeFamily(); XCTAssertEqual(a.family, own); XCTAssertEqual(a.others.count, 1)
        // sent once more with a remark: the relative reads it although he goes on with his own copy
        a.receive(try p.data(), name: "فرع.arouma"); XCTAssertNil(a.alert); let back = try a.family!.returnBranch(by: "أحمد")
        owner.receive(try back.data(), name: "x.arouma"); let again = owner.edit { try $0.sendBack(p.share, message: "ينقص ابن") }!
        a.receive(try again.data(), name: "فرع.arouma"); guard case .message(let t)? = a.alert else { return XCTFail("the remark is not shown") }; XCTAssertTrue(t.contains("ينقص ابن"))
        // only a branch on the phone: it is not opened by itself, the welcome offers it
        let b = newApp(); b.receive(try p.data(), name: "فرع.arouma"); b.closeFamily(); XCTAssertNil(b.family); XCTAssertEqual(b.others.count, 1)
    }

    func testNothingIsTakenOutUnasked() async throws {
        let owner = newApp(); owner.adopt(Demo.family(.ar)); let head = owner.family!.children(of: owner.family!.rootID!)[4], p = owner.edit { try $0.sendBranch(head.id, to: "أحمد") }!
        // the answer came as a message and lost its last name on the way
        var lines = BranchText.write(p).components(separatedBy: "\n"); let last = try XCTUnwrap(lines.lastIndex { $0.first?.isNumber == true }); lines.remove(at: last); let t = lines.joined(separator: "\n"), n = owner.family!.count
        let s = try XCTUnwrap(owner.edit { try $0.receive(text: t) }), r = try XCTUnwrap(Reviewing(s.id, in: owner.family!)); let c = try XCTUnwrap(r.review.changes.first { $0.kind == .removed }); XCTAssertFalse(r.takes(c)); XCTAssertTrue(r.approve(in: owner)); XCTAssertEqual(owner.family!.count, n)
        // sent once more with a new name, but the relative went on with his older copy
        let q = owner.edit { try $0.sendBranch(head.id, to: "أحمد") }!, cousin = newApp(); cousin.receive(try q.data(), name: "x.arouma")
        let new = try XCTUnwrap(owner.edit { try $0.add("ضاري", to: head.id) }); cousin.receive(try owner.edit { try $0.sendBranch(head.id, to: "أحمد") }!.data(), name: "x.arouma"); owner.receive(try cousin.family!.returnBranch(by: "أحمد").data(), name: "x.arouma")
        let z = try XCTUnwrap(Reviewing(q.share, in: owner.family!)); XCTAssertTrue(z.approve(in: owner)); XCTAssertTrue(owner.family!.contains(new))
    }

    // MARK: pages
    func testUndoAndPages() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); let r = a.family!.rootID!
        a.edit(announce: true) { try $0.add("ضاري", to: r) }; XCTAssertEqual(a.notice?.canUndo, true)
        a.edit { $0.setTitle("آل فلان") }; XCTAssertNil(a.notice, "\"undo\" would take back another step than the one it stands beside")
        a.go(.person(r)); a.go(.person(r)); XCTAssertEqual(a.path, [.person(r)])
        a.go(.editPerson(r)); a.leave(.person(r)); XCTAssertEqual(a.path.count, 2); a.leave(.editPerson(r)); XCTAssertEqual(a.path, [.person(r)])
    }
    func testKeptText() async throws {
        var t = KeptText(); let f = UUID(); XCTAssertNil(t.take(for: f))
        t.show("قديم", of: f); XCTAssertEqual(t.text, "قديم"); XCTAssertNil(t.take(for: f))
        t.show("مدموج", of: f); XCTAssertEqual(t.text, "مدموج", "what was joined elsewhere appears")
        t.text = "جديد"; t.show("آخر", of: f); XCTAssertEqual(t.text, "جديد"); XCTAssertNil(t.take(for: UUID()), "never into another tree"); XCTAssertEqual(t.take(for: f), "جديد"); XCTAssertNil(t.take(for: f))
    }
    func testDraftLeavesTheNoteAlone() async throws {
        var e = FamilyEditor(Demo.family(.ar)); let p = e.family.allPeople.first { $0.name == "راشد" }!, d0 = PersonDraft(p, .ar)
        try e.change(p.id) { $0.note = "ملاحظة" }
        var d = d0; d.name = "راشد الكبير"; try d.save(p.id, in: &e); XCTAssertEqual(e.family[p.id]?.note, "ملاحظة"); XCTAssertEqual(e.family[p.id]?.name, "راشد الكبير")
    }

    // MARK: lists
    func testAnswersStay() async throws {
        let a = newApp(); var f = family("آل وارف", ["راشد", "خالد"]); var e = FamilyEditor(f); for x in f.children(of: f.rootID!) { try e.add("علي", to: x.id) }; f = e.family; a.adopt(f)
        let ali = f.allPeople.filter { $0.name == "علي" }, i = Importing(textInto: f, childrenOf: nil); a.importing = i
        i.set("أبناء علي: فهد، سعد"); let q = try XCTUnwrap(i.questions.first); i.answer(q.id, .person(ali[1].id)); XCTAssertTrue(i.questions.isEmpty)
        i.type("أبناء علي: فهد، سعد\n"); try await Task.sleep(nanoseconds: 900_000_000); XCTAssertTrue(i.questions.isEmpty, "typing on does not ask again")
        XCTAssertTrue(i.apply(in: a)); XCTAssertEqual(a.family!.children(of: ali[1].id).map(\.name), ["فهد", "سعد"]); XCTAssertTrue(a.family!.pending.isEmpty)
        // other names: the same number of a question means something else now
        let k = Importing(textInto: f, childrenOf: nil); k.set("أبناء علي: فهد"); let q2 = try XCTUnwrap(k.questions.first); k.answer(q2.id, .person(ali[0].id)); k.set("أبناء علي: وائل"); XCTAssertEqual(k.questions.count, 1)
        // how a line is read comes first and does not throw away the other answers
        let s = Importing(textInto: f, childrenOf: nil); s.set("سعد راشد ناصر\nأبناء علي: فهد"); for _ in 0..<2 { guard let q = s.questions.first else { break }; s.answer(q.id, q.kind == .howToRead ? .reading(.lineage) : .person(ali[0].id)) }
        XCTAssertTrue(s.questions.isEmpty); s.set("سعد راشد ناصر\nأبناء علي: فهد\n"); XCTAssertTrue(s.questions.isEmpty)
    }

    // MARK: files
    func testFilesOfTwoFamilies() async throws {
        let a = newApp(shop: PracticeShop(owned: [Shop.product(.mahtut)])); await a.shop.refresh(); let m = a.files
        a.adopt(family("آل وارف", ["راشد", "خالد", "سعد"])); let u = await m.make(.chat), first = try XCTUnwrap(u), one = a.family!.id
        a.adopt(family("آل وارف", ["ماجد", "وائل", "غازي"])); XCTAssertNil(m.ready(.chat)); let v = await m.make(.chat), second = try XCTUnwrap(v)
        XCTAssertNotEqual(first, second); XCTAssertTrue(FileManager.default.fileExists(atPath: first.path)); a.open(one); XCTAssertEqual(m.ready(.chat), first)
        let names = try FileManager.default.contentsOfDirectory(atPath: m.folder.path); XCTAssertEqual(names.count, 2, "nothing half-finished lies beside the files: \(names)")
        // stopped, and another one asked for at once
        let w = Task { await m.make(.page(.a4)) }; try await Task.sleep(nanoseconds: 30_000_000); m.cancel(); XCTAssertNil(m.making); let x = Task { await m.make(.wallpaper) }; try await Task.sleep(nanoseconds: 5_000_000)
        let gone = await w.value; XCTAssertNil(gone); XCTAssertEqual(m.making?.kind, .wallpaper, "the stopped one that ends late does not touch the next"); _ = await x.value; XCTAssertNil(m.making)
        a.edit { $0.setTitle("..آل/وارف\n" + String(repeating: "طويل ", count: 80)) }; let l = await m.make(.chat), long = try XCTUnwrap(l); XCTAssertFalse(long.lastPathComponent.hasPrefix(".")); XCTAssertLessThan(long.lastPathComponent.utf8.count, 250)
    }
    func testMeasuredAgain() async {
        let a = newApp(); a.adopt(Demo.family(.ar)); await a.order.measure(); XCTAssertNotNil(a.order.check)
        a.order.choose(.mahtut); await a.order.measure(); XCTAssertNotNil(a.order.check, "chosen once more without a change")
    }
    func testPictureIsDrawnAgain() async throws {
        let a = newApp(); a.adopt(family("آل وارف", ["راشد", "خالد"])); a.tree.refresh(); await a.tree.waitUntilDrawn(); let s = try XCTUnwrap(a.tree.shown)
        try FileManager.default.removeItem(at: s.picture); a.tree.refresh(); await a.tree.waitUntilDrawn(); XCTAssertNotNil(a.tree.shown); XCTAssertTrue(FileManager.default.fileExists(atPath: s.picture.path))
    }

    // MARK: purchases
    func testPurchaseIsRemembered() async throws {
        let p = MemoryPrefs(), store = PracticeShop(), s = Shopping(store, prefs: p); let ok = await s.buy(Shop.product(.layl)); XCTAssertTrue(ok)
        // the next start: known at once, and also when the store has nothing to say
        let silent = PracticeShop(owned: [Shop.product(.layl)]); await silent.fallSilent(); let t = Shopping(silent, prefs: p); XCTAssertEqual(t.owned, [.layl]); await t.refresh(); XCTAssertEqual(t.owned, [.layl])
        // money back: gone for good
        await store.refund(Shop.product(.layl)); await s.refresh(); XCTAssertTrue(s.owned.isEmpty); XCTAssertTrue(Shopping(PracticeShop(), prefs: p).owned.isEmpty)
    }
    func testApprovalAndBreakingOff() async throws {
        let store = PracticeShop(answer: .pending), s = Shopping(store); let no = await s.buy(Shop.product(.sadu)); XCTAssertFalse(no); XCTAssertEqual(s.message, T.buyPending)
        await store.approve(Shop.product(.sadu)); await s.refresh(); XCTAssertEqual(s.owned, [.sadu]); XCTAssertNil(s.message)
        await store.breakOff(); await s.restore(); XCTAssertNil(s.message); XCTAssertFalse(s.busy)
        XCTAssertFalse(s.lacksPrice(.sadu)); await s.loadPrices(); XCTAssertFalse(s.lacksPrice(.sadu)); let x = Shopping(PracticeShop(fails: true)); await x.loadPrices(); XCTAssertTrue(x.lacksPrice(.sadu))
    }
}
