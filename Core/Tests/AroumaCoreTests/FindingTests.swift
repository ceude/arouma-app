import XCTest
@testable import AroumaCore

/// Searching the way people write, words for far relatives, who is asked for next, and who is left off a sheet.
final class FindingTests: XCTestCase {
    private func find(_ f: Family, _ q: String) -> String { NameSearch(f).ids(q).map { f[$0]!.name + "\($0)" }.joined(separator: ",") }
    func testNameAndSurname() {
        //              0      1     2     3      4        5         6
        var f = family("Osman(Hasan(Osman,Mehmet Ali),Hüseyin(Hasan),Ayşe♀)", title: "Yıldırım Ailesi"); f.founder = "Osman Yıldırım"
        for (q, o) in [("Osman Yıldırım", "Osman0,Osman2"), ("Hasan Yıldırım", "Hasan1,Hasan5"), ("hasan yıldırım", "Hasan1,Hasan5"), ("HASAN YILDIRIM", "Hasan1,Hasan5"), ("Mehmet Ali Yıldırım", "Mehmet Ali3"), ("Ayşe Yıldırım", "Ayşe6"), ("Osman oğlu Hasan Yıldırım", "Hasan1,Hasan5"), ("Hüseyin oğlu Hasan Yıldırım", "Hasan5"),
                       ("Hasan, Osman oğlu", "Hasan1,Hasan5"), ("Osman Hasan", "Hasan1,Osman2,Hasan5"), ("Hüseyin Hasan", "Hasan5"), ("Hasan Mehmet Ali", "Mehmet Ali3"), ("Hasan Osman Yıldırım", "Hasan1,Osman2,Hasan5"), ("rahmetli Hasan", "Hasan1,Hasan5"), ("Hacı Hasan Yıldırım", "Hasan1,Hasan5"),
                       // as before
                       ("Mehmet Ali", "Mehmet Ali3"), ("Hasan", "Hasan1,Hasan5"), ("Osman oğlu Hüseyin", "Hüseyin4"), ("Mehmet", "Mehmet Ali3"), ("Kemal Yıldırım", ""), ("Hasan Demir", "")] { XCTAssertEqual(find(f, q), o, q) }
        XCTAssertEqual(NameSearch(f).similar("Hasan Demir"), [1, 5]); XCTAssertEqual(NameSearch(f).similar("Hasn Demir"), [1, 5]); XCTAssertEqual(NameSearch(f).similar("Demir Hasan"), [1, 5]); XCTAssertEqual(NameSearch(f).similar("Kemal"), [])
        // names that were entered with the surname
        let k = family("Ali Kaya(Merve Kaya♀,Veli)", title: "Kaya"); XCTAssertEqual(find(k, "Merve Kaya"), "Merve Kaya1"); XCTAssertEqual(find(k, "Veli Kaya"), "Veli2")
        var l = f; l.language = .en; XCTAssertEqual(find(l, "Hasan Yıldırım"), "Hasan1,Hasan5")
    }
    func testArabicSearch() {
        //              0     1    2    3   4    5     6
        var f = family("ناصر(خالد(فهد,سعد♀),سعود(خالد(فهد),عمر))", title: "العتيبي"); f.founder = "ناصر العتيبي"
        for (q, o) in [("المرحوم خالد", "خالد1,خالد5"), ("خالد رحمه الله", "خالد1,خالد5"), ("المغفور له سعود", "سعود4"), ("أبو فهد", "خالد1,خالد5"), ("خالد أبو فهد", "خالد1,خالد5"), ("أبو عمر", "سعود4"), ("ابو خالد", "ناصر0,سعود4"), ("سعود أبو خالد", "سعود4"), ("الشيخ خالد بن سعود", "خالد5"), ("المرحوم خالد العتيبي", "خالد1,خالد5"), ("خالد بن سعود العتيبي", "خالد5"),
                       ("خالد", "خالد1,خالد5"), ("خالد بن سعود", "خالد5"), ("فهد خالد سعود", "فهد6"), ("أبو زيد", ""), ("أم فهد", "")] { XCTAssertEqual(find(f, q), o, q) }
        XCTAssertEqual(NameSearch(f).similar("خالد بن ماجد"), [1, 5])
        let g = family("ناصر(أبو فهد(سعد),خالد(فهد))"); XCTAssertEqual(find(g, "أبو فهد"), "أبو فهد1,خالد3"); XCTAssertEqual(NameSearch(g).ids("سعد بن أبي فهد"), [2])
    }
    func testWomenAreCounted() {
        for (n, s, o) in [(1, "سارة", "واحدة باسم سارة"), (3, "نورة", "ثلاث باسم نورة"), (2, "هند", "اثنتان باسم هند"), (12, "نورة", "12 باسم نورة"), (3, "ناصر", "ثلاثة باسم ناصر"), (1, "عمر", "واحد باسم عمر"), (0, "نورة", "لا أحد باسم نورة")] { XCTAssertEqual(NameSearch.heading(n, s, .ar), o) }
        XCTAssertEqual(NameSearch.heading(2, "ضياء", .ar, women: true), "اثنتان باسم ضياء")
        let f = family("ناصر(راشد(علي))"); XCTAssertEqual(NameSearch(f).hits("راشد", .ar)[0].generation, "الجيل الثاني")
    }
    func testAboInTheMiddle() {
        var f = family("أبو فهد(فهد(أبو بكر))", title: "العتيبي"); XCTAssertEqual(Lineage.childrenHeading(of: 0, in: f, .ar), "أبناء أبي فهد"); XCTAssertEqual(Lineage.text(1, in: f, .ar), "فهد بن أبي فهد"); XCTAssertEqual(Lineage.text(2, in: f, .ar, names: 1), "أبو بكر"); XCTAssertEqual(Lineage.branchName("أبو فهد", .ar), "فرع أبي فهد")
        XCTAssertEqual(Grammar.arabicTo("أبو فهد"), "لأبي فهد"); XCTAssertEqual(Grammar.afterNoun("أبوبكر"), "أبوبكر"); XCTAssertEqual(Grammar.afterNoun("خالد"), "خالد"); XCTAssertEqual(Letters.key("أبي فهد"), Letters.key("أبو فهد")); XCTAssertNotEqual(Letters.key("أبي"), Letters.key("أبو فهد"))
        XCTAssertTrue(ArtRequest.countLine(founder: "أبو فهد", names: 3, date: at(2026, 12, 15), .ar).hasPrefix("شجرة أبي فهد وذريته"))
        f.founder = "أبو فهد"; XCTAssertEqual(shape(read(NameList.message(f, .ar), into: empty()).family), shape(f))          // the message can still be pasted back
        for (t, o) in [("أبناء أبي فهد:\nفهد\nسعد", "أبو فهد(فهد,سعد)"), ("فهد بن أبي فهد\nسعد بن أبي فهد", "أبو فهد(فهد,سعد)"), ("سعد بن أبي بكر بن أبي زيد", "أبو زيد(أبو بكر(سعد))"), ("أبناء أبو فهد:\nفهد", "أبو فهد(فهد)"), ("أبناء ناصر:\nأبي", "ناصر(أبي)")] { XCTAssertEqual(shape(read(t, into: empty()).family), o, t) }
        XCTAssertEqual(FounderName("سعد بن أبي بكر العتيبي", title: "العتيبي").fathers, ["أبو بكر"])
    }
    func testFarRelatives() {
        let f = family("a(b(c(d(e(f(g))))),x,y♀,m♀(n(o(p(q)))))"), id = { (n: String) in f.allPeople.first { $0.name == n }!.id }
        for (a, b, ar, tr, en) in [("f", "x", "من أعمام أجدادك", "atalarınızdan birinin kardeşi", "a brother of one of your forefathers"), ("f", "y", "من عمّات أجدادك", "atalarınızdan birinin kız kardeşi", "a sister of one of your forefathers"), ("g", "x", "من أعمام أجدادك", "atalarınızdan birinin kardeşi", "a brother of one of your forefathers"), ("q", "x", "من أخوال أجدادك", "atalarınızdan birinin kardeşi", "a brother of one of your forefathers"), ("q", "y", "من خالات أجدادك", "atalarınızdan birinin kız kardeşi", "a sister of one of your forefathers"),
                                   ("e", "x", "عمّ جدّك", "dedenizin amcası", "your grandfather’s uncle"), ("f", "n", "من أقاربك", "akrabanız", "a distant cousin")] { let k = Kinship(id(a), id(b), in: f)!; XCTAssertEqual(k.title(.ar), ar); XCTAssertEqual(k.title(.tr), tr); XCTAssertEqual(k.title(.en), en) }
        XCTAssertTrue(Kinship(id("f"), id("x"), in: f)!.meeting(.tr)!.hasSuffix(": sizin 5 kuşak önceki atanız, onun babası")); XCTAssertTrue(Kinship(id("e"), id("x"), in: f)!.meeting(.tr)!.hasSuffix(": sizin dedenizin dedesi, onun babası"))
    }
    func testSoftEndings() {
        for (n, g) in [("Zülal", "Zülal’in"), ("Neval", "Neval’in"), ("Şevval", "Şevval’in"), ("Emsal", "Emsal’in"), ("Makbul", "Makbul’ün"), ("Mahsul", "Mahsul’ün"), ("Bilal", "Bilal’in"), ("Nihâl", "Nihâl’in"), ("Celâl", "Celâl’in"), ("Abdülcelal", "Abdülcelal’in"), ("Nurnihal", "Nurnihal’in"), ("İclal", "İclal’in"),
                       ("Ünal", "Ünal’ın"), ("Tuğrul", "Tuğrul’un"), ("Halil", "Halil’in"), ("Oktay", "Oktay’ın"), ("Murat", "Murat’ın"), ("Hanım", "Hanım’ın"), ("Vural", "Vural’ın"), ("Songül", "Songül’ün"), ("HASAN", "HASAN’ın"), ("Suat", "Suat’ın")] { XCTAssertEqual(Turkish.genitive(n), g) }
        XCTAssertEqual(Turkish.dative("Zülal"), "Zülal’e")
    }
    /// Who is asked for next, and who is not asked again.
    func testNextFather() throws {
        let f = family("محمد(خالد,سعود(علي),هند♀,فهد)"), n = { (i: Int, f: Family, l: Language?) in NameList.next(after: i, in: f, app: l)?.name }
        XCTAssertEqual([n(0, f, nil), n(1, f, nil), n(5, f, nil)], ["خالد", "فهد", "علي"]); XCTAssertEqual(NameList.open(in: f)?.name, "خالد")
        var e = FamilyEditor(f); try e.setChildless(1); XCTAssertEqual(NameList.open(in: e.family)?.name, "فهد"); XCTAssertEqual(n(0, e.family, nil), "فهد"); XCTAssertEqual(try FamilyFile.family(FamilyFile.data(e.family))[1]?.childless, true)
        try e.setChildless(5); XCTAssertNil(NameList.open(in: e.family)); try e.add("ناصر", to: 5); XCTAssertEqual(e.family[5]?.childless, false); try e.undo().map { _ in }; try e.setChildless(5, false); XCTAssertEqual(NameList.open(in: e.family)?.name, "فهد")
        try e.change(5) { $0.note = "مات صغيرًا" }; XCTAssertNil(NameList.open(in: e.family)); try e.change(5) { $0.note = "طبيب" }; XCTAssertNotNil(NameList.open(in: e.family))
        // outside Arabic the daughters follow the sons of their generation
        let t = family("Mehmet(Hatice♀,Kemal,Ayşe♀(Can),Ahmet(Ece♀,Efe))")
        XCTAssertEqual([n(0, t, nil), n(2, t, nil), n(1, t, nil), n(3, t, nil), n(7, t, nil)], ["Kemal", "Hatice", "Can", "Can", "Ece"]); XCTAssertEqual(n(0, t, .ar), "Kemal"); XCTAssertEqual(NameList.next(after: 2, in: t, app: .ar)?.name, "Can")
        XCTAssertEqual(NameList.next(after: 0, in: family("Mehmet(Hatice♀,Ayşe♀)"))?.name, "Hatice"); XCTAssertEqual(NameList.open(in: t)?.name, "Kemal"); XCTAssertNil(NameList.open(in: family("Mehmet(Ali)")))
    }
    func testLeftOff() {
        let f = family("سالم(ماجد(سارة♀(زيد)),نورة♀(تركي,بندر(هند♀)))"), h = ArtRequest.leftOff(f, choice: .hidden)
        XCTAssertEqual(h.daughters.map(\.name), ["نورة", "سارة"]); XCTAssertEqual(h.descendants.map(\.name), ["تركي", "بندر", "هند", "زيد"]); XCTAssertEqual(h.count, 6); XCTAssertEqual(ArtRequest.leftOff(f, choice: .count), h); XCTAssertTrue(ArtRequest.leftOff(f, choice: .names).isEmpty); XCTAssertTrue(ArtRequest.leftOff(f).isEmpty)
        var e = FamilyEditor(f); e.setDaughters(.hidden); XCTAssertEqual(Set(try! ArtRequest(e.family, art: .najd, app: .ar).notShown), Set((h.daughters + h.descendants).map(\.id))); XCTAssertEqual(ArtRequest.leftOff(e.family), h)
    }
}
