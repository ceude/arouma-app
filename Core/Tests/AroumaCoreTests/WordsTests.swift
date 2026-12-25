import XCTest
@testable import AroumaCore

/// The words people read: kinship in the three languages, and the endings that depend on a number or a name.
final class WordsTests: XCTestCase {
    /// me: a son of sons. me2: his mother `mom` is a daughter of the tree. me3 and me4: grandchildren of `gm`, a daughter of the tree.
    private let f = family("g5(g4(g3(g2(f(me(son(gs(ggs(gggs(last)))),dau♀(ds,dd♀)),bro(neph(gn(ggn)),niece♀),sis♀(sn,sd♀)),unc(cou(cs(cg(cgg))),cod♀(cods)),aunt♀(aus,aud♀),mom♀(me2,sis2♀)),gunc(gco(sec),gcod♀),gaunt♀(gas),gm♀(fa(me3),mo♀(me4(kid)))),ggunc(ggc(t1(thr)))),v1(v2(v3(v4(v5)))))")
    private func id(_ n: String) -> Person.ID { f.allPeople.first { $0.name == n }!.id }
    private func kin(_ a: String, _ b: String) -> Kinship { Kinship(id(a), id(b), in: f)! }

    func testKinshipWords() {
        let list: [(String, String, String, String, String)] = [
            ("me", "f", "والدك", "babanız", "your father"),
            ("me", "g2", "جدّك", "dedeniz", "your grandfather"),
            ("me", "g3", "جدّ والدك", "babanızın dedesi", "your great-grandfather"),
            ("me", "g4", "جدّ جدّك", "dedenizin dedesi", "your great-great-grandfather"),
            ("me", "g5", "من أجدادك، قبلك بخمسة أجيال", "atalarınızdan, 5 kuşak önce", "your great-great-great-grandfather"),
            ("me", "son", "ابنك", "oğlunuz", "your son"),
            ("me", "dau", "ابنتك", "kızınız", "your daughter"),
            ("me", "gs", "حفيدك", "torununuz", "your grandson"),
            ("me", "ds", "حفيدك", "torununuz", "your grandson"),
            ("me", "dd", "حفيدتك", "torununuz", "your granddaughter"),
            ("me", "ggs", "ابن حفيدك", "torununuzun oğlu", "your great-grandson"),
            ("me", "gggs", "حفيد حفيدك", "torununuzun torunu", "your great-great-grandson"),
            ("me", "last", "من ذريتك", "soyunuzdan", "your great-great-great-grandson"),
            ("me", "bro", "أخوك", "kardeşiniz", "your brother"),
            ("me", "sis", "أختك", "kız kardeşiniz", "your sister"),
            ("me", "neph", "ابن أخيك", "yeğeniniz", "your nephew"),
            ("me", "niece", "ابنة أخيك", "yeğeniniz", "your niece"),
            ("me", "sn", "ابن أختك", "yeğeniniz", "your nephew"),
            ("me", "sd", "ابنة أختك", "yeğeniniz", "your niece"),
            ("me", "gn", "حفيد أخيك", "yeğeninizin oğlu", "your great-nephew"),
            ("me", "ggn", "من ذرية أخيك", "kardeşinizin soyundan", "your great-great-nephew"),
            ("me", "unc", "عمّك", "amcanız", "your uncle"),
            ("me", "aunt", "عمّتك", "halanız", "your aunt"),
            ("me", "cou", "ابن عمّك", "amcanızın oğlu", "your cousin"),
            ("me", "cod", "ابنة عمّك", "amcanızın kızı", "your cousin"),
            ("me", "aus", "ابن عمّتك", "halanızın oğlu", "your cousin"),
            ("me", "aud", "ابنة عمّتك", "halanızın kızı", "your cousin"),
            ("me", "cs", "ابن ابن عمّك", "amcanızın torunu", "your cousin’s son"),
            ("me", "cods", "ابن ابنة عمّك", "amcanızın torunu", "your cousin’s son"),
            ("me", "cg", "من أبناء عمومتك", "amcanızın torununun oğlu", "a grandchild of your cousin"),
            ("me", "cgg", "من أبناء عمومتك", "amca soyundan", "a descendant of your cousin"),
            ("me2", "mom", "والدتك", "anneniz", "your mother"),
            ("me2", "g2", "جدّك لأمك", "anne tarafından dedeniz", "your grandfather on your mother’s side"),
            ("me2", "g3", "جدّ والدتك", "annenizin dedesi", "your great-grandfather"),
            ("me2", "f", "خالك", "dayınız", "your uncle"),
            ("me2", "aunt", "خالتك", "teyzeniz", "your aunt"),
            ("me2", "me", "ابن خالك", "dayınızın oğlu", "your cousin"),
            ("me2", "sis", "ابنة خالك", "dayınızın kızı", "your cousin"),
            ("me2", "aus", "ابن خالتك", "teyzenizin oğlu", "your cousin"),
            ("me2", "aud", "ابنة خالتك", "teyzenizin kızı", "your cousin"),
            ("me2", "gunc", "عمّ والدتك", "annenizin amcası", "your mother’s uncle"),
            ("me2", "gaunt", "عمّة والدتك", "annenizin halası", "your mother’s aunt"),
            ("me", "gunc", "عمّ والدك", "babanızın amcası", "your father’s uncle"),
            ("me", "gaunt", "عمّة والدك", "babanızın halası", "your father’s aunt"),
            ("me", "gco", "ابن عمّ والدك", "babanızın amcasının oğlu", "your father’s cousin"),
            ("me", "gcod", "ابنة عمّ والدك", "babanızın amcasının kızı", "your father’s cousin"),
            ("me", "gas", "ابن عمّة والدك", "babanızın halasının oğlu", "your father’s cousin"),
            ("me", "sec", "ابن ابن عمّ والدك", "babanızın amcasının torunu", "your second cousin"),
            ("me3", "gm", "جدّتك", "babaanneniz", "your grandmother"),
            ("me3", "g2", "خال والدك", "babanızın dayısı", "your father’s uncle"),
            ("me3", "gaunt", "خالة والدك", "babanızın teyzesi", "your father’s aunt"),
            ("me3", "f", "ابن خال والدك", "babanızın dayısının oğlu", "your father’s cousin"),
            ("me3", "gas", "ابن خالة والدك", "babanızın teyzesinin oğlu", "your father’s cousin"),
            ("me4", "gm", "جدّتك لأمك", "anneanneniz", "your grandmother on your mother’s side"),
            ("me4", "g2", "خال والدتك", "annenizin dayısı", "your mother’s uncle"),
            ("me4", "gaunt", "خالة والدتك", "annenizin teyzesi", "your mother’s aunt"),
            ("me", "ggunc", "عمّ جدّك", "dedenizin amcası", "your grandfather’s uncle"),
            ("me", "ggc", "ابن عمّ جدّك", "dedenizin amcasının oğlu", "your grandfather’s cousin"),
            ("me", "thr", "من أبناء عمومتك", "amca soyundan", "your third cousin"),
            ("me", "v5", "من أبناء عمومتك", "amca soyundan", "your fourth cousin"),
            ("me", "sis2", "ابنة عمّتك", "halanızın kızı", "your cousin"),
            ("me", "me4", "ابن ابنة عمّة والدك", "babanızın halasının torunu", "your second cousin"),
        ]
        for (a, b, ar, tr, en) in list { let k = kin(a, b); XCTAssertEqual(k.title(.ar), ar, "\(a) \(b)"); XCTAssertEqual(k.title(.tr), tr, "\(a) \(b)"); XCTAssertEqual(k.title(.en), en, "\(a) \(b)") }
    }
    func testSharedAncestorOnTheMothersSide() {
        let k = kin("unc", "me4")
        XCTAssertTrue(k.meeting(.ar)!.hasSuffix(": جدّك، وجدّ والدة me4")); XCTAssertTrue(k.meeting(.tr)!.hasSuffix(": sizin dedeniz, onun annesinin dedesi")); XCTAssertTrue(k.meeting(.en)!.hasSuffix(": your grandfather, and me4’s great-grandfather"))
        let w = kin("fa", "kid")
        XCTAssertTrue(w.meeting(.ar)!.hasSuffix(": والدتك، وجدّة والد kid")); XCTAssertTrue(w.meeting(.tr)!.hasSuffix(": sizin anneniz, onun babasının büyükannesi")); XCTAssertTrue(w.meeting(.en)!.hasSuffix(": your mother, and kid’s great-grandmother"))
    }

