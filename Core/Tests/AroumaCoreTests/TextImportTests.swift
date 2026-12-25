import XCTest
@testable import AroumaCore

final class TextImportTests: XCTestCase {
    func check(_ text: String, _ wanted: String, into f: Family? = nil, answer: [(String, ImportAnswer)] = [], questions: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let r = read(text, into: f, answer: answer, file: file, line: line)
        XCTAssertEqual(shape(r.family), wanted, file: file, line: line)
        XCTAssertEqual(r.proposal.questions.filter { !answer.map(\.0).contains($0.id) }.map(\.id).count, questions, "\(r.proposal.questions.map { $0.text(.ar) + $0.names.joined() })", file: file, line: line)
    }
    // MARK: outlines
    func testIndented() { check("ناصر\n  راشد\n    علي\n    سعد\n  خالد", "ناصر(راشد(علي,سعد),خالد)") }
    func testTabs() { check("Nasuh\n\tRaşit\n\t\tAli\n\tHalit", "Nasuh(Raşit(Ali),Halit)") }
    func testUnevenIndent() { check("ناصر\n   راشد\n      علي\n  خالد\n      فهد", "ناصر(راشد(علي),خالد(فهد))") }
    func testBullets() { check("ناصر\n- راشد\n-- علي\n-- سعد\n- خالد", "ناصر(راشد(علي,سعد),خالد)") }
    func testStarsAndDots() { check("ناصر\n* راشد\n** علي\n* خالد", "ناصر(راشد(علي),خالد)") }
    func testMixedBullets() { check("ناصر\n• راشد\n  ◦ علي\n  ◦ سعد\n• خالد", "ناصر(راشد(علي,سعد),خالد)") }
    func testNumbers() { check("ناصر\n1- راشد\n2- خالد\n3- سعد", "ناصر(راشد,خالد,سعد)") }
    func testArabicDigits() { check("ناصر\n١. راشد\n٢. خالد\n٣. سعد", "ناصر(راشد,خالد,سعد)") }
    func testNumberPaths() { check("1 ناصر\n1.1 راشد\n1.1.1 علي\n1.2 خالد", "ناصر(راشد(علي),خالد)") }
    func testNumbersThenLetters() { check("ناصر\n1) راشد\n  أ) علي\n  ب) سعد\n2) خالد", "ناصر(راشد(علي,سعد),خالد)") }
    func testNumbersRestart() { check("أبناء ناصر:\n1- راشد\n2- خالد\nأبناء راشد:\n1- علي\n2- سعد", "ناصر(راشد(علي,سعد),خالد)") }
    func testTurkishOutline() { check("Hamdi\n- Nasuh\n  - Raşit\n  - Halit\n- Osman", "Hamdi(Nasuh(Raşit,Halit),Osman)") }
    // MARK: sentences
    func testChildrenOf() { check("أبناء ناصر: راشد، خالد، سعد", "ناصر(راشد,خالد,سعد)") }
    func testChildrenOfWithAnd() { check("أبناء ناصر: راشد وخالد وسعد", "ناصر(راشد,خالد,سعد)") }
    func testHisChildren() { check("ناصر وأبناؤه: راشد وخالد", "ناصر(راشد,خالد)") }
    func testHisChildrenAre() { check("ناصر، أبناؤه: راشد، خالد", "ناصر(راشد,خالد)") }
    func testColonOnly() { check("ناصر: راشد، خالد\nراشد: علي، سعد", "ناصر(راشد(علي,سعد),خالد)") }
    func testLineage() { check("سعد بن راشد بن ناصر بن حمد", "حمد(ناصر(راشد(سعد)))") }
    func testManyLineages() { check("سعد بن راشد بن ناصر\nعلي بن راشد بن ناصر\nفهد بن خالد بن ناصر", "ناصر(راشد(سعد,علي),خالد(فهد))") }
    func testIbnAndWalad() { check("سعد ابن راشد ابن ناصر\nعلي ولد راشد", "ناصر(راشد(سعد,علي))") }
    func testDaughterWord() { check("نورة بنت راشد بن ناصر\nسعد بن راشد بن ناصر", "ناصر(راشد(نورة♀,سعد))") }
    func testDaughtersList() { check("أبناء ناصر: راشد، خالد\nبنات ناصر: نورة، سارة", "ناصر(راشد,خالد,نورة♀,سارة♀)") }
    func testHisDaughters() { check("ناصر\nأبناؤه: راشد، خالد\nبناته: نورة", "ناصر(راشد,خالد,نورة♀)") }
    func testTurkishChildren() { check("Nasuh'un çocukları: Raşit, Halit", "Nasuh(Raşit,Halit)") }
    func testTurkishChildrenCurly() { check("Nasuh’un çocukları: Raşit, Halit ve Sadık", "Nasuh(Raşit,Halit,Sadık)") }
    func testTurkishSonOf() { check("Ali oğlu Veli", "Ali(Veli)") }
    func testTurkishLongLineage() { check("Hamdi oğlu Nasuh oğlu Raşit", "Hamdi(Nasuh(Raşit))") }
    func testTurkishDaughter() { check("Nasuh kızı Zeynep\nNasuh oğlu Raşit", "Nasuh(Zeynep♀,Raşit)") }
    func testTurkishSonsAndDaughters() { check("Nasuh'un oğulları: Raşit, Halit\nNasuh'un kızları: Elif, Zeynep", "Nasuh(Raşit,Halit,Elif♀,Zeynep♀)") }
    func testEnglish() { check("children of Omar: Ali, Hasan and Yusuf", "Omar(Ali,Hasan,Yusuf)") }
    func testEnglishSonOf() { check("Ali son of Omar\nMaryam daughter of Omar", "Omar(Ali,Maryam♀)") }
    func testCommaBeforeFather() {
        check("Ali, son of Omar\nMaryam, daughter of Omar", "Omar(Ali,Maryam♀)"); check("Adam, son of Ali, son of Omar", "Omar(Ali(Adam))"); check("آدم، ابن عمر\nمريم، بنت عمر", "عمر(آدم,مريم♀)")
        check("children of Omar: Ali, Hasan, Yusuf", "Omar(Ali,Hasan,Yusuf)"); check("أبناء عمر: علي، حسن، يوسف", "عمر(علي,حسن,يوسف)")
        XCTAssertEqual(TextReader.withoutCommaBeforeFather("علي، بندر، بنيان"), "علي، بندر، بنيان"); XCTAssertEqual(TextReader.withoutCommaBeforeFather("Ali, Binyamin"), "Ali, Binyamin")
    }
    // MARK: marks of death, dates, notes
    func testDeathMarks() { check("ناصر رحمه الله\n- راشد الله يرحمه\n- خالد †\n- سعد (متوفى)\n- علي", "ناصر†(راشد†,خالد†,سعد†,علي)") }
    func testDeathBefore() { check("أبناء المرحوم ناصر: راشد، المرحوم خالد", "ناصر†(راشد,خالد†)") }
    func testTurkishDeath() { check("Merhum Nasuh\n- Raşit (rahmetli)\n- Halit", "Nasuh†(Raşit†,Halit)") }
    func testDeadDaughter() { check("أبناء ناصر: راشد، نورة رحمها الله", "ناصر(راشد,نورة♀†)") }
    func testDeathInList() { check("أبناء ناصر: راشد (رحمه الله)، خالد، سعد رحمه الله", "ناصر(راشد†,خالد,سعد†)") }
    func testDates() {
        let r = read("ناصر (1320 - 1390)\n- راشد (ولد 1350)\n- خالد، توفي 1410/3/12هـ")
        XCTAssertEqual(shape(r.family), "ناصر†(راشد,خالد†)")
        let n = r.family.root!; XCTAssertEqual(n.birth, LifeDate(.hijri, 1320)); XCTAssertEqual(n.death, LifeDate(.hijri, 1390))
        let k = r.family.children(of: n.id); XCTAssertEqual(k[0].birth, LifeDate(.hijri, 1350)); XCTAssertEqual(k[1].death, LifeDate(.hijri, 1410, 3, 12))
    }
    func testGregorianDates() { let r = read("Nasuh (1910-1985)\n- Raşit (d. 1940)"); XCTAssertEqual(shape(r.family), "Nasuh†(Raşit)"); XCTAssertEqual(r.family.root!.death, LifeDate(.gregorian, 1985)); XCTAssertEqual(r.family.children(of: r.family.rootID!)[0].birth, LifeDate(.gregorian, 1940)) }
    // MARK: spelling
    func testSpellingIsKept() { check("إبراهيم: أحمد، أسامة، يحيى، هدى", "إبراهيم(أحمد,أسامة,يحيى,هدى♀)") }
    func testVariantsAreOnePerson() { check("أبناء إبراهيم: أحمد، يحيى\nأبناء احمد: علي\nأبناء يحيي: سعد", "إبراهيم(أحمد(علي),يحيى(سعد))") }
    func testTatweelAndMarks() { check("أبنـــاء ناصـــر: رَاشِد، خـالد\nأبناء راشد: علي", "ناصر(رَاشِد(علي),خالد)".replacingOccurrences(of: "رَاشِد", with: read("رَاشِد").family.root!.name)) }
    func testDirectionMarks() { check("\u{200F}أبناء ناصر:\u{200F} راشد\u{200F}، \u{202B}خالد\u{202C}", "ناصر(راشد,خالد)") }
    func testAbdNames() { check("أبناء ناصر: عبد الله، عبد الرحمن، عبدالعزيز\nأبناء عبدالله: سعد", "ناصر(عبد الله(سعد),عبد الرحمن,عبدالعزيز)") }
    func testDoubleNames() { check("أبناء ناصر: محمد علي، سيف الدين، أبو بكر", "ناصر(محمد علي,سيف الدين,أبو بكر)") }
    func testNamesThatStartWithWaw() { check("أبناء ناصر: وليد، وائل ووليد الدين", "ناصر(وليد,وائل,وليد الدين)") }
    func testTurkishDoubleNames() { check("Nasuh'un çocukları: Mehmet Ali, Ayşe Nur, Hasan", "Nasuh(Mehmet Ali,Ayşe Nur♀,Hasan)") }
    func testTurkishCapitals() { check("NASUH'UN ÇOCUKLARI: İSMAİL, IŞIL\nİsmail'in çocukları: Can", "Nasuh(İsmail(Can),Işıl♀)") }
    // MARK: WhatsApp
    func testWhatsAppAndroid() { check("12/03/2024، 9:41 م - أبو سعد: أبناء ناصر: راشد، خالد\n12/03/2024، 9:42 م - أبو سعد: أبناء راشد: علي، سعد", "ناصر(راشد(علي,سعد),خالد)") }
    func testWhatsAppPhone() { check("[12.03.2024 21:41:07] Ayşe Teyze: Nasuh'un çocukları: Raşit, Halit\n[12.03.2024 21:42:11] Ayşe Teyze: Raşit'in çocukları: Ali", "Nasuh(Raşit(Ali),Halit)") }
    func testWhatsAppArabicDigits() { check("[١٢‏/٣‏/٢٠٢٤، ٩:٤١:٠٧ م] العم فهد: أبناء ناصر: راشد وخالد", "ناصر(راشد,خالد)") }
    func testWhatsAppMedia() { check("12/03/2024, 21:41 - Sami: <Media omitted>\n12/03/2024, 21:42 - Sami: Omar: Ali, Hasan", "Omar(Ali,Hasan)") }
    func testWhatsAppBold() { check("*أبناء ناصر*\n- راشد\n- خالد", "ناصر(راشد,خالد)") }
    func testGreetings() { check("السلام عليكم ورحمة الله وبركاته\nهذه أسماء العائلة:\nأبناء ناصر: راشد، خالد\nوجزاكم الله خير", "ناصر(راشد,خالد)") }
    func testTurkishGreetings() { check("Selamün aleyküm\nNasuh'un çocukları: Raşit, Halit\nAllah razı olsun", "Nasuh(Raşit,Halit)") }
    // MARK: headings
    func testHeadingThenList() { check("أبناء ناصر\nراشد\nخالد\n\nأبناء راشد\nعلي\nسعد", "ناصر(راشد(علي,سعد),خالد)") }
    func testTurkishHeading() { check("Nasuh'un çocukları:\nRaşit\nHalit\n\nRaşit'in çocukları:\nAli\nVeli", "Nasuh(Raşit(Ali,Veli),Halit)") }
    func testHeadingWithLineage() { check("أبناء ناصر: راشد، خالد\nأبناء راشد بن ناصر: ناصر، علي\nأبناء ناصر بن راشد: فهد", "ناصر(راشد(ناصر(فهد),علي),خالد)") }
    func testHeadingWithCount() { check("أبناء ناصر (3):\nراشد\nخالد\nسعد", "ناصر(راشد,خالد,سعد)") }
    // MARK: into a family
    func testIntoFamily() { check("أبناء راشد: علي، سعد", "ناصر(راشد(علي,سعد),خالد)", into: family("ناصر(راشد,خالد)")) }
    /// Names below the same father are not asked about: the page says that they are there already.
    func testKnownNamesAreNotDoubled() {
        let f = family("ناصر(راشد,خالد)"), t = "أبناء ناصر: راشد، خالد، سعد", r = read(t, into: f); XCTAssertEqual(shape(r.family), "ناصر(راشد,خالد,سعد)"); XCTAssertTrue(r.proposal.questions.isEmpty); XCTAssertEqual(r.proposal.known, ["راشد", "خالد"])
        let g = family("ناصر(راشد,خالد,علي,فهد,بدر,سالم,ماجد)"); let k = read("أبناء ناصر: راشد، خالد، علي، فهد، بدر، سالم، ماجد، تركي", into: g); XCTAssertEqual(shape(k.family), "ناصر(راشد,خالد,علي,فهد,بدر,سالم,ماجد,تركي)"); XCTAssertEqual(k.proposal.known.count, 7)
        let late = read("أبناء ناصر: راشد (متوفى)", into: f).family; XCTAssertEqual(shape(late), "ناصر(راشد†,خالد)")
    }
    /// The list has the name twice and the tree once: only the second one is a question.
    func testKnownNameTwiceInTheList() {
        let f = family("ناصر(راشد)"), t = "أبناء ناصر: راشد، راشد", r = read(t, into: f); XCTAssertEqual(r.proposal.questions.map(\.kind), [.samePerson]); let q = r.proposal.questions[0].id
        check(t, "ناصر(راشد)", into: f, answer: [(q, .same)]); check(t, "ناصر(راشد,راشد)", into: f, answer: [(q, .different)])
    }
    func testLineageFindsItsPlace() { check("فهد بن علي بن راشد بن ناصر", "ناصر(راشد(علي(فهد)),خالد(علي))", into: family("ناصر(راشد(علي),خالد(علي))")) }
    func testDeathIsAdded() { let r = read("ناصر رحمه الله: راشد رحمه الله، سعد\nراشد: علي", into: family("ناصر(راشد,خالد)")); XCTAssertEqual(shape(r.family), "ناصر†(راشد†(علي),خالد,سعد)"); XCTAssertEqual(r.proposal.updates.count, 2) }
    func testChildrenOfChosenPerson() { let r = read("علي، سعد، نورة", into: family("ناصر(راشد,خالد)"), childrenOf: 1); XCTAssertEqual(shape(r.family), "ناصر(راشد(علي,سعد,نورة♀),خالد)") }
    func testListForChosenPerson() { let r = read("1- علي\n2- سعد", into: family("ناصر(راشد,خالد)"), childrenOf: 2); XCTAssertEqual(shape(r.family), "ناصر(راشد,خالد(علي,سعد))") }
    // MARK: questions
    func testTwoFathersWithTheSameName() throws {
        let f = family("ناصر(راشد(علي),خالد(علي))")
        let r = read("أبناء علي: فهد، سعد", into: f)
        XCTAssertEqual(r.proposal.questions.count, 1); let q = try XCTUnwrap(r.proposal.questions.first); XCTAssertEqual(q.kind, .whichPerson)
        XCTAssertEqual(shape(r.family), shape(f)); XCTAssertEqual(r.family.pending.filter { !$0.isReference }.count, 2)
        XCTAssertEqual(q.choices.filter { if case .person = $0.answer { return true }; return false }.count, 2)
        let s = read("أبناء علي: فهد، سعد", into: f, answer: [(q.id, .person(4))])
        XCTAssertEqual(shape(s.family), "ناصر(راشد(علي),خالد(علي(فهد,سعد)))"); XCTAssertTrue(s.proposal.questions.isEmpty)
        XCTAssertTrue(q.text(.ar).contains("علي")); XCTAssertTrue(q.text(.tr).contains("hangisi"))
    }
    func testAnswerLater() throws {
        let f = family("ناصر(راشد(علي),خالد(علي))"), r = read("أبناء علي: فهد، سعد", into: f)
        var p = ImportProposal(pendingOf: r.family); let q = try XCTUnwrap(p.questions.first); p.answer(q.id, .person(2)); var e = FamilyEditor(p.family); try p.apply(to: &e)
        XCTAssertEqual(shape(e.family), "ناصر(راشد(علي(فهد,سعد)),خالد(علي))"); XCTAssertTrue(e.family.pending.isEmpty)
        // the app applies the answers to the family that still holds the open names: they must not stay open
        e = FamilyEditor(r.family); try p.apply(to: &e); XCTAssertEqual(shape(e.family), "ناصر(راشد(علي(فهد,سعد)),خالد(علي))"); XCTAssertTrue(e.family.pending.isEmpty)
        // without an answer nothing is lost and nothing is doubled
        let open = ImportProposal(pendingOf: r.family); e = FamilyEditor(r.family); try open.apply(to: &e); XCTAssertEqual(e.family.pending.map(\.name).sorted(), r.family.pending.map(\.name).sorted())
    }
    func testUnknownFather() throws {
        let f = family("ناصر(راشد,خالد)"), r = read("أبناء جابر: فهد، سعد", into: f)
        let q = try XCTUnwrap(r.proposal.questions.first); XCTAssertEqual(q.kind, .fatherMissing); XCTAssertEqual(shape(r.family), shape(f))
        let s = read("أبناء جابر: فهد، سعد", into: f, answer: [(q.id, .childOf(1))]); XCTAssertEqual(shape(s.family), "ناصر(راشد(جابر(فهد,سعد)),خالد)")
        let o = read("أبناء جابر: فهد، سعد", into: f, answer: [(q.id, .leaveOut)]); XCTAssertEqual(shape(o.family), shape(f)); XCTAssertTrue(o.family.pending.isEmpty)
    }
    func testAnswerCanBeTakenBack() throws {
        var p = ImportProposal(text: "أبناء علي: فهد", into: family("ناصر(راشد(علي),خالد(علي))")); let q = try XCTUnwrap(p.questions.first)
        p.answer(q.id, .person(2)); XCTAssertEqual(p.additions.count, 1); p.withdraw(q.id); XCTAssertEqual(p.additions.count, 0); XCTAssertEqual(p.questions.count, 1)
    }
    func testSpacedNamesAreAsked() throws {
        let t = "سعد راشد ناصر\nعلي راشد ناصر"
        let r = read(t); let q = try XCTUnwrap(r.proposal.questions.first); XCTAssertEqual(q.kind, .howToRead); XCTAssertTrue(r.family.isEmpty)
        XCTAssertEqual(r.family.pending.filter { !$0.isReference }.count, 2)          // nothing gets lost
        XCTAssertEqual(shape(read(t, answer: [("read", .reading(.lineage))]).family), "ناصر(راشد(سعد,علي))")
    }
    func testSpacedAsBrothers() { check("أبناء ناصر\nراشد خالد سعد", "ناصر(راشد,خالد,سعد)", answer: [("read", .reading(.siblings))]) }
    func testFoundersFather() throws {
        let f = family("ناصر(راشد)"), r = read("ناصر بن حمد بن راشد", into: f)
        // the names above the oldest ancestor belong on his plate or become a new root; never a second tree
        XCTAssertEqual(r.family.allPeople.count, r.family.count); XCTAssertTrue(shape(r.family).contains("ناصر(راشد)"))
    }
    // MARK: skipped lines, limits
    func testWivesAreSkipped() { let r = read("ناصر\n- راشد\nزوجته: منيرة\n- خالد"); XCTAssertFalse(shape(r.family).contains("منيرة")); XCTAssertTrue(r.proposal.skipped.contains { $0.reason == .wife }) }
    func testWrongLinesAreReported() { let r = read("أبناء ناصر: راشد، خالد\n+966 50 123 4567\nhttps://example.com/x"); XCTAssertEqual(shape(r.family), "ناصر(راشد,خالد)"); XCTAssertEqual(r.proposal.skipped.count, 2) }
    func testEmpty() { for t in ["", "   \n\n ", "123\n456", "....", "👍👍👍"] { let r = read(t); XCTAssertTrue(r.family.isEmpty, t); XCTAssertTrue(r.proposal.additions.isEmpty) } }
    func testEmoji() { check("أبناء ناصر 🌴: راشد 🌹، خالد ❤️", "ناصر(راشد,خالد)") }
    func testWindowsLines() { check("ناصر\r\n- راشد\r\n- خالد\r\n", "ناصر(راشد,خالد)") }
    func testRandomTextNeverFails() {
        let bits = ["ناصر", "بن", "أبناء", ":", "،", "\n", "  ", "- ", "1.", "Ali", "oğlu", "'un çocukları", "رحمه الله", "(", ")", "†", "1390", "بنت", "و", "*", "\t", "\u{200F}", "<", "[1/2/2024, 9:41] x: ", "children of", "🌴", "1.2.3 "]
        var s: UInt64 = 11; func n(_ k: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(k)) }
        for _ in 0..<1500 { let t = (0..<(2 + n(30))).map { _ in bits[n(bits.count)] }.joined(separator: n(2) == 0 ? " " : ""); let r = read(t, into: n(2) == 0 ? family("ناصر(راشد(علي),خالد(علي))") : nil); XCTAssertEqual(r.family.allPeople.count, r.family.count, t) }
    }
    func testSummary() { let p = ImportProposal(text: "أبناء ناصر: راشد، خالد", into: empty()); XCTAssertTrue(p.summary(.ar).contains("3")); XCTAssertTrue(p.summary(.tr).contains("3 ismi")); XCTAssertEqual(p.understood, p.total) }
    func testUndoOfAnImport() throws { var e = FamilyEditor(family("ناصر(راشد)")); let p = ImportProposal(text: "أبناء راشد: علي، سعد", into: e.family); try p.apply(to: &e); XCTAssertEqual(e.family.count, 4); e.undo(); XCTAssertEqual(shape(e.family), "ناصر(راشد)"); e.redo(); XCTAssertEqual(e.family.count, 4) }
}
