import XCTest
@testable import AroumaCore

/// Tables as they are pasted out of a sheet: many titles, all orders of the columns, and grandsons who have the name of their grandfather.
/// « | » separates the cells, " / " the rows, "\n" stands inside a cell.
final class TableShapeTests: XCTestCase {
    private func pasted(_ s: String) -> Read {
        read(s.components(separatedBy: " / ").map { $0.components(separatedBy: "|").map { let c = $0.trimmingCharacters(in: .whitespaces); return c.contains("\n") ? "\"\(c)\"" : c }.joined(separator: "\t") }.joined(separator: "\n"))
    }
    /// Read without any question.
    private func check(_ cases: [(String, String)], line: UInt = #line) {
        for (t, tree) in cases { let r = pasted(t); XCTAssertEqual(shape(r.family), tree, t, line: line); XCTAssertEqual(r.proposal.questions.map(\.names), [], t, line: line) }
    }
    /// The answer chosen by the name it shows, for one question after the other.
    private func answer(_ t: String, _ titles: [String], line: UInt = #line) -> String {
        var p = pasted(t).proposal
        for x in titles {
            guard let q = p.questions.first, let c = q.choices.first(where: { $0.title[p.family.language] == x }) else { XCTFail("no choice \(x) in \(p.questions.map { $0.choices.map { $0.title[p.family.language] } })", line: line); break }
            p.answer(q.id, c.answer)
        }
        XCTAssertEqual(p.questions.count, 0, t, line: line); var e = FamilyEditor(p.family); XCTAssertNoThrow(try p.apply(to: &e), line: line); return shape(e.family)
    }

