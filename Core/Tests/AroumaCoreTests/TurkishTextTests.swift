import XCTest
@testable import AroumaCore

/// Lists the way Turkish families write them: arrows, capitals, abbreviations, generations, relations, sentences.
final class TurkishTextTests: XCTestCase {
    func check(_ text: String, _ wanted: String, into f: Family? = nil, questions: Int = 0, skipped: [SkippedLine.Reason] = [], file: StaticString = #filePath, line: UInt = #line) {
        let r = read(text, into: f, file: file, line: line), p = r.proposal
        XCTAssertEqual(shape(r.family), wanted, file: file, line: line)
        XCTAssertEqual(p.questions.count, questions, "\(p.questions.map { $0.text(.tr) + $0.names.joined(separator: ",") })", file: file, line: line)
        XCTAssertEqual(p.skipped.map(\.reason), skipped, "\(p.skipped.map(\.text))", file: file, line: line)
    }
    /// Birth and death of the first person with this name: "1901-1970".
    func years(_ text: String, _ name: String = "Mustafa", file: StaticString = #filePath, line: UInt = #line) -> String {
        let p = read(text, file: file, line: line).family.allPeople.first { $0.name == name }
        return (p?.birth.map { "\($0.year)" } ?? "") + "-" + (p?.death.map { "\($0.year)" } ?? (p?.passedAway == true ? "†" : ""))
    }

