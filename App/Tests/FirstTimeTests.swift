import AroumaCore
import XCTest
@testable import AppModel

/// What went wrong for people who saw the app for the first time.
@MainActor final class FirstTimeTests: XCTestCase {
    /// A sentence in the field for one name: the grandsons go below their father, open questions go to the page of lists, and a wife is no child.
    @MainActor func testSentenceInTheField() {
        let (a, root) = began(), m = Adding(a, father: root); m.text = "خالد وعياله سالم وسعد"; XCTAssertTrue(m.add()); XCTAssertEqual(a.family?.children(of: root).map(\.name), ["خالد"]); XCTAssertEqual(a.family?.count, 4); XCTAssertEqual(a.notice?.canUndo, true); XCTAssertEqual(m.text, "")
        m.text = "زوجته نورة"; XCTAssertFalse(m.add()); XCTAssertEqual(a.family?.count, 4); XCTAssertNotNil(a.alert); XCTAssertEqual(m.text, "زوجته نورة"); a.alert = nil
        let k = a.family!.children(of: root)[0].id, s = a.family!.children(of: k)[0].id, n = Adding(a, father: s); n.text = "ما عنده عيال"; XCTAssertTrue(n.add()); XCTAssertEqual(a.family?[s]?.childless, true); XCTAssertEqual(a.family?.count, 4)
    }
    private func began(_ l: Language = .ar) -> (AppModel, Person.ID) { let a = newApp(l); a.begin(title: l == .ar ? "آل وارف" : "Çınar", founder: l == .ar ? "حمد بن راشد" : "Hamdi Çınar", script: l == .ar ? nil : .latn); return (a, a.family!.rootID!) }

    /// A list with open questions only is kept, counted, said, and can be answered later.
    func testOpenQuestionsAreKept() async {
        let (a, _) = began(), i = Importing(textInto: a.family!, childrenOf: nil); i.set("زيد بن فلان\nهند بنت علان")
        XCTAssertFalse(i.canAdd); XCTAssertTrue(i.canKeep); XCTAssertTrue(i.apply(in: a))
        XCTAssertEqual(a.family?.count, 1); XCTAssertEqual(a.family?.waitingNames, 4); XCTAssertEqual(a.notice?.text, T.pendingNames(4, .ar))
        a.undo(); XCTAssertEqual(a.family?.waitingNames, 0)
        // clear names and a question together: both are said
        let k = Importing(textInto: a.family!, childrenOf: nil); k.set("أبناء حمد: ناصر، علي\nزيد بن فلان"); XCTAssertTrue(k.canAdd); XCTAssertFalse(k.canKeep); XCTAssertTrue(k.apply(in: a))
        XCTAssertEqual(a.family?.count, 3); XCTAssertTrue(a.notice?.text.contains(T.pendingNames(a.family!.waitingNames, .ar)) == true, a.notice?.text ?? "")
    }
    /// The page is left with a name in the field: the name is kept and the line says so; a stranger's child is not hung up in silence.
    func testLeavingTheAddPage() async {
        let (a, root) = began(), m = Adding(a, father: root); m.text = "ناصر"; XCTAssertTrue(m.add(leaving: true)); XCTAssertEqual(a.notice?.canUndo, true); XCTAssertEqual(a.family?.count, 2)
        m.text = "سعد بن تركي"; XCTAssertFalse(m.add()); XCTAssertEqual(a.family?.count, 2); XCTAssertNotNil(a.alert); XCTAssertEqual(m.text, "سعد بن تركي")
        m.text = "سعد بن ناصر"; XCTAssertTrue(m.add()); let n = a.family!.children(of: root)[0].id; XCTAssertEqual(a.family?.children(of: n).map(\.name), ["سعد"]); XCTAssertEqual(a.notice?.text, T.addedBelow("سعد", "ناصر", .ar))
    }
    /// Three names of one touch are taken back with one touch.
    func testUndoOneTouch() async {
        let (a, root) = began(.tr), m = Adding(a, father: root); m.text = "Ali, Veli, Can"; XCTAssertTrue(m.add()); XCTAssertEqual(a.family?.count, 4); XCTAssertNotNil(a.lastChange); a.undo(); XCTAssertEqual(a.family?.count, 1)
    }
    /// "Who are you" is asked once and can be put aside, for this tree and for good.
    func testWhoAreYouCanWait() async {
        let p = MemoryPrefs(), a = newApp(prefs: p); a.adopt(Demo.family(.ar)); a.edit { $0.setMe(nil) }; XCTAssertTrue(a.asksWho); a.askWhoLater(); XCTAssertFalse(a.asksWho)
        a.setLetters(.large); XCTAssertEqual(newApp(prefs: p).letters, .large); a.setLetters(.phone); XCTAssertEqual(newApp(prefs: p).letters, .phone)
    }
    /// A date nobody can read does not throw away the rest of what was typed.
    func testWrongDateLeavesTheRest() async throws {
        let (a, root) = began(), was = PersonDraft(a.family!.root!, .ar); var d = was; d.birth = "قبل الحرب"; d.mother = "نورة"; XCTAssertTrue(d.birthIsWrong)
        let good = d.readable(was); XCTAssertTrue(good.canSave); a.edit { try good.save(root, in: &$0) }; XCTAssertEqual(a.family?.root?.mother, "نورة"); XCTAssertNil(a.family?.root?.birth)
    }
}
