import XCTest
@testable import AroumaCore

/// Small helpers the pages rely on.
final class PageHelpTests: XCTestCase {
    func testSoundOfSpellings() {
        for (a, n, s) in [("راشد", "Raşit", "Râşid"), ("رشيد", "Raşit", "Raşîd"), ("حامد", "Hamit", "Hâmid"), ("حميد", "Hamit", "Hamîd"), ("أسعد", "Esat", "Es’ad"), ("أسد", "Esat", "Esad"), ("محمد", "Muhammed", "Muhammed"), ("علي", "Ali", "Alî"), ("فاطمة", "Fatma", "Fâtma"), ("عثمان", "Osman", "Osmân"), ("يوسف", "Yusuf", "Yûsuf"), ("نور الدين", "Nur Eddin", nil)] as [(String, String, String?)] {
            XCTAssertEqual(SpellingSound.hint(a, for: n), s, n)
        }
        XCTAssertEqual(SpellingSound.hints(["راشد", "رشيد"], for: "Raşit"), ["Râşid", "Raşîd"])
        XCTAssertNil(SpellingSound.hint("خالد", for: "Mert"))
    }
    /// Several names of one touch are one step for "undo".
    func testOneTouchIsOneStep() throws {
        var e = FamilyEditor(Family(title: "آل وارف", founder: "حمد", language: .ar)); let r = try XCTUnwrap(e.family.rootID)
        try e.together { e in for n in ["ناصر", "علي", "عمر"] { try e.add(TypedName(name: n), sex: .male, passedAway: false, to: r) } }
        XCTAssertEqual(e.family.count, 4); XCTAssertEqual(e.lastNote?.kind, .add); XCTAssertEqual(e.lastNote?.others, 2)
        e.undo(); XCTAssertEqual(e.family.count, 1)
        // one single change stays what it was
        try e.together { e in try e.setPassedAway(r, true) }; XCTAssertTrue(e.canUndo); e.undo(); XCTAssertEqual(e.family.root?.passedAway, false)
    }
    func testChildrenOfDaughtersAreNamed() throws {
        var e = FamilyEditor(Family(title: "الحربي", founder: "سالم", language: .ar)); let r = try XCTUnwrap(e.family.rootID)
        let nora = try e.add("نورة", sex: .female, to: r), faisal = try e.add("فيصل", to: r); try e.add("تركي", to: nora); try e.add("بندر", to: nora); try e.add("ماجد", to: faisal)
        XCTAssertTrue(DaughterRule.leftOff(e.family, app: .ar).isEmpty)
        for d in [DaughterChoice.hidden, .count] { e.setDaughters(d); XCTAssertEqual(DaughterRule.leftOff(e.family, app: .ar).map(\.name), ["تركي", "بندر"]) }
        e.setDaughters(.names); XCTAssertTrue(DaughterRule.leftOff(e.family, app: .ar).isEmpty); e.setDaughters(.hidden); XCTAssertTrue(DaughterRule.leftOff(e.family, app: .tr).isEmpty)
    }
}