    // MARK: arrows
    func testChildrenBehindAnArrow() {
        check("Hüseyin → Kemal, Orhan\nKemal → Emre, Murat, Elif", "Hüseyin(Kemal(Emre,Murat,Elif♀),Orhan)")
        for a in ["->", ">", "---->", "=>", "==>", "→"] { check("Mustafa \(a) Hüseyin, Ali ve Zeliha", "Mustafa(Hüseyin,Ali,Zeliha♀)") }
        check("ناصر ← راشد، خالد، سعد", "ناصر(راشد,خالد,سعد)")
        check("ناصر → راشد وخالد", "ناصر(راشد,خالد)")
        check("Omar -> Ali, Hasan and Yusuf", "Omar(Ali,Hasan,Yusuf)")
        check("Mustafa → Hüseyin → Kemal / Orhan", "Mustafa(Hüseyin(Kemal,Orhan))")
        check("Mustafa => Hüseyin, Ali => Kemal", "Mustafa(Hüseyin,Ali(Kemal))")
        check("Mustafa → Hüseyin (1932), Ali (ö. 1999)", "Mustafa(Hüseyin,Ali†)")
        check("أبناء ناصر ← راشد، خالد", "ناصر(راشد,خالد)")
        check("Mustafa'nın çocukları → Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
        check("Mustafa → oğlu Hüseyin, kızı Fatma", "Mustafa(Hüseyin,Fatma♀)")
    }
    func testArrowsAndLines() {
        check("Mustafa ->\n  Hüseyin -> Kemal, Orhan\n  Ali", "Mustafa(Hüseyin(Kemal,Orhan),Ali)")
        check("Mustafa =>\nHüseyin\nAli", "Mustafa(Hüseyin,Ali)")
        check("Mustafa\n-> Hüseyin\n-> Ali", "Mustafa(Hüseyin,Ali)")
        check("Mustafa\n→ Hüseyin → Kemal, Orhan\n→ Ali → Yusuf", "Mustafa(Hüseyin(Kemal,Orhan),Ali(Yusuf))")
        check("Mustafa:\n- Mustafa → Hüseyin → Kemal\n- Mustafa → Ali", "Mustafa(Hüseyin(Kemal),Ali)")
    }
    /// What cannot be placed is said, never lost.
    func testArrowsKeepEveryName() {
        check("Mustafa → Hüseyin, eşi Fatma", "Mustafa(Hüseyin)", skipped: [.wife])
        check("Mustafa, Hüseyin → Kemal", "", skipped: [.unclear])
    }
    func testArrowsAsBefore() {
        check("Halit -> Can -> Efe", "Halit(Can(Efe))"); check("Halit > Can > Efe", "Halit(Can(Efe))"); check("علي ← راشد ← ناصر", "علي(راشد(ناصر))")
        check("Mustafa - Hüseyin, Ali", "Mustafa(Hüseyin,Ali)"); check("Mustafa = Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
    }

    // MARK: capitals and abbreviations
    func testGenitiveInCapitals() {
        check("MEHMET'İN ÇOCUKLARI: ALİ, VELİ\nALİ'NİN ÇOCUKLARI: CEM, CAN", "Mehmet(Ali(Cem,Can),Veli)")
        check("AHMET’İN ÇOCUKLARI ALİ, VELİ", "Ahmet(Ali,Veli)"); check("HÜSEYİN'İN ÇOCUKLARI:\nCEM\nCAN", "Hüseyin(Cem,Can)")
        check("ÖMER'İN OĞLU: CAN", "Ömer(Can)"); check("EMİNE'NİN KIZI: BUSE", "Emine(Buse♀)"); check("GÜL'ÜN ÇOCUKLARI: CEM", "Gül(Cem)"); check("MEHMET'İN 3 ÇOCUĞU VAR: ALİ, VELİ, CAN", "Mehmet(Ali,Veli,Can)")
        check("Mu'adh: Ali, Omar", "Mu'adh(Ali,Omar)"); check("METİN: YASİN, SELİN", "Metin(Yasin,Selin♀)"); check("Osman'ın çocukları: Cem", "Osman(Cem)"); check("MEHMET'TEN OLANLAR: ALİ, VELİ", "Mehmet(Ali,Veli)")
    }
    func testShortBornAndDied() {
        for t in ["(doğ. 1901, öl. 1970)", "doğ. 1901 öl. 1970", "dğm. 1901 - ölm. 1970", "(Doğ: 1901 - Öl: 1970)", "DOĞ.1901 ÖL.1970", "rhm. 1901-1970", "1901 1970", "(1901'de doğdu, 1970'te öldü)", "D:1901 Ö:1970", "(d.1901-ö.1970)", "(doğ.tar. 1901, vef. 1970)"] {
            check("Mustafa \(t): Hüseyin, Ali", "Mustafa†(Hüseyin,Ali)"); XCTAssertEqual(years("Mustafa \(t): Hüseyin"), "1901-1970", t)
        }
        check("Mustafa (rhm.)\n- Hüseyin öl.\n- Ali merh.", "Mustafa†(Hüseyin†,Ali†)"); XCTAssertEqual(years("Mustafa öl.03/01/1999"), "-1999"); XCTAssertEqual(years("Mustafa (1901 - öl. ?)"), "1901-†")
        XCTAssertEqual(years("Mustafa 1901 doğumlu"), "1901-"); XCTAssertEqual(years("Mustafa 1901-"), "1901-"); XCTAssertEqual(years("Mustafa v. 1970"), "-1970")
        check("Doğan: Ali, Veli", "Doğan(Ali,Veli)")
    }

    // MARK: generations
    func testNumberedGenerations() {
        for (a, b) in [("1. kuşak:", "2. kuşak:"), ("1.KUŞAK:", "2.KUŞAK:"), ("Kuşak 1:", "Kuşak 2:"), ("I. Kuşak:", "II. Kuşak:"), ("1.kuşak", "2.kuşak"), ("1. Nesil -", "2. Nesil -"), ("1. göbek:", "2. göbek:"), ("1st generation:", "2nd generation:"), ("Birinci kuşak", "İkinci kuşak"), ("1. kuşak\n", "2. kuşak\n"), ("1. nesil\n- ", "2. nesil\n- ")] {
            check("\(a) Mustafa\n\(b) Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
        }
        check("الجيل 1: ناصر\nالجيل 2: راشد، خالد", "ناصر(راشد,خالد)"); check("الجيل الأول ناصر\nالجيل الثاني راشد وخالد", "ناصر(راشد,خالد)")
        check("1. kuşak: Mustafa\n2. kuşak: Hüseyin, Ali\n3. kuşak: Kemal (Hüseyin oğlu), Yusuf (Ali), Elif (Ali)", "Mustafa(Hüseyin(Kemal),Ali(Yusuf,Elif♀))")
        check("1. kuşak: Mustafa\n2. kuşak: Hüseyin, Ali\n3. kuşak: Hüseyin'in çocukları: Kemal, Orhan", "Mustafa(Hüseyin(Kemal,Orhan),Ali)")
        check("1. kuşak: Mustafa\n2. kuşak: Hüseyin, Ali\n3. kuşak: Kemal, Yusuf", "Mustafa(Hüseyin,Ali)", questions: 1)
        check("1- Mustafa\n2- Hüseyin", "", questions: 1); check("Mustafa:\n1. Hüseyin\n2. Ali", "Mustafa(Hüseyin,Ali)")
    }
}