    func testTitles() {
        for t in ["أولاده", "أبناؤه", "عياله", "ذريته", "أنجب"] { check([("الاسم | \(t) / سالم | محمد، خالد / محمد | سالم، نورة", "سالم(محمد(سالم,نورة♀),خالد)")]) }
        for t in ["Babasının adı", "Babasının ismi", "Velisi", "Kimin çocuğu", "Kimin oğlu"] { check([("Adı | \(t) / Mehmet | / Ahmet | Mehmet / Zeynep | Ahmet", "Mehmet(Ahmet(Zeynep♀))")]) }
        for t in ["ابن من", "ابن مين", "ولد من", "ولي الأمر"] { check([("الاسم | \(t) / سالم | / محمد | سالم / نورة | محمد", "سالم(محمد(نورة♀))")]) }
        check([
            ("Adı | Çocuklarının adı / Mehmet | Ahmet, Hasan / Ahmet | Mehmet, Ayşe", "Mehmet(Ahmet(Mehmet,Ayşe♀),Hasan)"),
            ("Ata | Evlatlar / Mehmet | Ahmet, Hasan / Hasan | Ali", "Mehmet(Ahmet,Hasan(Ali))"),
            ("Adı | Kimlerin babası / Mehmet | Ahmet, Hasan / Hasan | Ali", "Mehmet(Ahmet,Hasan(Ali))"),
            ("Baba | Çocuk1 | Çocuk2 | 1. kız / Mehmet | Ahmet | Hasan | Ayşe / Ahmet | Mehmet | |", "Mehmet(Ahmet(Mehmet),Hasan,Ayşe♀)"),
            ("الجد الأكبر | الجد | الأب | الابن / سالم | محمد | علي | فهد", "سالم(محمد(علي(فهد)))"),
            ("الاسم | الأب | الجد | أبو الجد / فهد | علي | محمد | سالم", "سالم(محمد(علي(فهد)))"),
            ("الاسم | الوالدين / سالم | / محمد | سالم وهيلة / خالد | سالم وهيلة", "سالم(محمد,خالد)"),
            ("الاسم | صلة القرابة / سالم | الجد / محمد | ابن سالم / سالم | ابن محمد", "سالم(محمد(سالم))"),
            ("الاسم الثلاثي / محمد سالم خالد / فهد سالم خالد / سعد محمد سالم", "خالد(سالم(محمد(سعد),فهد))"),
        ])
        XCTAssertEqual(pasted("Ad | Babasının Adı | Annesinin Adı / Osman | | / Mehmet | Osman | Hatice").family.allPeople.last?.mother, "Hatice")
        XCTAssertEqual(pasted("الأب | الأم | الأبناء / سالم | هيلة | محمد، خالد").family.allPeople.dropFirst().map(\.mother), ["هيلة", "هيلة"])
    }
    func testNumbersInsteadOfNames() {
        check([
            ("رقم | الاسم | الأب / 1 | سالم | / 2 | محمد | 1 / 3 | سالم | 2", "سالم(محمد(سالم))"),
            ("Adı | Babası / Mehmet | / Ahmet | 1 / Mehmet | 2", "Mehmet(Ahmet(Mehmet))"),
            ("Kuşak | İsim / 1 | Mehmet / 2 | Ahmet / 3 | Mehmet / 2 | Hasan / 3 | Ali", "Mehmet(Ahmet(Mehmet),Hasan(Ali))"),
            // the generation tells which Mehmet it is
            ("Kuşak | Adı | Babası / 1 | Mehmet | / 2 | Ahmet | Mehmet / 3 | Mehmet | Ahmet / 4 | Ali | Mehmet", "Mehmet(Ahmet(Mehmet(Ali)))"),
        ])
        XCTAssertEqual(pasted("الجيل | الاسم / 1 | سالم / 2 | محمد / 2 | خالد / 3 | فهد").proposal.questions.map(\.names), [["فهد"]])
    }
    func testSeveralNamesInACell() {
        check([
            ("الأب | الأبناء / سالم | محمد\nخالد / خالد | سالم\nفهد", "سالم(محمد,خالد(سالم,فهد))"),
            ("Baba | Çocukları / Mehmet | Ahmet\nHasan / Hasan | Mehmet\nAli", "Mehmet(Ahmet,Hasan(Mehmet,Ali))"),
        ])
        let r = pasted("الاسم | الأب | ملاحظات / سالم | | جد العائلة\nيسكن في جدة / محمد | سالم | مهندس"); XCTAssertEqual(shape(r.family), "سالم(محمد)"); XCTAssertEqual(r.proposal.questions.count, 0)
    }
    func testEmptyCellsMeanTheSameAsAbove() {
        check([
            ("Mehmet | Ahmet | Mehmet / | | Ayşe / | Hasan | Ali", "Mehmet(Ahmet(Mehmet,Ayşe♀),Hasan(Ali))"),
            ("سالم | محمد | سالم / | | نورة / | خالد | سالم / | | أحمد", "سالم(محمد(سالم,نورة♀),خالد(سالم,أحمد))"),
        ])
    }
    /// A column of dates belongs to the people left of it.
    func testDates() {
        func years(_ t: String) -> [String] { pasted(t).family.allPeople.map { "\($0.name) \($0.birth?.year ?? 0)" }.sorted() }
        XCTAssertEqual(years("Baba | Doğum | Çocuk | Doğum / Mehmet | 1930 | Ahmet | 1955"), ["Ahmet 1955", "Mehmet 1930"])
        XCTAssertEqual(years("Mehmet | | 1930 / Ahmet | Mehmet | 1955 / Hasan | Mehmet | 1958"), ["Ahmet 1955", "Hasan 1958", "Mehmet 1930"])
        XCTAssertEqual(years("Ad | Baba | D.Tarihi / Mehmet | | 12.03.1930 / Ali | Mehmet | 1958"), ["Ali 1958", "Mehmet 1930"])
        XCTAssertEqual(years("الجيل 1 | الميلاد | الجيل 2 | الميلاد / سالم | 1930 | محمد | 1955 / | | خالد | 1960"), ["خالد 1960", "سالم 1930", "محمد 1955"].sorted())
    }
    /// A place or a job in the third column is no grandfather.
    func testPlacesAndJobs() {
        check([
            ("Ahmet | Mehmet | Konya / Hasan | Mehmet | Konya / Mehmet | Osman | Konya", "Osman(Mehmet(Ahmet,Hasan))"),
            ("سالم | محمد | الرياض / خالد | محمد | جدة / محمد | سعد | الدمام", "سعد(محمد(سالم,خالد))"),
        ])
        // a grandfather comes back among the people beside him, a surname does not
        check([("سالم | خالد | سالم / محمد | علي | سالم / خالد | علي | سالم / سالم | علي | سالم", "سالم(خالد(سالم),علي(محمد,خالد,سالم))")])
        XCTAssertFalse(pasted("Ahmet | Mehmet | Demir / Hasan | Mehmet | Demir / Mehmet | Ahmet | Demir").family.allPeople.contains { $0.name == "Demir" })
        // «جدة» is a town here and not the title of the grandfather: the first row holds people
        check([("سعد | محمد | سعد | جدة / محمد | سعد | | الرياض", "سعد(محمد(سعد))")])
        XCTAssertEqual(answer("Ahmet | Mehmet | Konya / Hasan | Mehmet | Konya / Mehmet | Ahmet | Konya", ["Mehmet"]), "Mehmet(Ahmet(Mehmet),Hasan)")
    }
    func testSurname() {
        check([
            ("Ad Soyad | Baba Adı / Mehmet Demir | / Ahmet Demir | Mehmet Demir / Mehmet Demir | Ahmet Demir", "Mehmet Demir(Ahmet Demir(Mehmet Demir))"),
            ("Ad Soyad | Baba Adı / Mehmet Demir | / Ahmet Demir | Mehmet / Mehmet Demir | Ahmet", "Mehmet(Ahmet(Mehmet))"),
        ])
    }
    func testHeadingsAndTotalsBetweenTheRows() {
        let r = pasted("الاسم | الأب / سالم | / محمد | سالم / فرع محمد | / سالم | محمد / المجموع الكلي | 3")
        XCTAssertEqual(shape(r.family), "سالم(محمد(سالم))"); XCTAssertEqual(r.proposal.questions.count, 0); XCTAssertEqual(r.proposal.skipped.map(\.line), [4, 6])
        // a line above a table without titles is left out, but not without a word
        for x in ["Qorvath", "Yılmaz ailesi"] { let r = pasted("\(x) / Ahmet | Mehmet / Hasan | Mehmet / Mehmet | Osman"); XCTAssertEqual(shape(r.family), "Osman(Mehmet(Ahmet,Hasan))", x); XCTAssertEqual(r.proposal.skipped.map(\.line), [1], x) }
    }
    /// The grandsons have the name of the grandfather, who has no row of his own.
    func testCousinsNamedAfterTheGrandfather() {
        check([
            ("الاسم | الأب | الجد / سالم | محمد | سالم / سالم | خالد | سالم", "سالم(محمد(سالم),خالد(سالم))"),
            ("Dede | Baba | Ad / Mehmet | Ahmet | Mehmet / Mehmet | Hasan | Mehmet", "Mehmet(Ahmet(Mehmet),Hasan(Mehmet))"),
            ("سالم | محمد | سالم / نورة | محمد | سالم / سالم | خالد | سالم / فهد | خالد | سالم", "سالم(محمد(سالم,نورة♀),خالد(سالم,فهد))"),
            ("Çocuk | Baba | Dede / Mehmet | Ahmet | Mehmet / Ayşe | Ahmet | Mehmet / Mehmet | Hasan | Mehmet / Ahmet | Mehmet | Ahmet", "Mehmet(Ahmet(Mehmet(Ahmet),Ayşe♀),Hasan(Mehmet))"),
            ("الاسم | الأب / محمد | سالم / خالد | سالم / سالم | محمد / سالم | خالد / فهد | سالم بن خالد", "سالم(محمد(سالم),خالد(سالم(فهد)))"),
            ("الاسم | الأب / سالم | / محمد | سالم / خالد | سالم / سالم | محمد / سالم | خالد / فهد | سالم بن خالد", "سالم(محمد(سالم),خالد(سالم(فهد)))"),
            // from the sons up to the fathers
            ("الاسم | الأب / سالم | محمد / نورة | محمد / سالم | خالد / محمد | سالم / خالد | سالم", "سالم(محمد(سالم,نورة♀),خالد(سالم))"),
            ("Baba | Ad / Mehmet | Ahmet / Ahmet | Mehmet / Ahmet | Ali /  | Mehmet", "Mehmet(Ahmet(Mehmet,Ali))"),
        ])
    }
    /// The rows run in a circle and fit in both directions: nobody is placed without an answer, and the answers lead to either family.
    func testCircles() {
        let two = "Ad | Baba / Mehmet | Hüseyin / Hüseyin | Mehmet / Ali | Mehmet / Mehmet | Ali"
        XCTAssertEqual(pasted(two).family.count, 0); XCTAssertEqual(answer(two, ["Hüseyin", "Hüseyin oğlu Mehmet"]), "Hüseyin(Mehmet(Hüseyin,Ali(Mehmet)))")
        let long = "Ad | Baba / Mehmet | Osman / Ahmet | Mehmet / Osman | Ahmet / Mehmet | Ahmet"
        XCTAssertEqual(answer(long, ["Osman"]), "Osman(Mehmet(Ahmet(Osman,Mehmet)))")
        let small = "الاسم | الأب / محمد | سالم / سالم | محمد"
        XCTAssertEqual(answer(small, ["سالم"]), "سالم(محمد(سالم))"); XCTAssertEqual(answer(small, ["سالم بن محمد"]), "محمد(سالم(محمد))")
        // with the years there is only one way
        check([("Ad | Baba | Doğum / Mehmet | Osman | 1930 / Osman | Mehmet | 1955", "Osman(Mehmet(Osman))")])
    }
}
