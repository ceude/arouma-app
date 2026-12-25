import XCTest
@testable import AroumaCore

final class LanguageTests: XCTestCase {
    func testKeys() { for (a, b) in [("أحمد", "احمد"), ("إبراهيم", "ابراهيم"), ("يحيى", "يحيي"), ("فاطمة", "فاطمه"), ("نـــاصر", "ناصر"), ("مُحَمَّد", "محمد"), ("عبد الله", "عبدالله"), ("مؤيد", "مويد"), ("İsmail", "ismail"), ("IŞIL", "ışıl"), ("Çağrı", "çağrı"), ("Ragıp", "RAGIP"), ("آمنة", "امنه")] { XCTAssertEqual(Letters.key(a), Letters.key(b), a) } }
    func testDifferentNamesStayDifferent() { for (a, b) in [("سعد", "سعيد"), ("حمد", "أحمد"), ("محمد", "محمود"), ("عمر", "عمرو"), ("Ali", "Alp")] { XCTAssertNotEqual(Letters.key(a), Letters.key(b), a) } }
    func testCleanKeepsSpelling() { XCTAssertEqual(Letters.clean(" أحمـــد\u{200F}  علي "), "أحمد علي"); XCTAssertEqual(Letters.clean("إبراهيم"), "إبراهيم") }
    func testArabicCounts() {
        for (n, w) in [(1, "اسم واحد"), (2, "اسمان"), (3, "3 أسماء"), (10, "10 أسماء"), (11, "11 اسمًا"), (99, "99 اسمًا"), (100, "100 اسم"), (102, "102 اسم"), (103, "103 أسماء"), (111, "111 اسمًا"), (300, "300 اسم"), (2000, "2000 اسم")] { XCTAssertEqual(Grammar.count(n, .name, .ar), w) }
        XCTAssertEqual(Grammar.count(2, .name, .ar, role: .object), "اسمين"); XCTAssertEqual(Grammar.count(1, .name, .ar, role: .object), "اسمًا واحدًا"); XCTAssertEqual(Grammar.count(5, .generation, .ar), "5 أجيال"); XCTAssertEqual(Grammar.count(300, .name, .tr), "300 isim"); XCTAssertEqual(Grammar.count(1, .name, .en), "1 name")
    }
    func testTurkishEndings() { for (n, w) in [("Nasuh", "Nasuh’un"), ("Ali", "Ali’nin"), ("Raşit", "Raşit’in"), ("Halit", "Halit’in"), ("Ömer", "Ömer’in"), ("Ayşe", "Ayşe’nin"), ("Yakup", "Yakup’un"), ("Rıza", "Rıza’nın"), ("Tuğrul", "Tuğrul’un"), ("Arzu", "Arzu’nun"), ("Köprülü", "Köprülü’nün")] { XCTAssertEqual(Turkish.genitive(n), w) } }
    func testSentenceStart() { XCTAssertEqual(Grammar.sentence("iki kız", .tr), "İki kız"); XCTAssertEqual(Grammar.sentence("it", .en), "It"); XCTAssertEqual(Grammar.sentence("ابن", .ar), "ابن") }
    // MARK: dates
    func testHijri() { for (g, h) in [((2024, 7, 7), (1446, 1, 1)), ((2025, 3, 1), (1446, 9, 1)), ((2026, 2, 18), (1447, 9, 1)), ((2000, 1, 1), (1420, 9, 24)), ((1990, 8, 2), (1411, 1, 11))] { let n = Hijri.gregorianDayNumber(g.0, g.1, g.2), d = Hijri.date(dayNumber: n); XCTAssertEqual([d.year, d.month, d.day], [h.0, h.1, h.2], "\(g)"); XCTAssertEqual(Hijri.dayNumber(h.0, h.1, h.2), n) } }
    func testHijriBothWays() { for n in stride(from: -60_000, to: 60_000, by: 37) { let h = Hijri.date(dayNumber: n); XCTAssertEqual(Hijri.dayNumber(h.year, h.month, h.day), n); let g = Hijri.gregorian(dayNumber: n); XCTAssertEqual(Hijri.gregorianDayNumber(g.year, g.month, g.day), n) } }
    func testParseDates() { for (s, d) in [("1390", LifeDate(.hijri, 1390)), ("1390هـ", LifeDate(.hijri, 1390)), ("١٣٩٠", LifeDate(.hijri, 1390)), ("1970", LifeDate(.gregorian, 1970)), ("12/3/1410", LifeDate(.hijri, 1410, 3, 12)), ("1410-3-12", LifeDate(.hijri, 1410, 3, 12)), ("5 رمضان 1400", LifeDate(.hijri, 1400, 9, 5)), ("12 Mart 1955", LifeDate(.gregorian, 1955, 3, 12)), ("March 12, 1955", LifeDate(.gregorian, 1955, 3, 12))] { XCTAssertEqual(LifeDate.parse(s), d, s) }; for s in ["", "ناصر", "99999", "0", "12/13/14/15"] { XCTAssertNil(LifeDate.parse(s), s) } }
    func testDateTextIsReadAgain() { for d in [LifeDate(.hijri, 1390), LifeDate(.hijri, 1410, 3, 12), LifeDate(.gregorian, 1955, 3), LifeDate(.hijri, 1350, about: true), LifeDate(.gregorian, 1970, 12, 31)] { for l in Language.allCases { XCTAssertEqual(LifeDate.parse(d.text(l)), d, d.text(l)); XCTAssertEqual(LifeDate.parse(d.text(l, digits: .arabic)), d) } } }
    func testMonthNames() { XCTAssertEqual(Hijri.monthName(9, .ar), "رمضان"); XCTAssertEqual(Hijri.monthName(9, .tr), "Ramazan"); XCTAssertEqual(Hijri.gregorianMonthName(2, .tr), "Şubat"); XCTAssertEqual(Digits.arabic.string(1448), "١٤٤٨") }
    // MARK: Turkish names in Arabic letters
    func testDictionary() { XCTAssertGreaterThanOrEqual(ArabicSpelling.knownNames, 400); for (n, w) in [("Mehmet", "محمد"), ("Ahmet", "أحمد"), ("Ömer", "عمر"), ("Osman", "عثمان"), ("Halit", "خالد"), ("Raşit", "راشد"), ("Hüseyin", "حسين"), ("Yusuf", "يوسف"), ("İbrahim", "إبراهيم"), ("Fatma", "فاطمة")] { XCTAssertTrue(ArabicSpelling.isKnown(n), n); XCTAssertEqual(ArabicSpelling.propose(n).first.map(Letters.key), Letters.key(w), n) } }
    func testRules() { for n in ["Tuğberk", "Göktürk", "Ilgaz", "Çınarhan", "Öykü"] { let p = ArabicSpelling.propose(n); XCTAssertFalse(p.isEmpty); XCTAssertTrue(Letters.hasArabic(p[0])); XCTAssertFalse(p[0].unicodeScalars.contains { $0.isASCII && $0.properties.isAlphabetic }) } }
    func testEnglishLetters() {
        for (n, w) in [("Rakan", "راكان"), ("Mutaib", "متعب"), ("Thamer", "ثامر"), ("Nawwaf", "نواف"), ("Nayef", "نايف"), ("Abdulkareem", "عبدالكريم"), ("Abdul Rahman", "عبدالرحمن"), ("Abd Al Aziz", "عبدالعزيز"), ("Ghaliah", "غالية"), ("Munirah", "منيرة"), ("Yaqoub", "يعقوب"), ("Moaath", "معاذ"), ("Fulan", "فلان"), ("Al-Qahtani", "القحطاني"), ("Al Saud", "آل سعود"), ("Hamad", "حمد"), ("Hamed", "حامد")] { XCTAssertEqual(ArabicSpelling.propose(n, .en).first, w, n) }
        for (n, w) in [("The Al Warif Family", "آل وارف"), ("Hamad bin Rashid", "حمد بن راشد"), ("Khalid Al-Rashid", "خالد الراشد"), ("The Otaibi Family", "عائلة العتيبي"), ("Smith Family", "عائلة سميث"), ("Çınar Ailesi", "چنار عائلەسی")] { XCTAssertEqual(ArabicSpelling.proposeFull(n, .en), w, n) }
        XCTAssertEqual(ArabicSpelling.propose("Ali-Rıza").first, "علي رضا")
        for n in ["x", "Q", "zzzz", "Æ", "O’Connor", "Jean-Luc", "al", "The", "Family", "Abdul"] { let p = ArabicSpelling.propose(n, .en); XCTAssertFalse(p.isEmpty, n); XCTAssertFalse(p[0].isEmpty, n) }
    }
    func testSpellingList() throws {
        let f = family("Nasuh(Mehmet(Mehmet),Tuğberk,علي)", language: .tr, script: .arab); let s = SpellingItem.open(in: f); XCTAssertEqual(s.map(\.name), ["Nasuh", "Mehmet", "Tuğberk"]); XCTAssertEqual(s[1].people.count, 2); XCTAssertTrue(s[1].isKnown)
        var e = FamilyEditor(f); e.confirmSpellings(s[1].confirmed("محمد")); XCTAssertEqual(SpellingItem.open(in: e.family).count, 2); XCTAssertEqual(try ArtRequest(e.family, art: .najd, app: .tr).unconfirmed.count, 2); XCTAssertTrue(SpellingItem.open(in: family("Nasuh(Ali)")).isEmpty)
    }
    func testLineage() { let f = family("حمد(ناصر(راشد(سعد,نورة♀)))"); XCTAssertEqual(Lineage.text(3, in: f, .ar), "سعد بن راشد بن ناصر"); XCTAssertEqual(Lineage.text(4, in: f, .ar), "نورة بنت راشد بن ناصر"); let t = family("Hamdi(Nasuh(Raşit(Zeynep♀)))"); XCTAssertEqual(Lineage.text(2, in: t, .tr, names: 2), "Nasuh oğlu Raşit"); XCTAssertEqual(Lineage.text(3, in: t, .tr, names: 2), "Raşit kızı Zeynep") }
    func testDistinctLineages() { let f = family("ناصر(راشد(علي(فهد)),خالد(علي(فهد)))"), a = f.allPeople.filter { $0.name == "فهد" }.map(\.id), d = Lineage.distinct(a, in: f, .ar); XCTAssertEqual(Set(d.values).count, 2); XCTAssertTrue(d[a[0]]!.contains("راشد")) }
}
