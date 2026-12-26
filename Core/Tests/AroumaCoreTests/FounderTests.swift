import XCTest
@testable import AroumaCore

/// The oldest ancestor: his name out of everything people type around it.
final class FounderTests: XCTestCase {
    /// name | plate | fathers, † when the text says that he has passed away, ♀ for a woman
    private func see(_ s: String, _ title: String = "") -> String { let n = FounderName(s, title: title); return n.name + (n.sex == .female ? "♀" : "") + (n.passedAway ? "†" : "") + "|" + n.plate + "|" + n.fathers.joined(separator: "،") }

    func testArabic() {
        for (s, o) in [
            ("المرحوم سعود العتيبي", "سعود†|سعود العتيبي|"), ("الدكتور فهد", "فهد|الدكتور فهد|"), ("الدكتور محمد العتيبي", "محمد|الدكتور محمد العتيبي|"), ("السيد محمد العتيبي", "محمد|السيد محمد العتيبي|"), ("الأمير فيصل", "فيصل|الأمير فيصل|"),
            ("الجد سعود", "سعود|الجد سعود|"), ("العم صالح", "صالح|العم صالح|"), ("الوالد محمد", "محمد|الوالد محمد|"), ("د. محمد العتيبي", "محمد|د. محمد العتيبي|"), ("م. سعد العتيبي", "سعد|م. سعد العتيبي|"), ("شيخ محمد", "محمد|شيخ محمد|"), ("حاج محمد", "محمد|حاج محمد|"),
            ("الشيخ عبد الرحمن العتيبي", "عبد الرحمن|الشيخ عبد الرحمن العتيبي|"), ("الشيخ أبو فهد", "أبو فهد|الشيخ أبو فهد|"), ("الله يرحمه سعود", "سعود†|سعود|"), ("١- سعود", "سعود|سعود|"), ("الشيخ/ محمد العتيبي", "محمد|الشيخ/ محمد العتيبي|"), ("سيف الإسلام الدوسري", "سيف الإسلام|سيف الإسلام الدوسري|"),
            // not in the reports
            ("المرحوم بإذن الله الشيخ محمد بن سعود", "محمد†|الشيخ محمد بن سعود|سعود"), ("جدي سعود رحمه الله", "سعود†|سعود|"), ("جدنا الأكبر ناصر بن حمد", "ناصر|ناصر بن حمد|حمد"), ("د.محمد", "محمد|د. محمد|"), ("(1) سعود", "سعود|سعود|"), ("المغفور له فهد العتيبي", "فهد†|فهد العتيبي|"),
            ("عبد رب النبي الشمري", "عبد رب النبي|عبد رب النبي الشمري|"), ("زين العابدين", "زين العابدين|زين العابدين|"), ("محمد بن عبد الله بن سعود العتيبي", "محمد|محمد بن عبد الله بن سعود العتيبي|عبد الله،سعود"), ("محمد (رحمه الله)", "محمد†|محمد|"), ("نورة بنت سعد", "نورة♀|نورة بنت سعد|سعد"), ("العمة حصة", "حصة♀|العمة حصة|"),
            // as before
            ("حمد بن راشد", "حمد|حمد بن راشد|راشد"), ("ناصر", "ناصر|ناصر|"), ("محمد العتيبي", "محمد|محمد العتيبي|"), ("عبدالله", "عبدالله|عبدالله|"), ("أبو فهد", "أبو فهد|أبو فهد|"), ("رحمة", "رحمة♀|رحمة|"), ("المرحوم", "المرحوم†|المرحوم|"), ("", "||"),
        ] { XCTAssertEqual(see(s), o, s) }
    }
    func testTurkish() {
        for (s, t, o) in [
            ("Osman oğlu Hüseyin", "Yılmaz Ailesi", "Hüseyin|Osman oğlu Hüseyin|Osman"), ("Osman oğlu Hüseyin Yılmaz", "Yılmaz Ailesi", "Hüseyin|Osman oğlu Hüseyin Yılmaz|Osman"), ("Hasan oğlu Mehmet", "Hasan Oğulları", "Mehmet|Hasan oğlu Mehmet|Hasan"), ("Ali oğlu Hacı Osman", "", "Hacı Osman|Ali oğlu Hacı Osman|Ali"),
            ("Deli Hasan", "Hasanlar", "Deli Hasan|Deli Hasan|"), ("Hacı Hasan", "Hasanlar", "Hacı Hasan|Hacı Hasan|"), ("Kara Mehmet", "Mehmetler", "Kara Mehmet|Kara Mehmet|"), ("Hacı Osman", "Osmanlar Ailesi", "Hacı Osman|Hacı Osman|"),
            // not in the reports
            ("Veli’nin oğlu Mustafa", "", "Mustafa|Veli’nin oğlu Mustafa|Veli"), ("Ali oğlu Veli oğlu Hasan", "", "Hasan|Ali oğlu Veli oğlu Hasan|Veli،Ali"), ("Hüseyin, Osman oğlu", "", "Hüseyin|Hüseyin, Osman oğlu|Osman"), ("rahmetli Hacı Bekir", "", "Hacı Bekir†|Hacı Bekir|"), ("Merhum Mehmet Kaya", "Kaya", "Mehmet†|Mehmet Kaya|"),
            ("Dedemiz Hacı Osman", "Yılmaz", "Hacı Osman|Hacı Osman|"), ("Koca Yusuf", "Yusuflar", "Koca Yusuf|Koca Yusuf|"), ("Topal Ali Aliler", "Aliler", "Topal Ali|Topal Ali Aliler|"), ("Mehmet Karaoğlu", "Karaoğulları", "Mehmet|Mehmet Karaoğlu|"), ("Ahmet kızı Fatma", "", "Fatma♀|Ahmet kızı Fatma|Ahmet"), ("Mehmet Yılmaz (1890-1965)", "Yılmaz", "Mehmet†|Mehmet Yılmaz (1890-1965)|"),
            // as before
            ("Hamdi Çınar", "Çınar Ailesi", "Hamdi|Hamdi Çınar|"), ("Mehmet Yılmaz", "Yılmazlar", "Mehmet|Mehmet Yılmaz|"), ("Mehmet Ali Yıldırım", "Yıldırım Ailesi", "Mehmet Ali|Mehmet Ali Yıldırım|"), ("Nasuh", "Çınar", "Nasuh|Nasuh|"), ("Hacı Yılmaz", "Yılmaz", "Hacı|Hacı Yılmaz|"),
            ("Hamad bin Rashid", "The Warif Family", "Hamad|Hamad bin Rashid|Rashid"), ("John Smith", "The Smith Family", "John|John Smith|"), ("Nasir son of Hamad", "", "Nasir|Nasir son of Hamad|Hamad"),
        ] { XCTAssertEqual(see(s, t), o, s) }
    }
    func testBornAndDied() {
        let n = FounderName("محمد العتيبي (1320هـ - 1400هـ)"); XCTAssertEqual(n.name, "محمد"); XCTAssertEqual(n.birth?.year, 1320); XCTAssertEqual(n.death?.year, 1400); XCTAssertTrue(n.passedAway)
    }
    /// Nobody is declared dead by the app.
    func testAliveUnlessSaid() throws {
        XCTAssertFalse(Family(title: "الحربي", founder: "سالم بن عوض", language: .ar).root!.passedAway); XCTAssertTrue(Family(title: "الحربي", founder: "المرحوم سالم", language: .ar).root!.passedAway); XCTAssertTrue(Family(title: "الحربي", founder: "سالم", language: .ar, founderPassedAway: true).root!.passedAway)
        var e = FamilyEditor(Family(title: "الحربي", founder: "", language: .ar)); e.setFounder("سالم بن عوض"); XCTAssertEqual(shape(e.family), "سالم"); e.setFounder("سالم بن عوض", passedAway: true); XCTAssertEqual(shape(e.family), "سالم†"); e.setFounder("سالم بن عوض الحربي"); XCTAssertEqual(shape(e.family), "سالم†")
        e.setFounder("سالم بن عوض الحربي", passedAway: false); XCTAssertEqual(shape(e.family), "سالم"); XCTAssertEqual(e.family.founder, "سالم بن عوض الحربي"); e.undo(); XCTAssertEqual(shape(e.family), "سالم†")
        e.setFounder("المرحوم سالم"); XCTAssertEqual(e.family.founder, "سالم"); XCTAssertEqual(shape(e.family), "سالم†")
        try e.addAncestor("ناصر", passedAway: false); XCTAssertEqual(shape(e.family), "ناصر(سالم†)")
    }
    /// A plate is taken away, the fathers on it stay: nobody may become the son of his great-grandfather.
    func testAncestorAboveAPlateWithFathers() throws {
        func add(_ founder: String, _ title: String, _ older: String, _ l: Language = .ar) throws -> String { var e = FamilyEditor(Family(title: title, founder: founder, language: l)); try e.addAncestor(older); return shape(e.family) + "|" + e.family.founder }
        XCTAssertEqual(try add("محمد بن سعود العتيبي", "العتيبي", "ناصر"), "ناصر†(سعود†(محمد))|ناصر"); XCTAssertEqual(try add("محمد بن سعود العتيبي", "العتيبي", "المرحوم سعود بن ناصر"), "سعود†(محمد)|سعود بن ناصر"); XCTAssertEqual(try add("محمد العتيبي", "العتيبي", "محمد بن سعود العتيبي"), "سعود†(محمد)|سعود العتيبي")
        XCTAssertEqual(try add("المرحوم سعود العتيبي", "العتيبي", "الدكتور فهد"), "فهد†(سعود†)|الدكتور فهد"); XCTAssertEqual(try add("الشيخ محمد بن سعود", "", "سعود"), "سعود†(الشيخ محمد)|سعود"); XCTAssertEqual(try add("Osman oğlu Hüseyin", "Yılmaz Ailesi", "Ali oğlu Hacı Osman", .tr), "Hacı Osman†(Hüseyin)|Ali oğlu Hacı Osman")
        XCTAssertEqual(try add("Osman oğlu Hüseyin", "Yılmaz Ailesi", "Halil", .tr), "Halil†(Osman†(Hüseyin))|Halil"); XCTAssertEqual(try add("Hüseyin Yılmaz", "Yılmaz Ailesi", "Osman oğlu Hüseyin", .tr), "Osman†(Hüseyin)|Osman")
        var e = FamilyEditor(Family(title: "", founder: "محمد بن سعود", language: .ar)); try e.addAncestor("ناصر"); XCTAssertEqual(e.lastNote?.text(.ar), "أُضيف ناصر ومعه اسم واحد"); e.undo(); XCTAssertEqual(shape(e.family) + e.family.founder, "محمد" + "محمد بن سعود"); XCTAssertThrowsError(try e.addAncestor("123"))
    }
    /// The plate follows the name and never says a word twice.
    func testRename() throws {
        for (t, f, n, o) in [
            ("العتيبي", "محمد بن سعود العتيبي", "أحمد بن سعود العتيبي", "أحمد|أحمد بن سعود العتيبي"), ("العتيبي", "سعود العتيبي", "سعود", "سعود|سعود العتيبي"), ("العتيبي", "د. محمد العتيبي", "محمد", "محمد|د. محمد العتيبي"), ("العتيبي", "محمد العتيبي", "محمد العتيبي", "محمد|محمد العتيبي"),
            ("العتيبي", "محمد بن سعود العتيبي", "أحمد", "أحمد|أحمد بن سعود العتيبي"), ("العتيبي", "محمد بن سعود العتيبي", "أحمد العتيبي", "أحمد|أحمد بن سعود العتيبي"), ("العتيبي", "محمد بن سعود العتيبي", "محمد بن فهد", "محمد|محمد بن فهد العتيبي"), ("العتيبي", "محمد بن سعود العتيبي", "محمد بن فهد العتيبي", "محمد|محمد بن فهد العتيبي"),
            ("العتيبي", "الشيخ محمد بن سعود", "الشيخ أحمد", "أحمد|الشيخ أحمد بن سعود"), ("العتيبي", "محمد العتيبي", "محمد علي", "محمد علي|محمد علي العتيبي"), ("العتيبي", "محمد العتيبي", "المرحوم محمد", "محمد†|محمد العتيبي"),
            ("Yılmaz Ailesi", "Mehmet Yılmaz", "Ahmet Yılmaz", "Ahmet|Ahmet Yılmaz"), ("Yılmaz Ailesi", "Mehmet Yılmaz", "Ahmet", "Ahmet|Ahmet Yılmaz"), ("Yılmaz Ailesi", "Osman oğlu Hüseyin", "Hasan", "Hasan|Osman oğlu Hasan"), ("Hasanlar", "Deli Hasan", "Hasan", "Hasan|Hasan"), ("Yılmaz Ailesi", "Mehmet Yılmaz", "Mehmet Ali", "Mehmet Ali|Mehmet Ali Yılmaz"),
        ] {
            var e = FamilyEditor(Family(title: t, founder: f, language: Letters.hasArabic(f) ? .ar : .tr)); try e.rename(1, to: n); XCTAssertEqual(shape(e.family) + "|" + e.family.founder, o, "\(f) → \(n)")
        }
        // a tree of an older version, in which the title had become the name
        var f = family("المرحوم†(خالد)", title: "العتيبي"); f.founder = "المرحوم سعود العتيبي"; var e = FamilyEditor(f); try e.rename(0, to: "سعود"); XCTAssertEqual(shape(e.family), "سعود†(خالد)"); XCTAssertEqual(e.family.founder, "سعود العتيبي")
        // somebody below: the full name is understood as on the page "add names"
        var g = FamilyEditor(family("محمد(خالد,سعد(علي))", title: "العتيبي")); try g.rename(1, to: "فهد بن محمد العتيبي"); try g.rename(2, to: "سعد الله يرحمه"); XCTAssertEqual(shape(g.family), "محمد(فهد,سعد†(علي))"); try g.rename(3, to: "عمر"); XCTAssertEqual(shape(g.family), "محمد(فهد,سعد†(عمر))"); try g.rename(1, to: "عبد الله"); XCTAssertEqual(g.family[1]?.name, "عبد الله")
    }
}
