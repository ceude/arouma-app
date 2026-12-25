import XCTest
@testable import AroumaCore

/// Turkish names in Arabic letters: rules instead of single names, and the two large writings among the names to be confirmed.
final class SpellingTests: XCTestCase {
    private func one(_ s: String) -> String { ArabicSpelling.propose(s)[0] + (ArabicSpelling.isKnown(s) ? "" : "?") }
    func testRules() {
        for (n, a) in [
            ("Celaleddin", "جلال الدين"), ("Seyfeddin", "سيف الدين"), ("Fahreddin", "فخر الدين"), ("Ziyaeddin", "ضياء الدين"), ("Muhiddin", "محيي الدين"), ("Muhyittin", "محيي الدين"), ("Sebahattin", "صباح الدين"), ("Şehabeddin", "شهاب الدين"), ("İmadettin", "عماد الدين"), ("Nurettin", "نور الدين"),
            ("Abdülvahit", "عبدالواحد"), ("Abdülsamet", "عبدالصمد"), ("Abdulselam", "عبدالسلام"), ("Abdülmuhsin", "عبدالمحسن"), ("Abdussamed", "عبدالصمد"), ("Abdünnasır", "عبدالناصر"), ("Abdülhay", "عبدالحي"), ("Abdülkadir", "عبدالقادر"), ("Abdullah", "عبدالله"),
            ("Tahire", "طاهرة"), ("Fethiye", "فتحية"), ("Sabire", "صابرة"), ("Mahmude", "محمودة"), ("Münibe", "منيبة"), ("Azime", "عظيمة"), ("Ruhiye", "روحية"), ("Safiyye", "صفية"), ("Hayriyye", "خيرية"), ("Refika", "رفيقة"), ("Hilmiye", "حلمية"), ("Kadriye", "قدرية"),
            ("Zekeriyya", "زكريا"), ("Eyyüp", "أيوب"), ("Hıdır", "خضر"), ("Memet", "محمد"), ("Hüseyn", "حسين"), ("Ökkeş", "عكاشة"), ("Muttalip", "مطلب"), ("Seyyid", "سيد"), ("Keziban", "كزبان"), ("Ruhullah", "روح الله"), ("Zikrullah", "ذكر الله"),
            ("Fatmanur", "فاطمة نور"), ("Esmanur", "أسماء نور"), ("Tunahan", "طونا خان"), ("Selçukhan", "سلجوق خان"), ("Alihan", "علي خان"), ("Yusufcan", "يوسفجان"), ("Nursultan", "نورسلطان"), ("Nurcihan", "نورجهان"), ("Bayramali", "بيرام علي"), ("Oğuzhan", "أوغوزخان"), ("Emirhan", "أميرخان"),
            ("Hacı Osman", "حاجي عثمان"), ("Hoca Ali", "خوجه علي"), ("Dr. Selim", "د. سليم"), ("Hacı Ali Rıza", "حاجي علي رضا"), ("Emine Hanım", "أمينة خانم"), ("Ali Bey", "علي بك"), ("Deli Hasan", "دلي حسن"), ("Hacı", "حاجي"), ("Ali", "علي"), ("Berke", "بركه"), ("Ece", "أجه"),
            ("Kudbettin", "قطب الدين"), ("Abdulmukit", "عبدالمقيت"), ("Hacere", "هاجر"), ("Atakan", "آتاقان?"), ("Melis", "مليس?"), ("Vural", "وورال?"),
        ] { XCTAssertEqual(one(n), a, n) }
        XCTAssertEqual(ArabicSpelling.propose("Raşide"), ["راشدة", "رشيدة"]); XCTAssertEqual(ArabicSpelling.propose("Sheikh Khalid", .en), ["الشيخ خالد"]); XCTAssertEqual(ArabicSpelling.propose("خالد"), ["خالد"])
        XCTAssertEqual(ArabicSpelling.proposeFull("Osman oğlu Hacı Hüseyin"), "حاجي حسين بن عثمان"); XCTAssertEqual(ArabicSpelling.proposeFull("Yılmaz Ailesi"), "يلماز عائلەسی"); XCTAssertEqual(ArabicSpelling.proposeFull("Hasanlar"), "حسنلر"); XCTAssertEqual(ArabicSpelling.proposeFull("Kurtoğulları"), "قورت أوغوللري"); XCTAssertEqual(ArabicSpelling.proposeFull("Alioğulları"), "علي أوغوللري"); XCTAssertEqual(ArabicSpelling.proposeFull("Yılmazoğlu"), "يلماز أوغلو")
    }
    private func founder(_ f: Family) throws -> String { let o = try JSONSerialization.jsonObject(with: Data(ArtRequest(f, art: .mahtut, app: .tr).json.utf8)) as! [String: Any], w = o["wishes"] as! [String: Any]; return "\(w["founder"]!)|\(w["title"]!)" }
    /// What was confirmed is what is printed.
    func testPlateAndTitleAreConfirmed() throws {
        var e = FamilyEditor(Family(title: "Keskin Ailesi", founder: "Hacı Hıdır Keskin", language: .tr, script: .arab)); try e.add("Hıdır", to: 1); try e.add("Hacı Hıdır", to: 1)
        let i = SpellingItem.open(in: e.family); XCTAssertEqual(i.map(\.name), ["Keskin Ailesi", "Hacı Hıdır Keskin", "Hacı Hıdır", "Hıdır"]); XCTAssertEqual(i[1].proposals, ["حاجي خضر كسكين"]); XCTAssertEqual(i.map(\.isKnown), [false, false, true, true]); XCTAssertEqual(i[2].people, [1, 3])
        // the user corrects the name of the ancestor and agrees with everything else in one step
        var all: [Person.ID: String] = [:]; for x in i { all.merge(x.confirmed(x.name == "Hacı Hıdır" ? "الحاج خضر" : x.proposals[0])) { a, _ in a } }
        e.confirmSpellings(all); XCTAssertTrue(SpellingItem.open(in: e.family).isEmpty); XCTAssertEqual(try founder(e.family), "الحاج خضر كسكين|كسكين عائلەسی"); e.undo(); XCTAssertEqual(SpellingItem.open(in: e.family).count, 4)
        // confirmed one by one: the plate follows at once and is proposed with the confirmed name
        e.confirmSpellings(i[2].confirmed("الحاج خضر")); XCTAssertEqual(try founder(e.family), "الحاج خضر كسكين|كسكين عائلەسی"); XCTAssertEqual(SpellingItem.open(in: e.family)[1].proposals, ["الحاج خضر كسكين"])
        e.confirmSpellings(i[1].confirmed("الحاج خضر كسكين")); try e.rename(1, to: "Hacı Hıdır", spelling: "الحاجّ الخضر"); XCTAssertEqual(try founder(e.family).hasPrefix("الحاجّ الخضر كسكين"), true)
        e.setTitle("Keskin Ailesi"); e.confirmSpellings([SpellingItem.Place.title: "عائلة كسكين"]); e.setTitle("Keskin Ailesi"); XCTAssertEqual(e.family.titleSpelling, "عائلة كسكين"); e.setTitle("Kaya Ailesi"); XCTAssertNil(e.family.titleSpelling)
        // a plate that is only his name needs no line of its own; in Turkish letters nothing is asked
        XCTAssertEqual(SpellingItem.open(in: Family(title: "", founder: "Nasuh", language: .tr, script: .arab)).map(\.name), ["Nasuh"]); XCTAssertTrue(SpellingItem.open(in: Family(title: "Kaya", founder: "Nasuh", language: .tr, script: .latn)).isEmpty)
        var o = FamilyEditor(Family(title: "Yılmaz Ailesi", founder: "Osman oğlu Hüseyin Yılmaz", language: .tr, script: .arab)); try o.setSpelling(1, "الحسين"); XCTAssertEqual(try founder(o.family), "الحسين بن عثمان يلماز|يلماز عائلەسی")
    }
    func testStrokeOfTheCalendar() {
        for (s, o) in [("ناصر 1372هـ", "ناصر 1372هـ"), ("فهد ١٣٧٢ هـ", "فهد ١٣٧٢ هـ"), ("بدر (1400هـ - 1420هـ)", "بدر (1400هـ - 1420هـ)"), ("بـــدر", "بدر"), ("طـه", "طه"), ("طهـ", "طه"), ("عبداللهـ", "عبدالله"), ("1372هــــ", "1372هـ"), ("3 هــاني", "3 هاني")] { XCTAssertEqual(Letters.clean(s), o); XCTAssertEqual(Letters.clean(o), o) }
        XCTAssertEqual(Letters.key("1372هـ"), Letters.key("1372ه"))
    }
}
