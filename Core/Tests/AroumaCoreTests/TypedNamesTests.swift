import XCTest
@testable import AroumaCore

/// What people type on the page "add names", below محمد بن سعود العتيبي or Mehmet Yılmaz.
final class TypedNamesTests: XCTestCase {
    private let arab = Family(title: "العتيبي", founder: "محمد بن سعود العتيبي", language: .ar), turk = Family(title: "yılmaz", founder: "mehmet YILMAZ", language: .tr)
    private func read(_ s: String, _ f: Family) -> [String] { TypedNames.read(s, below: f.rootID!, in: f).map { $0.name + ($0.sex == .female ? " ♀" : "") + ($0.passedAway ? " †" : "") } }

    func testArabic() {
        for (s, o) in [("سعود", ["سعود"]), ("عبدالله وفهد", ["عبدالله", "فهد"]), ("خالد، ناصر؛ تركي\nبدر", ["خالد", "ناصر", "تركي", "بدر"]), ("وليد", ["وليد"]), ("الوليد وسارة ووضحى", ["الوليد", "سارة ♀", "وضحى ♀"]),
                       ("هيا بنت محمد", ["هيا ♀"]), ("خالد بن محمد العتيبي", ["خالد"]), ("فيصل محمد العتيبي", ["فيصل"]), ("خالد العتيبي", ["خالد"]), ("ناصر الله يرحمه", ["ناصر †"]), ("المرحوم بدر", ["بدر †"]), ("بدر رحمه الله", ["بدر †"]),
                       ("د. سلطان", ["د. سلطان"]), ("الشيخ تركي بن محمد", ["الشيخ تركي"]), ("حصة أم خالد", ["حصة أم خالد ♀"]), ("أبو فهد", ["أبو فهد"]), ("عبد الرحمن", ["عبد الرحمن"]), ("محمد علي", ["محمد علي"]), ("1- مشاري 2- مساعد", ["مشاري", "مساعد"]),
                       ("خالد بن سعد", ["خالد بن سعد"]), ("سعد راشد مشعل", ["سعد راشد مشعل"]), ("،", []), ("رحمه الله", [])] { XCTAssertEqual(read(s, arab), o, s) }
        XCTAssertEqual(TypedNames.read("ماجد 1405هـ", below: 1, in: arab).first?.birth?.year, 1405)
        XCTAssertEqual(TypedNames.apart("سعد راشد مشعل", below: 1, in: arab), ["سعد", "راشد", "مشعل"])
        for s in ["سعد", "فيصل محمد العتيبي", "محمد علي", "عبد الله", "سعد، راشد", ""] { XCTAssertNil(TypedNames.apart(s, below: 1, in: arab), s) }
    }
    func testTurkish() {
        XCTAssertEqual(turk.title, "Yılmaz"); XCTAssertEqual(turk.founder, "Mehmet Yılmaz"); XCTAssertEqual(turk.root?.name, "Mehmet")
        for (s, o) in [("ahmet", ["Ahmet"]), ("HASAN HÜSEYİN", ["Hasan Hüseyin"]), ("HUSEYIN", ["Hüseyin"]), ("ismail", ["İsmail"]), ("IRMAK", ["Irmak"]), ("Ali ve Veli", ["Ali", "Veli"]), ("Zeynep Nur, Elif ile Can", ["Zeynep Nur ♀", "Elif ♀", "Can"]),
                       ("Ayşe Yılmaz", ["Ayşe ♀"]), ("Mehmet oğlu Osman", ["Osman"]), ("Rahmetli Kemal", ["Kemal †"]), ("Fatma kız", ["Fatma ♀"]), ("Ali-Rıza", ["Ali-Rıza"]), ("Murat KAYA", ["Murat Kaya"]), ("Hacı Bekir", ["Hacı Bekir"]), ("McDonald", ["McDonald"])] { XCTAssertEqual(read(s, turk), o, s) }
        XCTAssertEqual(TypedNames.read("Emine d. 1950", below: 1, in: turk).first?.birth?.year, 1950)
    }
    /// The spelling in capitals is only touched where a whole word is small or large.
    func testCapitals() {
        XCTAssertEqual(Letters.cased("nasser BIN rashid al-mansouri", .en), "Nasser bin Rashid al-Mansouri"); XCTAssertEqual(Letters.cased("iris", .en), "Iris"); XCTAssertEqual(Letters.cased("John III", .en), "John III")
        XCTAssertEqual(Letters.cased("خالد", .ar), "خالد"); XCTAssertEqual(Letters.cased("çınar ailesi", .en), "Çınar Ailesi")
    }
    /// Whole sentences on the page of one man: relatives stand where they belong, and nothing that is no name becomes a child.
    func testSentences() throws {
        func says(_ s: String, _ f: Family) throws -> String {
            switch TypedNames.sentence(s, below: f.rootID!, in: f) {
            case .people(let p)?: var e = FamilyEditor(f); try p.apply(to: &e); return shape(e.family) + (p.questions.isEmpty ? "" : " ?")
            case .childless?: return "none"; case .wife?: return "wife"; case .unknown?: return "unknown"; case nil: return "-"
            }
        }
        var a = FamilyEditor(Family(title: "العتيبي", founder: "محمد", language: .ar)); try a.add("خالد", to: 1)
        for (s, o) in [("سعد وعياله سالم وماجد", "محمد(خالد,سعد(سالم,ماجد))"), ("ماجد وأخوه بندر", "-"), ("ماجد بن خالد وأخوه بندر", "محمد(خالد(ماجد,بندر))"), ("ولده سعد", "محمد(خالد,سعد)"), ("زوجته نورة", "wife"),
                       ("ما عنده عيال", "none"), ("ما عنده", "none"), ("ما أدري", "unknown"), ("سعد وفهد", "-"), ("سعد بن خالد", "-"), ("وليد", "-")] { XCTAssertEqual(try says(s, a.family), o, s) }
        let t = Family(title: "Kaya", founder: "Mehmet", language: .tr)
        for (s, o) in [("Ahmet ve çocukları Ali, Veli", "Mehmet(Ahmet(Ali,Veli))"), ("Ahmet, oğlu Ali", "Mehmet(Ahmet(Ali))"), ("ablam Selma", "Mehmet(Selma♀)"), ("eşi Fatma", "wife"), ("çocuğu yok", "none"), ("bilmiyorum", "unknown"), ("Ali ve Veli", "-"), ("Mehmet oğlu Osman", "-")] { XCTAssertEqual(try says(s, t), o, s) }
        XCTAssertEqual(read("Ahmet Mehmet Mustafa", t), ["Ahmet Mehmet Mustafa"]); XCTAssertEqual(TypedNames.apart("Ahmet Mehmet Mustafa", below: 1, in: t), ["Ahmet", "Mehmet", "Mustafa"])
        XCTAssertEqual(read("ماجد وأخوه بندر", arab), ["ماجد", "بندر"]); XCTAssertEqual(read("خالد محمد راشد", arab), ["خالد محمد راشد"])
    }
    func testAddedInOneStep() throws {
        var e = FamilyEditor(arab); let t = TypedNames.read("ناصر رحمه الله ١٤٢٠", below: 1, in: arab); XCTAssertEqual(t.count, 1)
        let id = try e.add(t[0], sex: .male, to: 1); XCTAssertTrue(e.family[id]!.passedAway); XCTAssertEqual(e.family[id]!.death?.year, 1420); e.undo(); XCTAssertNil(e.family[id])
    }
    /// A grandson typed on his grandfather's page goes below his own father; a stranger's child is never hung up in silence.
    func testSomebodyElsesChild() throws {
        var e = FamilyEditor(arab); let khalid = try e.add("خالد", to: 1); let f = e.family
        for s in ["سعد بن خالد", "سعد بن خالد بن محمد"] { let t = TypedNames.read(s, below: 1, in: f); XCTAssertEqual(t.map(\.name), ["سعد"], s); XCTAssertEqual(t.first?.below, khalid, s) }
        XCTAssertEqual(TypedNames.read("سعد بن تركي", below: 1, in: f).first?.foreign, "تركي")
        XCTAssertNil(TypedNames.read("سعد بن محمد", below: 1, in: f).first?.foreign)
        XCTAssertEqual(TypedNames.read("تركي رحمه الله رحمة واسعة", below: 1, in: f).map { $0.name + ($0.passedAway ? "†" : "") }, ["تركي†"])
        XCTAssertEqual(TypedNames.read("ناصر رحمه الله وأسكنه فسيح جناته", below: 1, in: f).map { $0.name + ($0.passedAway ? "†" : "") }, ["ناصر†"])
        let twins = TypedNames.read("توأم: طلال وفيصل", below: 1, in: f); XCTAssertEqual(twins.map(\.name), ["طلال", "فيصل"]); XCTAssertEqual(twins.map(\.note), ["توأم", "توأم"])
        XCTAssertEqual(TypedNames.read("بنتي نورة", below: 1, in: f).map(\.name), ["نورة"]); XCTAssertEqual(TypedNames.read("بنتي نورة", below: 1, in: f).first?.sex, .female)
        XCTAssertEqual(TypedNames.read("oğlum Murat", below: 1, in: turk).map(\.name), ["Murat"])
    }
}
