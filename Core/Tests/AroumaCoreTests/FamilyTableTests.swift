import XCTest
@testable import AroumaCore

/// Tables as families really write them: many words for a column, several columns of children, several sheets, whole lineages.
final class FamilyTableTests: XCTestCase {
    /// "الأب|الأبناء / سالم|حمد، زيد"
    func rows(_ s: String) -> [[String]] { s.components(separatedBy: " / ").map { $0.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) } } }
    func check(_ s: String, _ wanted: String, into f: Family? = nil, questions: Int = 0, skipped: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let r = table(rows(s), into: f, file: file, line: line)
        XCTAssertEqual(shape(r.family), wanted, file: file, line: line)
        XCTAssertEqual(r.proposal.questions.count, questions, "\(r.proposal.questions.map { $0.names.joined(separator: "+") + ": " + $0.text(.ar) })", file: file, line: line)
        XCTAssertEqual(r.proposal.skipped.count, skipped, "\(r.proposal.skipped.map(\.text))", file: file, line: line)
    }
    // MARK: a father and his children
    func testFatherAndSons() {
        let body = "سالم|حمد، زيد / حمد|بدر، بندر / زيد|ماجد، وليد", w = "سالم(حمد(بدر,بندر),زيد(ماجد,وليد))"
        for h in ["الأب|الأبناء", "الأب|الأولاد", "رب الأسرة|الأبناء", "اسم رب الأسرة|أسماء الأولاد", "رب العائلة|العيال", "الوالد|أسماء الأبناء", "الأب|الذرية", "المسؤول|الأبناء", "الأب|الأنجال"] { check(h + " / " + body, w) }
        check(body, w)                                                                              // no heading at all
        check(body + " / بدر|راكان، فواز", "سالم(حمد(بدر(راكان,فواز),بندر),زيد(ماجد,وليد))")
        check("الأبناء|الأب / حمد، زيد|سالم / بدر، بندر|حمد", "سالم(حمد(بدر,بندر),زيد)")
        check("حمد، زيد|سالم / بدر، بندر|حمد", "سالم(حمد(بدر,بندر),زيد)")
        check("سالم|حمد و زيد / حمد|بدر - بندر", "سالم(حمد(بدر,بندر),زيد)")
        check("Baba|Çocuklar / Salih|Hamdi, Ziya / Hamdi|Bedir, Kemal", "Salih(Hamdi(Bedir,Kemal),Ziya)")
        check("Aile reisi|Çocukları / Salih|Hamdi, Ziya / Hamdi|Bedir", "Salih(Hamdi(Bedir),Ziya)")
        check("Father|Children / Omar|Ali, Hamza / Ali|Bilal", "Omar(Ali(Bilal),Hamza)")
        // a father is written once, his sons stand below each other
        check("الأب|الأبناء / سالم|حمد / |زيد / حمد|بدر / |بندر", "سالم(حمد(بدر,بندر),زيد)")
        // neighbours: name and father stay what they are
        check("راشد|ناصر / خالد|ناصر / علي|راشد / سعد|راشد", "ناصر(راشد(علي,سعد),خالد)")
        check("الاسم|الأب / راشد|ناصر / خالد|ناصر / علي|راشد", "ناصر(راشد(علي),خالد)")
        check("الاسم|ابن / سالم| / حمد|سالم / بدر|حمد", "سالم(حمد(بدر))")
        check("الاسم|ولد / حمد|سالم / بدر|حمد", "سالم(حمد(بدر))")
    }
    func testChildrenInSeveralColumns() {
        for h in ["اسم الأب|الابن الأول|الابن الثاني|الابن الثالث", "الأب|الأبناء||", "الأب|الابن|الابن|الابن", "الأب|ابن 1|ابن 2|ابن 3", "الأب|الولد الأول|الولد الثاني|الولد الثالث", "Baba|1. çocuk|2. çocuk|3. çocuk", "Father|Son 1|Son 2|Son 3"] {
            check(h + " / سالم|حمد|زيد|سيف / حمد|بدر|بندر", "سالم(حمد(بدر,بندر),زيد,سيف)")
        }
        // neighbours: a number among the children is no name, one son alone is one son
        check("الأب|عدد الأبناء|الابن الأول|الابن الثاني / سالم|2|حمد|زيد", "سالم(حمد,زيد)")
        check("الأب|الابن / سالم|حمد / سالم|زيد", "سالم(حمد,زيد)")
    }
    func testDaughtersAndGrandchildren() {
        for h in ["الأب|الأبناء|البنات", "الأب|أسماء الأبناء|أسماء البنات", "الأب|الأولاد|البنات", "الأب|الذكور|الإناث", "Baba|Oğulları|Kızları", "Father|Sons|Daughters"] {
            check(h + " / سالم|حمد، زيد|نورة، سارة / حمد|بدر|هيا", "سالم(حمد(بدر,هيا♀),زيد,نورة♀,سارة♀)")
        }
        let w = "سالم(حمد(بدر,بندر,نايف),زيد(ماجد,وليد))"
        for h in ["الجد|الأبناء|الأحفاد", "الجد|الأب|الابن", "الأب|الأبناء|الأحفاد", "الأب|الابن|الحفيد", "الجد|الأولاد|أبناء الأولاد", "الجيل الأول|الجيل الثاني|الأحفاد", "Dede|Çocuklar|Torunlar", "Grandfather|Sons|Grandsons"] {
            check(h + " / سالم|حمد|بدر / ||بندر / ||نايف / |زيد|ماجد / ||وليد", w)
            check(h + " / سالم|حمد|بدر / سالم|حمد|بندر / سالم|حمد|نايف / سالم|زيد|ماجد / سالم|زيد|وليد", w)
        }
        check("الجد|الأبناء|الأحفاد / سالم|حمد|بدر، بندر، نايف / |زيد|ماجد، وليد", w)
        // the father of these grandsons is not written: nobody is hung one step too high
        let r = table(rows("الجد|الأبناء|الأحفاد / سالم|حمد|بدر / سالم||ماجد")); XCTAssertEqual(shape(r.family), "سالم(حمد(بدر))"); XCTAssertEqual(r.proposal.questions.first?.names, ["ماجد"])
        let s = table(rows("الجد|الأبناء|الأحفاد / سالم|حمد، زيد|ماجد")); XCTAssertEqual(shape(s.family), "سالم(حمد,زيد)"); XCTAssertEqual(s.proposal.questions.first?.choices.count, 2)
        XCTAssertEqual(s.proposal.questions.first?.text(.ar), "بجانبه في السطر اسمان: حمد وزيد. أيهما أبوه؟")
    }
    func testMixedGenerationHeadings() {
        let body = " / سالم|حمد|بدر|راكان|فواز / سالم|حمد|بدر|راكان|عمر / سالم|حمد|بندر / سالم|زيد|ماجد|وليد", w = "سالم(حمد(بدر(راكان(فواز,عمر)),بندر),زيد(ماجد(وليد)))"
        for h in ["الجد|الأبناء|الأحفاد|أبناء الأحفاد|الجيل الخامس", "الجد|الابن|الحفيد|ابن الحفيد|ابن ابن الحفيد", "الجد الأول|الجد الثاني|الجد الثالث|الأب|الابن", "المستوى 1|المستوى 2|المستوى 3|المستوى 4|المستوى 5", "ج1|ج2|ج3|ج4|ج5", "الجيل الأول|الثاني|الثالث|الرابع|الخامس", "1. nesil|2. nesil|3. nesil|4. nesil|5. nesil"] { check(h + body, w) }
    }
    func testOneRowPerPerson() {
        for h in ["اسم الابن|اسم الأب|اسم الجد", "الابن|الأب|الجد", "الاسم|اسم الأب|اسم الجد", "الابن|الوالد|جده", "Çocuk|Baba|Dede", "Son|Father|Grandfather"] {
            check(h + " / سالم|| / حمد|سالم| / زيد|سالم| / بدر|حمد|سالم / بندر|حمد|سالم / راكان|بندر|حمد", "سالم(حمد(بدر,بندر(راكان)),زيد)")
            check(h + " / حمد|سالم|راشد / زيد|سالم|راشد / بدر|حمد|سالم / راكان|بدر|حمد", "راشد(سالم(حمد(بدر(راكان)),زيد))")
        }
        check("اسم الابن|اسم الأب|اسم الجد / راكان|بندر|حمد", "حمد(بندر(راكان))", into: nil)
        check("اسم الابن|اسم الأب|اسم الجد / بندر|حمد|سالم / راكان|بندر|حمد", "سالم(حمد(زيد,بندر(راكان)))", into: family("سالم(حمد(زيد))"))
    }
    /// The oldest of all has a grandson of his own name: his sons stay his sons.
    func testGrandsonNamedAfterTheOldest() {
        for own in ["", "سالم|| / "] {
            check("الاسم|الأب|الجد / \(own)راشد|سالم| / سعد|سالم| / محمد|سالم| / فهد|راشد|سالم / سالم|سعد|سالم / تركي|سالم|سعد", "سالم(راشد(فهد),سعد(سالم(تركي)),محمد)")
            check("الاسم|الأب|الجد / \(own)سعد|سالم| / سالم|سعد|سالم", "سالم(سعد(سالم))")
        }
        check("الأب|الأبناء / سالم|راشد، سعد / سعد بن سالم|سالم، فيصل / راشد بن سالم|فهد", "سالم(راشد(فهد),سعد(سالم,فيصل))")
        check("الاسم|الأب|الجد / حمد|سالم| / بدر|حمد|سالم", "ناصر(سالم(حمد(بدر)),خالد)", into: family("ناصر(سالم,خالد)"))                  // nothing to tell apart: the one in the tree
    }
    // MARK: names in several columns
    func testNumberedNames() {
        let w = "علي(راشد(سالم(حمد(بدر,بندر),زيد)))", body = " / حمد|سالم|راشد|علي / زيد|سالم|راشد|علي / بدر|حمد|سالم|راشد / بندر|حمد|سالم|راشد"
        for h in ["الاسم الأول|الاسم الثاني|الاسم الثالث|الاسم الرابع", "الاسم|الاسم 2|الاسم 3|الاسم 4", "الاسم|الثاني|الثالث|الرابع", "الأول|الثاني|الثالث|الرابع", "الاسم|الأب|الجد|جد الأب", "الاسم|الوالد|الجد|الجد الثاني", "الاسم الأول|اسم الأب|اسم الجد|الاسم الرابع", "الاسم|اسم الوالد|والد الوالد|جد الوالد"] { check(h + body, w) }
        check("الاسم الأول|الثاني|الثالث|اللقب / حمد|سالم|راشد|الفهيد / بدر|حمد|سالم|الفهيد", "راشد(سالم(حمد(بدر)))")
        check("الاسم|الثاني|الثالث|العائلة / حمد|سالم|راشد|الفهيد / بدر|حمد|سالم|الفهيد", "راشد(سالم(حمد(بدر)))")
        check("الاسم|الاسم الثاني|الاسم الثالث / حمد|سالم|الفهيد / زيد|سالم|الفهيد / بدر|حمد|الفهيد", "سالم(حمد(بدر),زيد)")
        // in Latin letters the second name is his own unless the list says otherwise
        check("First name|Middle name|Father / Ali|Can|Omar / Hamza||Omar", "Omar(Ali,Hamza)", skipped: 1)
    }
    // MARK: numbers
    func testNumbersUnderAnyHeading() {
        for h in ["الكود|الاسم|كود الأب", "الرقم التسلسلي|الاسم|الرقم التسلسلي للأب", "الرمز|الاسم|رمز الأب", "م|الاسم|رقم الوالد", "المعرف|الاسم|معرف الأب", "التسلسل|الاسم|تسلسل الوالد", "Kod|İsim|Baba kodu", "ID|Name|Parent ID"] {
            check(h + " / 1|سالم| / 2|حمد|1 / 3|زيد|1 / 4|بدر|2", "سالم(حمد(بدر),زيد)")
        }
        for h in ["م|الاسم", "الترقيم|الاسم", "الرقم|الاسم", "No|İsim", "التسلسل|الاسم"] {
            check(h + " / 1|سالم / 1.1|حمد / 1.1.1|بدر / 1.2|زيد / 1.2.1|ماجد", "سالم(حمد(بدر),زيد(ماجد))")
            check(h + " / 1|سالم / 1-1|حمد / 1-1-1|بدر / 1-2|زيد", "سالم(حمد(بدر),زيد)")
        }
        check("م|الاسم / 1|سالم / " + (1...11).map { "1.\($0 == 10 ? 1 : $0)|" + ["حمد", "زيد", "سعد", "فهد", "بدر", "ماجد", "وليد", "نايف", "خالد", "عمر", "علي"][$0 - 1] }.joined(separator: " / ") + " / 1.2.1|ريان", "سالم(حمد,زيد(ريان),سعد,فهد,بدر,ماجد,وليد,نايف,خالد,عمر,علي)")
        // 1.3.1 without a 1.3 is not hung on 1
        let r = table(rows("م|الاسم / 1|سالم / 1.1|حمد / 1.1.1|بدر / 1.1.2|بندر / 1.2|زيد / 1.2.1|سيف / 1.3.1|ماجد")); XCTAssertEqual(shape(r.family), "سالم(حمد(بدر,بندر),زيد(سيف))"); XCTAssertEqual(r.proposal.questions.map(\.names), [["ماجد"]])
        // neighbours: plain numbers only count the lines
        check("م|الاسم|الأب / 1|راشد|ناصر / 2|خالد|ناصر", "ناصر(راشد,خالد)")
        check("م|الاسم|رقم الجوال|الأب / 1|راشد|0501234567|ناصر", "ناصر(راشد)")
    }
    func testSameNumberTwice() throws {
        let r = table(rows("رقم|الاسم|رقم الأب / 1|سالم| / 2|حمد|1 / 3|زيد|1 / 3|سعد|1 / 4|بدر|3 / 5|ماجد|2"))
        XCTAssertEqual(shape(r.family), "سالم(حمد(ماجد),زيد,سعد)"); let q = try XCTUnwrap(r.proposal.questions.only)
        XCTAssertEqual(q.names, ["بدر"]); XCTAssertEqual(q.text(.ar), "الرقم 3 مكتوب لاثنين: زيد وسعد. أيهما أبوه؟"); XCTAssertEqual(q.choices.map(\.title.ar), ["زيد بن سالم", "سعد بن سالم"])
        XCTAssertEqual(shape(table(rows("رقم|الاسم|رقم الأب / 1|سالم| / 2|حمد|1 / 3|زيد|1 / 3|سعد|1 / 4|بدر|3 / 5|ماجد|2"), answer: [(q.id, q.choices[1].answer)]).family), "سالم(حمد(ماجد),زيد,سعد(بدر))")
        // the father's name beside the number tells, and a line copied whole is one man
        check("رقم|الاسم|رقم الأب|اسم الأب / 1|سالم|| / 3|زيد|1|سالم / 3|سعد|1|سالم / 4|بدر|3|سعد", "سالم(زيد,سعد(بدر))")
        // the number of a father who is not in the list
        let m = table(rows("رقم|الاسم|رقم الأب / 1|سالم| / 2|حمد|1 / 4|بدر|9")); XCTAssertEqual(m.proposal.questions.first?.text(.ar), "الرقم 9 غير موجود في الجدول. من أبوه؟"); check("numara|isim|baba no / 5|Hasan|2 / 6|Ali|5", "Hasan(Ali)"); XCTAssertEqual(table(rows("Ad|Baba Adı|Ana Adı / Ali|Hasan|Emine / Veli|Hasan|Fatma")).family.allPeople.compactMap(\.mother), ["Emine", "Fatma"]); XCTAssertEqual(shape(m.family), "سالم(حمد)"); XCTAssertEqual(m.proposal.questions.map(\.names), [["بدر"]])
    }
    // MARK: lineages without «بن»
    func testLineagesOfAnyLength() {
        check("الاسم الكامل / سالم راشد / حمد سالم راشد / زيد سالم راشد / بدر حمد سالم راشد / راكان بدر حمد سالم راشد / فواز راكان بدر حمد سالم راشد", "راشد(سالم(حمد(بدر(راكان(فواز))),زيد))")
        check("الاسم / سالم راشد الفهيد / حمد سالم راشد الفهيد / بدر حمد سالم راشد الفهيد / راكان بدر حمد سالم راشد الفهيد", "راشد(سالم(حمد(بدر(راكان))))")
        check("م|الاسم الرباعي|الجوال / 1|حمد سالم راشد علي|05 / 2|زيد سالم راشد علي|05 / 3|بدر حمد سالم راشد|05", "علي(راشد(سالم(حمد(بدر),زيد)))")
        check("الاسم / عبد الله راشد آل فهيد / عبد الرحمن عبد الله راشد آل فهيد / حمد عبد الله راشد آل فهيد / سعد حمد عبد الله راشد آل فهيد", "راشد(عبد الله(عبد الرحمن,حمد(سعد)))")
        check("الاسم الثلاثي|متوفى / حمد سالم راشد|✓ / زيد سالم راشد|", "راشد(سالم(حمد†,زيد))")
        check("الاسم الكامل|الجنس|ملاحظات / راشد عبدالله|ذكر|طبيب / فهد راشد عبدالله|ذكر| / نورة فهد راشد عبدالله|أنثى|", "عبدالله(راشد(فهد(نورة♀)))")
        // neighbours: with «بن» as before; a double name stays one; three names that agree with nothing are asked about
        check("الاسم / سعد بن راشد بن ناصر / علي بن راشد بن ناصر / فهد بن خالد بن ناصر", "ناصر(راشد(سعد,علي),خالد(فهد))")
        check("الاسم|الأب / محمد علي|سالم / محمد أمين|سالم", "سالم(محمد علي,محمد أمين)")
        let r = table(rows("الاسم / سعد راشد ناصر / بدر ماجد وليد")); XCTAssertFalse(r.proposal.reading.spacedLines.isEmpty)
    }
    func testFatherWithHisWholeName() {
        check("الاسم|اسم الأب الكامل / حمد|سالم راشد علي / زيد|سالم راشد علي / بدر|حمد سالم راشد / بندر|حمد سالم راشد", "علي(راشد(سالم(حمد(بدر,بندر),زيد)))")
        check("الاسم|الأب / سالم|راشد / حمد|سالم راشد / بدر|حمد سالم راشد / ماجد|زيد سالم راشد", "راشد(سالم(حمد(بدر),زيد(ماجد)))")
        check("الاسم|الأب / سالم| / حمد|سالم بن راشد / زيد|سالم راشد / بدر|حمد سالم", "راشد(سالم(حمد(بدر),زيد))")
        check("الأب|الأبناء / سالم راشد|حمد، زيد / حمد سالم راشد|بدر، بندر", "راشد(سالم(حمد(بدر,بندر),زيد))")
        check("الاسم|الأب|الجد / بدر|حمد|سالم راشد / زيد|سالم|راشد", "راشد(سالم(حمد(بدر),زيد))")
        // neighbours: double names, and a man who is listed with a name of two words
        check("الاسم|الأب / خالد|محمد علي / سعد|محمد علي", "محمد علي(خالد,سعد)")
        check("الاسم|الأب / فهد سالم|ناصر / بدر|فهد سالم", "ناصر(فهد سالم(بدر))")
        check("الاسم|الأب / خالد|عبد الرحمن / سعد|أبو بكر", "عبد الرحمن(خالد)", questions: 1)
        check("الاسم|الأب / Ali|Mehmet Can / Veli|Mehmet Can", "Mehmet Can(Ali,Veli)")
    }
    func testFamilyNameOfTheOldest() {
        check("الاسم|اسم الأب / سالم القحطان| / حمد|سالم / بدر|حمد", "سالم(حمد(بدر))")
        check("الاسم / عبدالله الرويضان / راشد بن عبدالله الرويضان / فهد بن راشد بن عبدالله الرويضان", "عبدالله(راشد(فهد))")
        check("الاسم|اسم الأب / سالم القحطان| / حمد|سالم القحطان", "سالم القحطان(حمد)")
    }
    // MARK: what else a row says
    func testMarksOfDeath() {
        for h in ["متوفى", "المتوفى", "رحمه الله"] where TableReader.role(h) == .late { for m in ["✓", "✔", "√", "☑", "نعم", "x", "متوفى", "رحمه الله", "1"] { check("الاسم|الأب|\(h) / حمد|سالم|\(m) / زيد|سالم|", "سالم(حمد†,زيد)") } }
        for m in ["ت", "م"] { check("الاسم|الأب|متوفى / حمد|سالم|\(m) / زيد|سالم|", "سالم(حمد†,زيد)") }
        for m in ["✗", "حي", "لا", "على قيد الحياة", "sağ", "-"] { check("الاسم|الأب|متوفى / حمد|سالم|\(m)", "سالم(حمد)") }
        check("الاسم|الأب|الجنس / حمد|سالم|م", "سالم(حمد)")
        check("Ad|Baba|Rahmetli / Ali|Ömer|✓ / Veli|Ömer|", "Ömer(Ali†,Veli)")
    }
    func testDeathInTheNotes() throws {
        func note(_ s: String) -> Person { table([["الاسم", "الأب", "ملاحظات"], ["حمد", "سالم", s]]).family.allPeople.first { $0.name == "حمد" }! }
        for s in ["متوفى", "رحمه الله", "توفي", "الله يرحمه", "المرحوم"] { let p = note(s); XCTAssertTrue(p.passedAway, s); XCTAssertEqual(p.note, "", s) }
        let y = note("توفي رحمه الله عام 1420"); XCTAssertTrue(y.passedAway); XCTAssertEqual(y.death, LifeDate(.hijri, 1420))
        for s in ["توفي صغيرا", "مهندس، توفي في الرياض"] { let p = note(s); XCTAssertTrue(p.passedAway, s); XCTAssertEqual(p.note, s) }
        // somebody else died, or nobody
        for s in ["توفي والده وهو صغير", "زوجته رحمها الله", "مهندس", "يسكن في الرياض", "babası vefat etti"] { let p = note(s); XCTAssertFalse(p.passedAway, s); XCTAssertEqual(p.note, s) }
        for s in ["لا يوجد", "-", "---", "غير معروف", "حي"] { let p = table([["الاسم", "الأب", "تاريخ الوفاة"], ["حمد", "سالم", s]]).family.allPeople.first { $0.name == "حمد" }!; XCTAssertFalse(p.passedAway, s); XCTAssertEqual(p.note, "", s) }
    }
    /// The table comes once more with new remarks about people who are in the tree.
    func testNotesOfKnownPeople() throws {
        func again(_ old: String, _ new: String) -> (Person, ImportProposal) {
            var f = family("سالم(حمد,زيد)"), p = f[1]!; p.note = old; f.load(f.allPeople.map { $0.id == 1 ? p : $0 })
            let r = table([["الاسم", "الأب", "ملاحظات"], ["حمد", "سالم", new], ["زيد", "سالم", ""]], into: f); return (r.family[1]!, r.proposal)
        }
        let a = again("", "طبيب"); XCTAssertEqual(a.0.note, "طبيب"); XCTAssertEqual(a.1.updates.map { $0.text(.ar) }, ["ملاحظة: طبيب"])
        XCTAssertEqual(again("مهندس", "يسكن جدة").0.note, "مهندس، يسكن جدة")
        for (o, n) in [("طبيب", "طبيب"), ("طبيب في جدة", "طبيب"), ("طبيب", "")] { let r = again(o, n); XCTAssertEqual(r.0.note, o); XCTAssertTrue(r.1.updates.isEmpty) }
    }
    func testDittoAndRemarks() {
        for d in ["\"", "//", "=", "〃", "''", "نفسه", "\" \""] { check("الاسم|الأب / حمد|سالم / زيد|\(d) / بدر|حمد / بندر|\(d)", "سالم(حمد(بدر,بندر),زيد)") }
        for m in ["ملاحظة: يوجد نقص في فرع زيد", "ملاحظات: يراجع سعد", "تنبيه: القائمة ناقصة", "Not: eksik var", "Note: incomplete"] { check("الاسم|الأب / حمد|سالم / زيد|سالم / \(m)|", "سالم(حمد,زيد)", skipped: 1) }
        XCTAssertEqual(try Table(data: Data("الاسم,الأب\nحمد,سالم\nزيد,\"\nسعد,\"سالم\"\n".utf8), name: "a.csv").rows.map(\.cells), [["الاسم", "الأب"], ["حمد", "سالم"], ["زيد", "\""], ["سعد", "سالم"]])
        XCTAssertTrue(table(rows("الاسم|الأب / حمد|سالم / زيد|-")).proposal.questions.contains { $0.names == ["زيد"] })                       // a dash is no ditto mark
    }
    // MARK: nothing vanishes in silence
    func testUnusedColumnsAreReported() {
        func left(_ s: String) -> [String] { table(rows(s)).proposal.reading.unusedColumns }
        XCTAssertEqual(left("الاسم|الأب|الأخ / حمد|سالم|زيد / بدر|حمد|ماجد"), ["الأخ"])
        XCTAssertEqual(left("الاسم|الأب|زوج البنت / حمد|سالم|خالد / بدر|حمد|سعد"), ["زوج البنت"])
        XCTAssertEqual(left("الاسم|الأب|الزوجة / حمد|سالم|نورة / بدر|حمد|سارة"), ["الزوجة"])
        XCTAssertEqual(left("الاسم|الأب|| / حمد|سالم||زيد / بدر|حمد||سعد"), ["العمود 4"])
        XCTAssertEqual(left("İsim|Baba|Kirve / Ali|Ömer|Veli / Can|Ali|Hasan"), ["Kirve"])
        for s in ["الاسم|الأب|الجوال / حمد|سالم|050", "الاسم|الأب|المدينة / حمد|سالم|الرياض", "الاسم|الأب|المهنة / حمد|سالم|مهندس", "الاسم|الأب|القبيلة / حمد|سالم|تميم", "الاسم|الأب|الحالة الاجتماعية / حمد|سالم|متزوج", "الاسم|الأب|عدد الأبناء / حمد|سالم|3"] { XCTAssertEqual(left(s), [], s) }
        let p = table(rows("الاسم|الأب|الأخ / حمد|سالم|زيد / بدر|حمد|ماجد")).proposal; XCTAssertEqual(p.skipped.map(\.text), ["عمود «الأخ»: زيد، ماجد"]); XCTAssertEqual(p.skipped.first?.line, 1)
    }
    func testNameWithHisChildren() {
        check("الاسم|اسم الأب|الأبناء / سالم||حمد وزيد / حمد|سالم|بدر، بندر / زيد|سالم|لا يوجد", "سالم(حمد(بدر,بندر),زيد)")
        check("الاسم|الأبناء / سالم|حمد وزيد / حمد|بدر", "سالم(حمد(بدر),زيد)")
        check("الاسم|الأب|الأبناء / حمد|سالم|بدر / بدر|حمد|", "سالم(حمد(بدر))")
    }
    // MARK: sheets
    func sheets(_ s: String..., into f: Family? = nil) -> Read {
        var p = ImportProposal(table: Table(sheets: s.enumerated().map { ("ورقة \($0 + 1)", rows($1)) }), into: f ?? empty()), e = FamilyEditor(p.family); _ = p.questions
        return Read(family: { _ = try? p.apply(to: &e); return e.family }(), proposal: p, ids: [])
    }
    func testAllSheetsAreRead() throws {
        // one sheet per branch, the same oldest man on each
        let a = sheets("الاسم|الأب / راشد|سالم / فهد|راشد", "الاسم|الأب / محمد|سالم / ناصر|محمد", "الاسم|الأب / سعد|سالم"); XCTAssertEqual(shape(a.family), "سالم(راشد(فهد),محمد(ناصر),سعد)"); XCTAssertEqual(a.proposal.questions.count, 0)
        // the branch hangs on a son who stands on the first sheet
        XCTAssertEqual(shape(sheets("الأب|الأبناء / سالم|راشد، محمد", "الأب|الأبناء / راشد|فهد، تركي", "الأب|الأبناء / محمد|ناصر").family), "سالم(راشد(فهد,تركي),محمد(ناصر))")
        XCTAssertEqual(shape(sheets("الجيل الأول|الجيل الثاني|الجيل الثالث / سالم|حمد|بدر / سالم|حمد|بندر", "الجيل الأول|الجيل الثاني|الجيل الثالث / سالم|زيد|ماجد").family), "سالم(حمد(بدر,بندر),زيد(ماجد))")
        XCTAssertEqual(shape(sheets("الاسم / راشد بن سالم / فهد بن راشد بن سالم", "الاسم / محمد بن سالم").family), "سالم(راشد(فهد),محمد)")
        // the same list twice, and different kinds of tables
        XCTAssertEqual(shape(sheets("الاسم|الأب / راشد|سالم / فهد|راشد", "الاسم|الأب / راشد|سالم / فهد|راشد").family), "سالم(راشد(فهد))")
        XCTAssertEqual(shape(sheets("الاسم|الأب / راشد|سالم / محمد|سالم", "الأب|الأبناء / راشد|فهد، تركي").family), "سالم(راشد(فهد,تركي),محمد)")
        // a sheet without names is mentioned, not read; a line is found by its sheet
        let b = sheets("الاسم|الأب / راشد|سالم", "المدينة|العدد / الرياض|12 / جدة|7"); XCTAssertEqual(shape(b.family), "سالم(راشد)"); XCTAssertEqual(b.proposal.skipped.map(\.text), ["الورقة «ورقة 2»"])
        let q = try XCTUnwrap(sheets("الاسم|الأب / راشد|سالم / محمد|سالم", "الاسم|الأب / بدر|").proposal.questions.first { $0.names == ["بدر"] }); XCTAssertEqual(q.place(.ar), "الورقة 2، السطر 2"); XCTAssertEqual(q.place(.tr), "2. sayfa, 2. satır"); XCTAssertEqual(q.place(.en), "Sheet 2, row 2")
    }
    /// Cousins of one name on two sheets do not become one man.
    func testCousinsOnTwoSheets() {
        let r = sheets("الاسم|الأب|الجد / راشد|سالم| / علي|راشد|سالم / بدر|علي|راشد", "الاسم|الأب|الجد / محمد|سالم| / علي|محمد|سالم / ماجد|علي|محمد"); XCTAssertEqual(shape(r.family), "سالم(راشد(علي(بدر)),محمد(علي(ماجد)))"); XCTAssertEqual(r.proposal.questions.count, 0)
    }
}