    func testTurkishEndings() {
        for (n, g, d) in [("Ali", "Ali’nin", "Ali’ye"), ("Ayşe", "Ayşe’nin", "Ayşe’ye"), ("Rıza", "Rıza’nın", "Rıza’ya"), ("Ömer", "Ömer’in", "Ömer’e"), ("Yusuf", "Yusuf’un", "Yusuf’a"), ("Gül", "Gül’ün", "Gül’e"), ("Kemal", "Kemal’in", "Kemal’e"), ("Zuhal", "Zuhal’in", "Zuhal’e"), ("Resul", "Resul’ün", "Resul’e"), ("Şükrü", "Şükrü’nün", "Şükrü’ye"), ("Işık", "Işık’ın", "Işık’a"), ("Hamdi Çınar", "Hamdi Çınar’ın", "Hamdi Çınar’a")] { XCTAssertEqual(Turkish.genitive(n), g); XCTAssertEqual(Turkish.dative(n), d) }
    }
    func testArabicEndings() {
        for (n, w) in [("عمر", "لعمر"), ("البراء", "للبراء"), ("الحسن", "للحسن"), ("إلياس", "لإلياس"), ("الياس", "لالياس"), ("أحمد", "لأحمد")] { XCTAssertEqual(Grammar.arabicTo(n), w) }
        for (n, w) in [(1, "سؤال واحد"), (2, "سؤالان"), (3, "3 أسئلة"), (11, "11 سؤالًا"), (100, "100 سؤال"), (103, "103 أسئلة")] { XCTAssertEqual(Grammar.count(n, .question, .ar), w) }
        for (n, w) in [("نورة", true), ("نورة بنت سعد", true), ("أم خالد", true), ("العمة حصة", true), ("أحمد", false), ("عثمان بن عمر", false), ("العم سعد", false), ("", false)] { XCTAssertEqual(Grammar.isWoman(n), w, n) }
        for (n, w) in [(0, "حُفظ التعديل"), (1, "أُضيف اسم واحد"), (2, "أُضيف اسمان"), (5, "أُضيفت 5 أسماء"), (23, "أُضيف 23 اسمًا")] { XCTAssertEqual(EditNote(kind: .importNames, name: "", sex: .male, others: n).text(.ar), w) }
    }
    func testARelativeWhoIsAWoman() throws {
        var e = FamilyEditor(family("ناصر(راشد(علي,سعد),خالد)", title: "آل ناصر")); let p = try e.sendBranch(1, to: "نورة")
        var h = FamilyEditor(p.family()); try h.add("بدر", to: 1); try h.rename(2, to: "عليّان")
        let s = try BranchReview(e.receive(h.family.returnBranch(by: "نورة")), in: e.family).summary(.ar); XCTAssertEqual(s.first, "أضافت نورة اسمًا واحدًا"); XCTAssertEqual(s.second, "وعدّلت اسمًا واحدًا.")
    }
    func testNothingUnderstoodYet() {
        let p = ImportProposal(text: "كلام", into: empty()); for l in Language.allCases { XCTAssertFalse(p.summary(l).contains("لا أسماء")); XCTAssertFalse(p.summary(l).contains(" 0 ")) }
    }
    func testTitleWithThe() { XCTAssertEqual(Grammar.withoutThe("The Warif Family"), "Warif Family"); XCTAssertEqual(Grammar.withoutThe("Theodor"), "Theodor") }
    /// The store allows 30 letters for a name and 55 for the line below; a little room is left.
    func testStoreTextsFitTheStore() { for p in Shop.products { for l in Language.allCases { let t = Shop.storeText(p, l)!; XCTAssertLessThanOrEqual(t.name.count, 30, t.name); XCTAssertLessThanOrEqual(t.about.count, 45, t.about) } } }
}
