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
        XCTAssertEqual(years("Mustafa 1901 doğumlu"), "1901-"); XCTAssertEqual(years("Mustafa 1901-"), "1901-"); XCTAssertEqual(years("Mustafa v. 1970"), "-1970"); XCTAssertEqual(years("Dedem Mustafa 1901 doğumlu, 1970 yılında vefat etti"), "1901-1970")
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
/// Relations, couples, sentences.
extension TurkishTextTests {
    func testRelationsToTheWriter() {
        for t in ["Babam Kemal\nDedem Hüseyin\nAmcam Orhan\nKardeşim Murat\nBen Emre", "Babam: Kemal\nDedem: Hüseyin\nAmcam: Orhan\nKardeşim: Murat\nBen: Emre", "Dedem Hüseyin, babam Kemal, amcam Orhan, kardeşim Murat, ben Emre", "BEN EMRE\nKARDEŞİM MURAT\nBABAMIN ADI KEMAL\nAMCAM ORHAN\nDEDEMİN ADI HÜSEYİN"] {
            let f = read(t).family; XCTAssertEqual(f.allPeople.count, 5, t)
            for (a, b) in [("Kemal", "Hüseyin"), ("Orhan", "Hüseyin"), ("Emre", "Kemal"), ("Murat", "Kemal")] { XCTAssertEqual(f.allPeople.first { $0.name == a }?.father.flatMap { f[$0]?.name }, b, t) }
        }
        check("Dedemin babası: Mustafa\nDedem: Hüseyin\nBabam: Kemal\nBen: Emre", "Mustafa(Hüseyin(Kemal(Emre)))"); check("Benim adım Emre, babam Kemal, dedem Hüseyin", "Hüseyin(Kemal(Emre))")
        check("Dedem Mustafa\nBüyük amcam Orhan\nBabam Kemal\nKüçük halam Zeliha", "Mustafa(Orhan,Kemal,Zeliha♀)"); check("Dedem: Hüseyin\nAmcalarım: Orhan, Nuri\nBabam: Kemal", "Hüseyin(Orhan,Nuri,Kemal)")
        check("Dedem Mustafa'nın çocukları: Hüseyin, Ali\nBabam Hüseyin'in çocukları: ben Emre, kardeşim Murat", "Mustafa(Hüseyin(Emre,Murat),Ali)")
        check("Dedem Hamdi\nÇocukları: Nasuh, Osman", "Hamdi(Nasuh,Osman)")
    }
    func testRelationsToOnePerson() {
        check("Kendisi: Emre\nBabası: Kemal\nBabasının Babası: Hüseyin", "Hüseyin(Kemal(Emre))"); check("Emre, babası Kemal, dedesi Hüseyin", "Hüseyin(Kemal(Emre))"); check("Emre'nin babası Kemal\nKemal'in babası Hüseyin", "Hüseyin(Kemal(Emre))")
        check("Baba: Kemal\nAnne: Nurten\nÇocuklar: Emre, Murat, Elif", "Kemal(Emre,Murat,Elif♀)"); check("Baba: Kemal, Anne: Nurten, Çocuklar: Emre, Murat", "Kemal(Emre,Murat)"); check("Baba Kemal\nAnne Nurten\nÇocuklar Emre, Murat", "Kemal(Emre,Murat)")
        check("Dede: Hüseyin\nBaba: Kemal\nÇocuklar: Emre, Murat", "Hüseyin(Kemal(Emre,Murat))"); check("Babası: Kemal\nÇocukları: Emre, Murat", "Kemal(Emre,Murat)"); check("Father: Kemal\nMother: Nurten\nChildren: Emre, Murat", "Kemal(Emre,Murat)")
        XCTAssertEqual(Set(read("Baba: Kemal\nAnne: Nurten\nÇocuklar: Emre, Murat").family.allPeople.compactMap(\.mother)), ["Nurten"])
        let f = read("Adı: Emre\nSoyadı: Karaduman\nBaba Adı: Kemal\nAna Adı: Nurten").family; XCTAssertEqual(shape(f), "Kemal(Emre)"); XCTAssertEqual(f.title, "Karaduman")
        check("Emre (babası Kemal)", "Kemal(Emre)"); check("Ben Emre, babam Kemal\nKemal'in çocukları: Emre, Murat\nDedem Hüseyin\nHüseyin'in çocukları: Kemal, Orhan", "Hüseyin(Kemal(Emre,Murat),Orhan)")
        check("Emre\nKardeşi: Murat", "", questions: 1); check("Dede: Hüseyin\nÇocuklar: Kemal, Orhan\nTorunlar: Emre", "Hüseyin(Kemal,Orhan)", questions: 1)
    }
    func testRelativesOfTheMother() {
        check("Dayım Halil\nAnneannem Saniye\nBabam Kemal\nBen Emre", "Kemal(Emre)", skipped: [.mothersSide, .mothersSide]); check("Babam Kemal\nEşim Selin\nOğlum Can\nBen Emre", "Kemal(Emre(Can))", skipped: [.wife])
    }
    /// The words are no names, and names are not taken for words.
    func testRelationsAsBefore() {
        check("Kemalin çocukları Murat, sen ve Elif", "Kemal(Murat,Elif♀)", skipped: [.noName]); check("Ata: Can, Cem", "Ata(Can,Cem)"); check("Emre\nBabası: Kemal", "Kemal(Emre)"); check("Umut: Deniz, Barış", "Umut(Deniz,Barış)"); check("Benan: Benek, Kendal", "Benan(Benek,Kendal)")
        check("Babam Hüseyin\nBen Emre\nKardeşim Murat", "Mustafa†(Hüseyin(Emre,Murat))", into: family("Mustafa†(Hüseyin)"))
    }
    func testCouples() {
        for t in ["Ahmet ile Fatma’nın çocukları: Ali, Veli", "Ahmet + Fatma: Ali, Veli", "Ahmet & Fatma: Ali, Veli", "Ahmet ve Fatma: Ali, Veli", "Ahmet - Fatma: Ali, Veli", "Ahmet ve Fatma'nın çocukları Ali, Veli", "Ahmet + Fatma => Ali, Veli", "Fatma ve Ahmet: Ali, Veli", "Ahmet/Fatma: Ali, Veli", "Ahmet Fatma çiftinin çocukları Ali, Veli", "Ahmet, eşi Fatma: Ali, Veli", "Ahmet eşi Fatma: Ali, Veli", "Ahmet'in eşi Fatma çocukları Ali, Veli", "Ahmet ve eşi Fatma'nın çocukları: Ali, Veli", "Ahmet (1901-1970) eşi Fatma (1905-1982)\nçocukları: Ali, Veli", "Ahmet + Fatma\n  Ali\n  Veli"] {
            let r = read(t); XCTAssertEqual(shape(r.family).replacingOccurrences(of: "†", with: ""), "Ahmet(Ali,Veli)", t); XCTAssertEqual(r.proposal.questions.count, 0, t); XCTAssertEqual(r.proposal.skipped.map(\.reason), [.wife], t); XCTAssertEqual(r.family.allPeople.compactMap(\.mother), ["Fatma", "Fatma"], t)
        }
        check("Dedem Mehmet, babaannem Fatma. Çocukları: Ahmet, Hasan", "Mehmet(Ahmet,Hasan)"); check("ناصر ومنيرة: راشد، خالد", "ناصر(راشد,خالد)", skipped: [.wife]); check("Omar and Maryam: Ali, Hasan", "Omar(Ali,Hasan)", skipped: [.wife])
        check("Mustafa: Hüseyin + Fatma, Ali + Zehra", "Mustafa(Hüseyin,Ali)", skipped: [.wife, .wife]); check("Mustafa: Hüseyin eşi Fatma, Ali eşi Zehra", "Mustafa(Hüseyin,Ali)", skipped: [.wife, .wife])
        check("Mustafa + Emine\n  Hüseyin + Fatma\n    Kemal\n    Orhan\n  Ali", "Mustafa(Hüseyin(Kemal,Orhan),Ali)", skipped: [.wife, .wife])
        check("Hüseyin ve Emine'den olan çocuklar: Kemal, Orhan", "Hüseyin(Kemal,Orhan)", skipped: [.wife])
        check("Mustafa'nın ilk eşinden çocukları: Hüseyin, Ali\nİkinci eşinden çocukları: Zeliha, Recep", "Mustafa(Hüseyin,Ali,Zeliha♀,Recep)"); check("Mustafa: Zeliha\nZeliha kocası Osman: Can", "Mustafa(Zeliha♀(Can))", skipped: [.wife])
    }
    /// Brothers and sisters are no couples.
    func testNoCouples() {
        check("Mustafa: Hüseyin, Fatma, Ali", "Mustafa(Hüseyin,Fatma♀,Ali)"); check("Mustafa: Hüseyin ve Fatma", "Mustafa(Hüseyin,Fatma♀)"); check("Mustafa: Ali + Veli + Fatma", "Mustafa(Ali,Veli,Fatma♀)"); check("Mustafa'nın çocukları: Hüseyin ve Fatma, Ali ve Zehra", "Mustafa(Hüseyin,Fatma♀,Ali,Zehra♀)")
        check("عيال ابراهيم: خالد + سعود + لطيفة", "ابراهيم(خالد,سعود,لطيفة♀)"); check("Mustafa: Hüseyin - Fatma - Ali", "Mustafa(Hüseyin,Fatma♀,Ali)"); check("Ahmet ve Mehmet: Ali, Veli", "", skipped: [.unclear])
    }
    func testNumberOfChildren() {
        check("Mustafa: Hüseyin, Ali, Recep\nAli'nin çocuğu olmadı\nHüseyin: 3 çocuk\nKemal\nOrhan\nGülten", "Mustafa(Hüseyin(Kemal,Orhan,Gülten♀),Ali,Recep)")
        XCTAssertEqual(read("Mustafa: Hüseyin, Ali\nAli'nin hiç çocuğu olmamış").family.allPeople.first { $0.name == "Ali" }?.note, "hiç çocuğu olmamış")
        check("Mustafa: Hüseyin, Ali\nHüseyin: çocuğu olmadı", "Mustafa(Hüseyin,Ali)"); check("Mustafa: Hüseyin, Ali\nAli hiç evlenmemiş", "Mustafa(Hüseyin,Ali)"); check("Mustafa: Hüseyin (3 çocuk), Ali (2 çocuk)", "Mustafa(Hüseyin,Ali)"); check("Mustafa 4 çocuklu: Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
        check("Mustafa evli 3 çocuk\nHüseyin\nAli\nZeliha", "Mustafa(Hüseyin,Ali,Zeliha♀)"); check("Mustafa: 2 erkek 1 kız\nHüseyin\nAli\nZeliha", "Mustafa(Hüseyin,Ali,Zeliha♀)"); check("Ali 2 çocuk Yusuf Tarık", "Ali(Yusuf,Tarık)"); check("Hüseyin evli 2 çocuğu var Kemal, Orhan", "Hüseyin(Kemal,Orhan)")
        check("Mustafa\n- Hüseyin: 2 çocuk\n  - Kemal\n  - Orhan\n- Ali: çocuk yok\n- Veli", "Mustafa(Hüseyin(Kemal,Orhan),Ali,Veli)"); check("Mustafa\n- Hüseyin: 2 çocuk\n- Ali: 3 çocuk\n- Veli", "Mustafa(Hüseyin,Ali,Veli)")
        // the fourth name is no child of Hüseyin
        check("Hüseyin: 2 çocuk\nKemal\nOrhan\nVeli", "Hüseyin(Kemal,Orhan)", questions: 1)
        XCTAssertEqual(read("Hüseyin: Orhan (evli, 2 çocuk), Gülten").family.allPeople.first { $0.name == "Orhan" }?.note, "evli")
        check("Mustafa: Oğuz, Oğuzhan, Kızıltan", "Mustafa(Oğuz,Oğuzhan,Kızıltan)"); check("Mustafa'nın 3 çocuğu oldu: Hüseyin, Ali, Veli", "Mustafa(Hüseyin,Ali,Veli)"); check("3 çocuk", "", skipped: [.noName])
    }
    func testHisChildren() {
        check("Mustafa\nOnun çocukları: Hüseyin, Ali", "Mustafa(Hüseyin,Ali)"); check("Bizim sülale\nEn büyük Mustafa\nOnun oğulları Hüseyin, Ali", "Mustafa(Hüseyin,Ali)", skipped: [.notNames]); check("Dedemiz Mustafa. Onun çocukları: Hüseyin, Ali", "Mustafa(Hüseyin,Ali)"); check("Mustafa\nBunun da 2 çocuğu var: Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
        check("Mustafa: Hüseyin\nonun oğlu Kemal\nonun oğlu Emre", "Mustafa(Hüseyin(Kemal(Emre)))"); check("Mustafa'nın oğlu Hüseyin, onun oğlu Kemal", "Mustafa(Hüseyin(Kemal))"); check("Mustafa\n  Hüseyin\n    onun çocukları Kemal, Orhan\n  Ali", "Mustafa(Hüseyin(Kemal,Orhan),Ali)")
        check("Mustafa: Hüseyin, Ali\nBunun çocukları: Kemal", "Mustafa(Hüseyin,Ali)", questions: 1); check("Mustafa: Hüseyin, Ali\nOnların çocukları: Kemal, Orhan", "Mustafa(Hüseyin,Ali)", questions: 1)
        check("Onur: Ali, Veli\nOnur'un çocukları: Can", "Onur(Ali,Veli,Can)")
    }
    func testSentences() {
        check("Dedem Mehmet'in Ahmet, Hasan ve Ayşe adında üç çocuğu var", "Mehmet(Ahmet,Hasan,Ayşe♀)"); check("Mehmet'in Ahmet isminde bir oğlu vardı", "Mehmet(Ahmet)"); check("Mehmet'in Ahmet, Ali isimli iki oğlu, Ayşe adında bir kızı var", "Mehmet(Ahmet,Ali,Ayşe♀)"); check("MEHMET'İN AHMET VE HASAN ADINDA İKİ OĞLU VAR", "Mehmet(Ahmet,Hasan)"); check("Ahmet amcamın Ali ve Veli adında 2 oğlu var", "Ahmet(Ali,Veli)")
        check("Hüseyin'in büyük oğlu Kemal, küçük oğlu Orhan, tek kızı Zeliha", "Hüseyin(Kemal,Orhan,Zeliha♀)"); check("Mustafa'nın ilk oğlu Hüseyin, ikinci oğlu Ali", "Mustafa(Hüseyin,Ali)")
        check("Hüseyin'in çocukları: Kemal\nOrhan da Hüseyin'in oğlu", "Hüseyin(Kemal,Orhan)"); check("Mustafa'nın çocukları: Ali, Hüseyin\nYusuf Ali'nin oğlu", "Mustafa(Ali(Yusuf),Hüseyin)"); check("Elif Kemal'in kızı", "Kemal(Elif♀)"); check("Kemal ve Orhan Hüseyin'in oğulları", "Hüseyin(Kemal,Orhan)")
        check("Mustafa: Hüseyin, Ali, bir de küçükken ölen Recep", "Mustafa(Hüseyin,Ali,Recep†)"); check("Mustafa: Hüseyin, bir de Recep", "Mustafa(Hüseyin,Recep)")
        check("Yusuf, kızı Elif, oğlu Can", "Yusuf(Elif♀,Can)")
        check("Kemal, Hüseyin'in oğlu", "Hüseyin(Kemal)"); check("Mehmet Ali'nin oğlu:\nCan", "Mehmet Ali(Can)"); check("Hüseyin'in oğlu Kemal", "Hüseyin(Kemal)")
    }
    func testNamesWithoutCommas() {
        check("mustafanın çocukları hüseyin ali zeliha\nhüseyinin çocukları kemal orhan\nalinin çocukları yusuf tarık", "Mustafa(Hüseyin(Kemal,Orhan),Ali(Yusuf,Tarık),Zeliha♀)"); check("Mustafa: Hüseyin, Ali\nHüseyin: Kemal Orhan\nAli: Yusuf Tarık Selim", "Mustafa(Hüseyin(Kemal,Orhan),Ali(Yusuf,Tarık,Selim))")
        // one name or two?
        check("Mustafa: Hüseyin Ali Zeliha\nAli: Mehmet Kemal", "Mustafa(Hüseyin,Ali,Zeliha♀)", questions: 1)
        check("Mustafa: Hüseyin Ali Zeliha\nAli: Ahmet Can\nZeliha: Mehmet Emin", "Mustafa(Hüseyin,Ali(Ahmet Can),Zeliha♀(Mehmet Emin))"); check("Mustafa: Hüseyin, Ali\nHüseyin: Kemal Orhan", "Mustafa(Hüseyin(Kemal Orhan),Ali)"); check("Nasuh'un çocukları: Mehmet Ali, Ayşe Nur, Hasan", "Nasuh(Mehmet Ali,Ayşe Nur♀,Hasan)")
    }

    // MARK: tables and the civil register
    func testPastedTables() {
        for s in ["\t", ";", ",", " | ", "   "] { check("Adı\(s)Baba Adı\nHüseyin\(s)Mustafa\nKemal\(s)Hüseyin\nOrhan\(s)Hüseyin", "Mustafa(Hüseyin(Kemal,Orhan))") }
        check("Merhaba, liste bu:\nAdı\tBaba Adı\tDoğum\nHüseyin\tMustafa\t1932\nKemal\tHüseyin\t1963", "Mustafa(Hüseyin(Kemal))", skipped: [.notNames]); check("Adı Soyadı\tBaba Adı\nHüseyin Karaduman\tMustafa\nKemal Karaduman\tHüseyin", "Mustafa(Hüseyin(Kemal))")
        check("Kemal\tHüseyin\nOrhan\tHüseyin", "Hüseyin(Kemal,Orhan)"); check("1. kuşak\t2. kuşak\nMustafa\tHüseyin\nMustafa\tAli", "Mustafa(Hüseyin,Ali)"); check("| Ad | Baba Adı |\n|---|---|\n| Hüseyin | Mustafa |", "Mustafa(Hüseyin)"); check("الاسم\tالأب\nراشد\tناصر\nعلي\tراشد", "ناصر(راشد(علي))")
        check("Mustafa\n\tHüseyin\n\t\tKemal\n\tAli", "Mustafa(Hüseyin(Kemal),Ali)"); check("Mustafa:\tHüseyin, Ali\nHüseyin:\tKemal, Orhan", "Mustafa(Hüseyin(Kemal,Orhan),Ali)"); check("Mustafa:\n1.\tHüseyin\n2.\tAli", "Mustafa(Hüseyin,Ali)"); check("Hüseyin, Mustafa\nKemal, Hüseyin", "", questions: 2)
    }
    private var register: [[String]] {
        [["Sıra", "Cinsiyet", "Yakınlık Derecesi", "Adı", "Soyadı", "Baba Adı", "Ana Adı", "Doğum Yeri ve Tarihi", "İl-İlçe-Mahalle/Köy", "Cilt-Hane-Birey Sıra No", "Medeni Hali", "Durumu / Ölüm Tarihi"],
         ["1", "E", "Kendisi", "EMRE", "KARADUMAN", "KEMAL", "NURTEN", "OSMANGAZİ 14/03/1995", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-67", "Bekar", "Sağ"],
         ["2", "K", "Annesi", "NURTEN", "KARADUMAN", "HALİL", "SANİYE", "İNEGÖL 02/05/1968", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-41", "Evli", "Sağ"],
         ["3", "E", "Babası", "KEMAL", "KARADUMAN", "HÜSEYİN", "FATMA", "OSMANGAZİ 11/09/1963", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-22", "Evli", "Sağ"],
         ["4", "E", "Annesinin Babası", "HALİL", "TOKGÖZ", "ÖMER", "AYŞE", "İNEGÖL 01/07/1935", "BURSA-İNEGÖL-KURŞUNLU MAH.", "44-18-3", "Evli", "Ölüm 12/02/2004"],
         ["5", "E", "Babasının Babası", "HÜSEYİN", "KARADUMAN", "MUSTAFA", "EMİNE", "KELES 01/07/1932", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-5", "Evli", "Ölüm 03/01/1999"],
         ["6", "E", "Kardeşi", "MURAT", "KARADUMAN", "KEMAL", "NURTEN", "OSMANGAZİ 20/12/1990", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-60", "Evli", "Sağ"],
         ["7", "K", "Kardeşi", "ELİF", "DURMUŞOĞLU", "KEMAL", "NURTEN", "OSMANGAZİ 08/08/1998", "BURSA-NİLÜFER-ÖZLÜCE MAH.", "31-77-12", "Evli", "Sağ"],
         ["8", "E", "Kardeşinin Oğlu", "CAN", "KARADUMAN", "MURAT", "PELİN", "OSMANGAZİ 08/08/2020", "BURSA-OSMANGAZİ-ÇEKİRGE MAH.", "12-345-70", "Bekar", "Sağ"]]
    }
    /// The page of the civil register with tabs, wide blanks, single blanks, one cell per line, with and without titles.
    func testCivilRegister() {
        let tree = "Mustafa(Hüseyin†(Kemal(Murat(Can),Emre,Elif♀)))", all = register, bare = Array(all.dropFirst())
        for t in [all.map { $0.joined(separator: "\t") }, bare.map { $0.joined(separator: "\t") }, all.map { $0.joined(separator: "   ") }, all.map { $0.joined(separator: " ") }, bare.map { $0.joined(separator: " ") }, all.map { $0.joined(separator: "\n") }].map({ $0.joined(separator: "\n") }) {
            check(t, tree, skipped: [.wife, .mothersSide]); XCTAssertEqual(read(t).family.title, "KARADUMAN".capitalized(with: Locale(identifier: "tr"))); XCTAssertEqual(years(t, "Hüseyin"), "1932-1999"); XCTAssertEqual(read(t).family.allPeople.first { $0.name == "Emre" }?.mother, "Nurten")
        }
    }
    func testCivilRegisterInShort() {
        check("Babası KEMAL KARADUMAN HÜSEYİN FATMA", "Hüseyin(Kemal)"); check("Babası\tKEMAL\tKARADUMAN\tHÜSEYİN\tFATMA\nBabasının Babası\tHÜSEYİN\tKARADUMAN\tMUSTAFA\tEMİNE", "Mustafa(Hüseyin(Kemal))"); check("Kendisi EMRE KARADUMAN\nBabası KEMAL KARADUMAN\nBabasının Babası HÜSEYİN KARADUMAN", "Hüseyin(Kemal(Emre))")
        check("Babası - KEMAL KARADUMAN - 1963\nBabasının Babası - HÜSEYİN KARADUMAN - 1932", "Hüseyin(Kemal)"); check("1 E Kendisi MEHMET ALİ YILMAZ KEMAL FATMA NUR BURSA 14/03/1985 Evli Sağ\n2 E Babası KEMAL YILMAZ HASAN EMİNE BURSA 14/03/1965 Evli Sağ\n3 K Kızı ECE YILMAZ MEHMET ALİ SELİN BURSA 14/03/2012 Bekar Sağ\n4 E Kızının Oğlu EFE KAYA BURAK ECE BURSA 14/03/2035 Bekar Sağ", "Hasan(Kemal(Mehmet Ali(Ece♀(Efe))))")
        XCTAssertEqual(read("EMRE KARADUMAN\nBaba Adı: KEMAL\nAna Adı: NURTEN").proposal.questions.count, 0)
    }
}
