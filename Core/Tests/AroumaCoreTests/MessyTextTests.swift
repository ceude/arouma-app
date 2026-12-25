import XCTest
@testable import AroumaCore

/// Messages the way families really write them.
final class MessyTextTests: XCTestCase {
    func check(_ text: String, _ wanted: String, into f: Family? = nil, answer: [(String, ImportAnswer)] = [], questions: Int = 0, skipped: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let r = read(text, into: f, answer: answer, file: file, line: line), p = r.proposal
        XCTAssertEqual(shape(r.family), wanted, file: file, line: line)
        XCTAssertEqual(p.questions.count, questions, "\(p.questions.map { $0.text(.ar) + $0.names.joined(separator: ",") })", file: file, line: line)
        XCTAssertEqual(p.skipped.count, skipped, "\(p.skipped.map(\.text))", file: file, line: line)
    }

    // MARK: whole messages
    func testGrandfathersMessage() {
        let t = """
        12/03/2024, 9:41 م - أبو فهد: السلام عليكم يا جماعة
        12/03/2024, 9:42 م - أبو فهد: هذي أسماء عيال عمي سالم
        12/03/2024, 9:42 م - أبو فهد: عبدالله
        خليفة
        مطر
        12/03/2024, 9:45 م - أم خالد: وعبدالله عنده: سالم، حمدان، راشد، ميثا
        12/03/2024, 9:46 م - أم خالد: <تم استبعاد الوسائط>
        12/03/2024, 9:47 م - أم خالد: خليفة له ولد واحد اسمه سيف
        12/03/2024, 9:48 م - +971 50 123 4567: ومطر ما تزوج
        """
        check(t, "سالم(عبدالله(سالم,حمدان,راشد,ميثا♀),خليفة(سيف),مطر)", skipped: 1)
        XCTAssertEqual(read(t).family.allPeople.first { $0.name == "مطر" }?.note, "ما تزوج")
    }
    func testTurkishGroupChat() {
        check("""
        [12.03.2024 21:42:10] Ayşe Teyze: Babamın adı Hüseyin, 5 kardeştiler
        [12.03.2024 21:43:10] Ayşe Teyze: Hüseyin'in çocukları: Mehmet, Ayşe, Fatma, Zeki
        [12.03.2024 21:44:10] Ayşe Teyze: Mehmet’in 3 oğlu 1 kızı var: Hüseyin, Murat, Serkan, Elif
        [12.03.2024 21:44:50] Ayşe Teyze: Fatmanın çocukları Emre ile Deniz
        [12.03.2024 21:45:10] Ayşe Teyze: Zeki bekar
        """, "Hüseyin(Mehmet(Hüseyin,Murat,Serkan,Elif♀),Ayşe♀,Fatma♀(Emre,Deniz),Zeki)")
    }
    func testGrandfatherWithForefathers() {
        // منصور بن سعيد is the founder and one of his grandsons as well: this one question stays
        check("""
        الجد: منصور بن سعيد بن مبارك
        أبناؤه:
        سعيد
        مبارك

        أبناء سعيد بن منصور:
        1. منصور
        2. ناصر
        أبناء مبارك:
        - يوسف
        أبناء منصور بن سعيد: وليد
        """, "مبارك(سعيد(منصور(سعيد(منصور,ناصر),مبارك(يوسف))))", questions: 1)
    }
    func testTwoWives() throws {
        let t = """
        بسم الله الرحمن الرحيم
        ذرية ناصر بن سعد

        ناصر رحمه الله تزوج من نورة وأنجبت له:
        سعد
        محمد
        وتزوج من سارة وأنجبت له:
        خالد

        أبناء سعد بن ناصر
        ١. ناصر بن سعد
        ٢. فهد بن سعد
        أبناء محمد بن ناصر
        ١. سعد بن محمد
        ٢. ناصر بن محمد
        أبناء ناصر بن محمد
        ١. محمد
        """
        let r = read(t); XCTAssertTrue(shape(r.family).contains("ناصر†(سعد(ناصر,فهد),محمد(سعد,ناصر(محمد)),خالد)"), shape(r.family)); XCTAssertEqual(r.proposal.questions.count, 0)
        XCTAssertEqual(r.family.allPeople.first { $0.name == "خالد" }?.mother, "سارة")
        XCTAssertFalse(r.family.allPeople.contains { $0.name.contains("تزوج") || $0.name == "نورة" })
    }
    func testNumberedBrothersWithTitles() {
        check("""
        *عيال العم صالح:*
        ١/ د/ عبدالرحمن
        ٢/ م/ ابراهيم
        ٣/ أ/ علي
        *عيال د/ عبدالرحمن:*
        فهد - محمد - نورة
        *عيال ابراهيم:* خالد + سعود + لطيفة (الله يرحمها)
        علي ما عنده عيال
        """, "صالح(عبدالرحمن(فهد,محمد,نورة♀),ابراهيم(خالد,سعود,لطيفة♀†),علي)")
    }
    func testEnglishStory() {
        check("My grandfather Ibrahim had 3 sons: Yusuf, Khalid and Omar.\nYusuf's children: Ibrahim, Sara, Mariam\nKhalid's sons: Ali & Hasan\nOmar has no children", "Ibrahim(Yusuf(Ibrahim,Sara♀,Mariam♀),Khalid(Ali,Hasan),Omar)")
    }
    func testTurkishListWithLabels() throws {
        let t = "Dedemiz: Hacı Mustafa (1890-1965)\nOğulları: Ahmet, Hüseyin, Ömer\nKızları: Emine, Hatice\nAhmet: Mehmet, Fatma\nHüseyin: çocuksuz\nÖmer => Ali, Veli"
        check(t, "Hacı Mustafa†(Ahmet(Mehmet,Fatma♀),Hüseyin,Ömer(Ali,Veli),Emine♀,Hatice♀)")
    }

    func testGulfMessage() {
        let t = """
        عائلة الفارس
        الجد: ناصر بن حمد بن راشد
        أبناؤه: راشد، حمد، سعد
        أبناء راشد: ناصر، علي
        أبناء حمد: راشد، فهد
        أبناء سعد: ناصر، نورة
        أبناء ناصر بن راشد: راشد، حمد
        """
        let wanted = "راشد(حمد(ناصر(راشد(ناصر(راشد,حمد),علي),حمد(راشد,فهد),سعد(ناصر,نورة♀))))"
        check(t, wanted, skipped: 1)
        // now three men are called ناصر: the only thing nobody can know
        let r = read(t + "\nأبناء ناصر: تركي"); XCTAssertEqual(shape(r.family), wanted); XCTAssertEqual(r.proposal.questions.map(\.names), [["تركي"]]); XCTAssertEqual(r.proposal.questions[0].choices.count, 3)
    }
    func testDecoratedWhatsAppList() {
        check("""
        *شجرة عائلة الكعبي*
        🔹 الجد المؤسس: خلفان بن سيف (رحمه الله)
        🔹 أولاده 4 : سيف - حميد - عبيد - سالم
        ➖➖➖➖➖
        1️⃣ سيف بن خلفان
        أولاده: خلفان، محمد، علي
        بناته: موزة، عفراء
        2️⃣ حميد بن خلفان
        أولاده: راشد
        3️⃣ عبيد بن خلفان ( لم يتزوج )
        4️⃣ سالم بن خلفان
        أولاده: خلفان ، سعيد
        """, "سيف(خلفان†(سيف(خلفان,محمد,علي,موزة♀,عفراء♀),حميد(راشد),عبيد,سالم(خلفان,سعيد)))", skipped: 1)
    }
    func testLetteredList() {
        check("""
        بسم الله الرحمن الرحيم

        نسب أسرة آل حمدان من قبيلة بني ياس

        الجد: حمدان بن راشد بن سعيد (١٣٠٠هـ - ١٣٧٥هـ)، له أربعة أبناء هم:
        أ- راشد (توفي عام ١٤٠٠هـ) وله:
           ١- حمدان
           ٢- سعيد
           ٣- فاطمة (متزوجة من سالم)
        ب- سعيد وله من الأولاد ثلاثة: محمد - علي - حمدان
        ج- محمد لم يعقب
        د- عبد الرحمن، وله ابن واحد هو أحمد

        والله ولي التوفيق
        """, "سعيد(راشد(حمدان†(راشد†(حمدان,سعيد,فاطمة♀),سعيد(محمد,علي,حمدان),محمد,عبد الرحمن(أحمد))))", skipped: 2)
    }
    func testStickyNumbers() {
        check("أولاد سعيد بن علي رحمه الله تعالى وأسكنه فسيح جناته\n١)محمد٢)أحمد٣)خليفة\nمحمد (أبو سعيد) أولاده سعيد وعلي وزايد\nاحمد اولاده : ١-منصور ٢-سيف\nخليفه: لم يرزق بأبناء", "علي(سعيد†(محمد(سعيد,علي,زايد),أحمد(منصور,سيف),خليفة))")
    }
    func testTurkishStory() {
        check("""
        Aile ağacımız
        Büyük dedemiz Hamdi (v. 1920) Trabzon'dan gelmiş.
        3 oğlu olmuş: Nasuh, Osman, Rıza
        Nasuh dedenin çocukları: Raşit, Halit, Sadık, Zehra
        Raşit amcanın çocukları Ali Kemal, Fatih, Nur
        Osman'ın tek oğlu Yaşar
        Rıza çocukken ölmüş
        Halit -> Can -> Efe
        """, "Hamdi†(Nasuh(Raşit(Ali Kemal,Fatih,Nur),Halit(Can(Efe)),Sadık,Zehra♀),Osman(Yaşar),Rıza†)", skipped: 1)
    }
    func testTurkishSpokenList() {
        check("""
        Büyükdedem Ahmet Yılmaz 1870 doğumlu
        Çocukları: Mehmet (1900), Ayşe (1903), Hasan (1910)
        Mehmet'ten olanlar: Ahmet, Zeynep
        Hasan'dan olanlar: Mustafa, Ali
        Mustafa'nın eşi Hatice, çocukları Eren ve Derya
        Ali 2 çocuk: Kerem, Defne
        """, "Ahmet Yılmaz(Mehmet(Ahmet,Zeynep♀),Ayşe♀,Hasan(Mustafa(Eren,Derya),Ali(Kerem,Defne♀)))", skipped: 1)
    }
    func testGenealogySigns() {
        check("Çınar ailesi\nHamdi Çınar (1880–1951) & Emine\n 1. Nasuh (1905–1980) ∞ Hatice\n   1.1. Raşit, d. 1930, ö. 2004\n   1.2. Halit, d. 1935\n 2. Osman\n   2.1. Yaşar (doktor)\n   2.2. Gülsüm, evli", "Hamdi Çınar†(Nasuh†(Raşit†,Halit),Osman(Yaşar,Gülsüm♀))", skipped: 3)
    }
    func testEnglishList() {
        check("Sons of Abdullah bin Rashid Al Maktoum: Rashid, Hamdan & Saeed\nDaughters of Abdullah: Maryam, Latifa\nHamdan has 2 sons: Abdullah and Majid\nSheikha is the daughter of Saeed\nKhalifa son of Rashid: Omar", "Rashid Al Maktoum(Abdullah(Rashid(Khalifa(Omar)),Hamdan(Abdullah,Majid),Saeed(Sheikha♀),Maryam♀,Latifa♀))")
    }

    // MARK: single forms
    func testTreeSigns() { check("حمد\n|__ ناصر\n|   |__ راشد\n|   |__ سعد\n|__ علي\n    |__ خالد", "حمد(ناصر(راشد,سعد),علي(خالد))") }
    func testDaughtersLabelInALine() { check("صالح وله من الأبناء: فهد، محمد، ومن البنات: نورة", "صالح(فهد,محمد,نورة♀)") }
    func testForgottenName() { check("أبناء صالح: فهد، محمد\nنسيت محمد الله يحفظه، عياله: سعد، علي", "صالح(فهد,محمد(سعد,علي))") }
    func testFounderWithoutColon() { check("الجد سعيد\nابناءه : راشد - محمد\nبناته : مريم", "سعيد(راشد,محمد,مريم♀)") }
    func testFounderLabels() { for l in ["الجد", "الجد الأكبر", "المؤسس", "جدنا"] { check("\(l): ناصر\nأبناؤه: راشد، خالد", "ناصر(راشد,خالد)") } }
    func testTurkishFounderLabels() { for l in ["Dede", "Büyük dede", "Kurucu", "Dedemiz"] { check("\(l): Nasuh\nÇocukları: Raşit, Halit", "Nasuh(Raşit,Halit)") } }
    func testMyGrandfathersName() { check("جدي اسمه صالح\nأبناء صالح: فهد، محمد", "صالح(فهد,محمد)"); check("Dedemin adı Osman\nOsman'ın çocukları: Can, Cem", "Osman(Can,Cem)") }
    func testHeadingWithTrailingWords() { check("وأولاد الشيخ أحمد بن علي هم:\nالدكتور محمد\nالمهندس/ خالد", "علي(الشيخ أحمد(الدكتور محمد,المهندس خالد))") }
    func testNoChildren() {
        check("أبناء ناصر: راشد، خالد\nأولاد خالد لا يوجد", "ناصر(راشد,خالد)")
        check("Nasuh'un çocukları: Raşit, Kemal\nKemal'in çocuğu yok", "Nasuh(Raşit,Kemal)")
        check("أبناء ناصر: راشد، خالد\nوأما خالد فلم يعقب", "ناصر(راشد,خالد)")
        check("أبناء ناصر: راشد، سلطان\n\nراشد :\nسعد . علي\n\nسلطان توفي ولم يعقب", "ناصر(راشد(سعد,علي),سلطان†)")
    }
    func testNoChildrenOfANewSon() { check("أبناء ناصر:\nراشد\nخالد ما عنده عيال\nسعد", "ناصر(راشد,خالد,سعد)") }
    func testKunyaIsANote() {
        let r = read("أبناء صالح: فهد، حصة أم خالد، يوسف أبو علي"); XCTAssertEqual(shape(r.family), "صالح(فهد,حصة♀,يوسف)")
        XCTAssertEqual(r.family.allPeople.first { $0.name == "حصة" }?.note, "أم خالد")
        XCTAssertEqual(shape(read("أبناء صالح: أبو بكر، علي").family), "صالح(أبو بكر,علي)")
    }
    func testTurkishWithoutApostrophe() { check("Recebin çocukları: Kemal, Nuri\nKemal'in 2 kızı var: Suna ve Oya\nNurinin oğlu Cem", "Recep(Kemal(Suna♀,Oya♀),Nuri(Cem))") }
    func testNamesThatLookLikeWords() { check("Ata: Can, Cem\nCan: Efe, Ege", "Ata(Can(Efe,Ege),Cem)"); check("Yasin çocukları: Metin, Selin", "Yasin(Metin,Selin♀)") }
    func testSurnames() { check("Nasuh Çınar\n  Raşit Çınar (1940)\n    Ali Çınar\n    Elif Çınar Yılmaz\n  Halit Çınar - vefat 1999\n    Can", "Nasuh Çınar(Raşit Çınar(Ali Çınar,Elif Çınar Yılmaz♀),Halit Çınar†(Can))") }
    func testGenerations() {
        check("الجيل الأول: حمد\nالجيل الثاني:\nراشد بن حمد\nسالم بن حمد\nالجيل الثالث:\nعلي بن راشد\nحمد بن سالم", "حمد(راشد(علي),سالم(حمد))")
    }
    func testGenerationAsksForNamesakes() { check("الجيل الأول: حمد\nالجيل الثاني:\nراشد بن حمد\nسالم بن حمد\nالجيل الثالث:\nحمد بن راشد\nحمد بن سالم\nالجيل الرابع:\nفهد بن حمد", "حمد(راشد(حمد),سالم(حمد))", questions: 1) }

    func testSonOfAtTheEnd() { check("Osman'ın çocukları: Kemal, Ayşe\nKaan, Kemal'in oğlu\nNaz Kemal'in kızıdır", "Osman(Kemal(Kaan,Naz♀),Ayşe♀)") }
    func testLabelsBelowEveryName() { check("أبناء ناصر:\nراشد\nأولاده: علي، سعد\nالبنات: نورة\nخالد\nأولاده: فهد\nالبنات: هيا", "ناصر(راشد(علي,سعد,نورة♀),خالد(فهد,هيا♀))") }

    // MARK: never on the wrong branch
    func testDaughtersAtTheEnd() throws {
        let r = read("أولاد سعيد:\n- محمد\n- أحمد\nمحمد أولاده: زايد\nأحمد أولاده: سيف\nالبنات: موزة"), q = try XCTUnwrap(r.proposal.questions.first)
        XCTAssertEqual(q.names, ["موزة"]); XCTAssertEqual(q.choices.map { $0.title[.ar] }, ["أحمد بن سعيد", "سعيد"])
    }
    func testMyChildren() throws {
        let t = "حياك الله أخوي، هذي عيالي: سالم ومحمد ونورة\nوسالم عنده ولد اسمه زايد وبنت اسمها ميرة", r = read(t), q = try XCTUnwrap(r.proposal.questions.first)
        XCTAssertEqual(q.names, ["سالم", "محمد", "نورة"]); XCTAssertEqual(shape(read(t, answer: [(q.id, .childOfNew("خالد"))]).family), "خالد(سالم(زايد,ميرة♀),محمد,نورة♀)")
        XCTAssertEqual(shape(read(t, into: family("ناصر(خالد)"), childrenOf: 1).family), "ناصر(خالد(سالم(زايد,ميرة♀),محمد,نورة♀))")
    }
    func testNamesakeOfTheHeadingIsAsked() { check("Hacı Osman'ın çocukları: Mehmet Ali\nMehmet Ali'nin çocukları: Osman\nOsman'ın oğlu Kaan", "Hacı Osman(Mehmet Ali(Osman))", questions: 1) }
    func testLastSonOrFather() throws {
        let t = "أبناء ناصر:\nراشد\nخالد\nوعنده بنتين موزة وشيخة", r = read(t), q = try XCTUnwrap(r.proposal.questions.first)
        XCTAssertEqual(q.choices.map { $0.title[.ar] }, ["خالد بن ناصر", "ناصر"]); XCTAssertFalse(q.allowsNewFather); XCTAssertEqual(shape(r.family), "ناصر(راشد,خالد)")
        XCTAssertEqual(shape(read(t, answer: [(q.id, q.choices[0].answer)]).family), "ناصر(راشد,خالد(موزة♀,شيخة♀))")
        XCTAssertEqual(shape(read(t, answer: [(q.id, q.choices[1].answer)]).family), "ناصر(راشد,خالد,موزة♀,شيخة♀)")
        // the family keeps the open names, the question comes back
        XCTAssertEqual(ImportProposal(pendingOf: r.family).questions.count, 1)
    }
    func testBrothersWithoutAFather() throws {
        let t = "١- عبدالرحمن وله: فهد ومحمد\n٢- سليمان وله ولدان: خالد وعبدالله\n٣- حصة", p = ImportProposal(text: t, into: empty()), q = try XCTUnwrap(p.questions.first)
        XCTAssertEqual(p.questions.count, 1); XCTAssertEqual(q.names, ["عبدالرحمن", "سليمان", "حصة"]); XCTAssertTrue(q.allowsNewFather)
        XCTAssertEqual(shape(read(t, answer: [(q.id, .childOfNew("صالح"))]).family), "صالح(عبدالرحمن(فهد,محمد),سليمان(خالد,عبدالله),حصة♀)")
        // in a tree with a founder he is offered at once
        let f = family("صالح"), k = try XCTUnwrap(ImportProposal(text: t, into: f).questions.first)
        XCTAssertEqual(k.choices.first?.answer, .childOf(0)); XCTAssertEqual(shape(read(t, into: f, answer: [(k.id, .childOf(0))]).family), "صالح(عبدالرحمن(فهد,محمد),سليمان(خالد,عبدالله),حصة♀)")
    }
    func testFatherFromTheSameImport() throws {
        let t = "ناصر\n- راشد\n- خالد\nأبناء سعد: فهد", p = ImportProposal(text: t, into: empty()), q = try XCTUnwrap(p.questions.first)
        XCTAssertEqual(q.sharedName, "سعد"); XCTAssertEqual(q.choices.map(\.answer), [.childOfEntry(0), .oldest])
        let hit = try XCTUnwrap(p.search("خالد", for: q, .ar).first); XCTAssertEqual(hit.title.ar, "خالد بن ناصر")
        XCTAssertEqual(shape(read(t, answer: [(q.id, hit.answer)]).family), "ناصر(راشد,خالد(سعد(فهد)))")
    }
    /// «خالد بن سعد بن أحمد» fits two men. Then nothing may be decided about this سعد and this أحمد either.
    func testUnknownManHasUnknownFathers() throws {
        let f = family("أحمد(أحمد(سعد(فهد)),سعد(خالد))")
        let r = read("أبناء سعد بن أحمد بن أحمد: خالد، علي\nأبناء خالد بن سعد بن أحمد: ناصر", into: f), q = try XCTUnwrap(r.proposal.questions.first)
        XCTAssertEqual(shape(r.family), "أحمد(أحمد(سعد(فهد,خالد,علي)),سعد(خالد))"); XCTAssertEqual(q.names, ["ناصر"])
        XCTAssertEqual(Set(q.choices.map { $0.title[.ar] }).count, 2, "\(q.choices.map { $0.title[.ar] })")
    }
    /// The same heading twice can mean two men. One answer for both must not be the only way.
    func testSameHeadingForTwoMen() throws {
        let f = family("سعد(سعد(أحمد(أحمد)),أحمد(أحمد))"), t = "أبناء أحمد بن أحمد بن سعد: علي\nأبناء أحمد بن أحمد بن سعد: محمد"
        let p = ImportProposal(text: t, into: f), q = try XCTUnwrap(p.questions.first)
        XCTAssertEqual(q.names, ["علي", "محمد"]); XCTAssertEqual(q.choices.last?.answer, .separate)
        var s = p; s.answer(q.id, .separate); XCTAssertEqual(s.questions.map(\.names), [["علي"], ["محمد"]])
        let men = f.allPeople.filter { $0.name == "أحمد" && f.father(of: $0.id)?.name == "أحمد" }.map(\.id); XCTAssertEqual(men.count, 2)
        s.answer(s.questions[0].id, .person(men[0])); XCTAssertEqual(s.questions.map(\.names), [["محمد"]]); s.answer(s.questions[0].id, .person(men[1]))
        var e = FamilyEditor(f); try s.apply(to: &e)
        for (m, n) in zip(men, ["علي", "محمد"]) { XCTAssertEqual(e.family.childIDs(of: m).map { e.family[$0]!.name }, [n]) }
        // names under one heading are brothers: no such choice
        let list = try XCTUnwrap(ImportProposal(text: "أبناء أحمد بن أحمد بن سعد:\n- علي\n- محمد", into: f).questions.first); XCTAssertEqual(list.names.count, 2); XCTAssertFalse(list.choices.contains { $0.answer == .separate })
        let one = try XCTUnwrap(ImportProposal(text: "أبناء أحمد بن أحمد بن سعد: علي، محمد", into: f).questions.first); XCTAssertFalse(one.choices.contains { $0.answer == .separate })
    }
    /// Cousins often give their sons the same names. Known sons prove nothing as long as the other man's sons are not known.
    func testCommonSonsWithANewName() throws {
        let t = "أبناء خالد بن علي: ناصر، محمد، سعد، خالد"
        let r = read(t, into: family("علي(علي(خالد),خالد(خالد,ناصر,محمد))")); XCTAssertEqual(r.proposal.questions.count, 1); XCTAssertFalse(shape(r.family).contains("سعد"))
        // the sons of the other one are known, and they are not these
        let k = read(t, into: family("علي(علي(خالد(فهد)),خالد(خالد,ناصر,محمد))")); XCTAssertTrue(k.proposal.questions.allSatisfy { $0.kind == .samePerson }, "\(k.proposal.questions.map(\.kind))"); XCTAssertEqual(shape(k.family), "علي(علي(خالد(فهد)),خالد(خالد,ناصر,محمد,سعد))")
    }
    /// An answer holds for the names in the question. ناصر, who is a forefather of the chosen father, was not in it.
    func testAnswerOnlyForTheNamesInTheQuestion() throws {
        let rows = [["الاسم", "اسم الأب"], ["أحمد", ""], ["ناصر", "أحمد"], ["أحمد", "ناصر"], ["خالد", "أحمد"], ["محمد", "أحمد"]]
        var p = ImportProposal(table: Table(rows: rows), into: empty()), n = 0
        while let q = p.questions.first, n < 9 {
            n += 1; let own = Set(q.names); XCTAssertFalse(own.contains("ناصر") && own.count > 1, "\(q.names)")
            let inner = q.choices.first { $0.title[.ar].hasPrefix("أحمد بن ناصر") }?.answer
            p.answer(q.id, own.contains("ناصر") ? .oldest : try XCTUnwrap(inner))
        }
        var e = FamilyEditor(empty()); try p.apply(to: &e); XCTAssertEqual(shape(e.family), "أحمد(ناصر(أحمد(خالد,محمد)))")
    }
    /// Two rows «محمد | محمد»: brothers, or father and son.
    func testNameAndFatherAlikeTwice() {
        let p = ImportProposal(table: Table(rows: [["الاسم", "اسم الأب"], ["محمد", ""], ["محمد", "محمد"], ["محمد", "محمد"]]), into: empty())
        XCTAssertEqual(p.questions.filter { $0.kind == .whichPerson }.map { $0.choices.count }, [2, 2]); XCTAssertEqual(p.additions.count, 0)
    }
    func testNewFatherInAFullTreeNeedsAPlace() throws {
        let t = "- فهد\n- محمد", f = family("ناصر(راشد)"), q = try XCTUnwrap(ImportProposal(text: t, into: f).questions.first)
        var p = ImportProposal(text: t, into: f); p.answer(q.id, .childOfNew("علي")); let q2 = try XCTUnwrap(p.questions.first)
        XCTAssertEqual(q2.names, ["فهد", "محمد"]); XCTAssertEqual(q2.sharedName, "علي"); p.answer(q2.id, .childOf(1))
        var e = FamilyEditor(f); try p.apply(to: &e); XCTAssertEqual(shape(e.family), "ناصر(راشد(علي(فهد,محمد)))")
    }

    // MARK: the strict rule
    struct Dice { var seed: UInt64; mutating func next(_ k: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % UInt64(k)) } }
    /// A family with only seven different names.
    func namesakes(_ d: inout Dice) -> Family {
        let men = ["محمد", "أحمد", "علي", "سعد", "ناصر", "خالد", "راشد"]
        var list = [Person(id: 0, name: men[d.next(men.count)])], i = 0; let n = 8 + d.next(30)
        while list.count < n, i < list.count {
            var free = men
            for j in 0..<(d.next(5) + (i == 0 ? 1 : 0)) where list.count < n { let m = free.remove(at: d.next(free.count)); list.append(Person(id: list.count, name: m, father: i, order: j)) }
            i += 1
        }
        var f = Family(title: "", founder: list[0].name, language: .ar); f.rootID = 0; f.load(list); f.founder = list[0].name; return f
    }
    /// Every lineage of the result exists in the original, not more often than there, and nobody got lost.
    func compare(_ f: Family, _ r: Read, _ what: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        func paths(_ g: Family) -> [String: Int] { Dictionary(g.allPeople.map { p in ([p] + g.ancestors(of: p.id)).map(\.name).joined(separator: "<") }.map { ($0, 1) }, uniquingKeysWith: +) }
        let real = paths(f)
        for (k, c) in paths(r.family) where c > real[k, default: 0] { XCTFail("\(k)\n\(what)\n\(shape(f))\n\(shape(r.family))", file: file, line: line); return false }
        XCTAssertEqual(r.proposal.total, f.count, what + "\n" + shape(f) + "\n" + shape(r.family), file: file, line: line); return r.proposal.total == f.count
    }
    /// «علي بن علي» with children, or in a family of two generations: lineages that end with علي can mean both.
    func hasNamesakeSon(_ f: Family) -> Bool {
        let flat = f.allPeople.allSatisfy { f.ancestors(of: $0.id).count < 2 }
        return f.count < 4 || f.childIDs(of: 0).contains { f[$0]!.name == f[0]!.name && (flat || !f.childIDs(of: $0).isEmpty) }
    }
    func lineage(_ f: Family, _ p: Person.ID, _ k: Int) -> String { ([f[p]!.name] + f.ancestors(of: p).map(\.name)).prefix(k).joined(separator: " بن ") }
    func deep(_ f: Family, _ p: Person.ID) -> [Person.ID] { [p] + f.childIDs(of: p).flatMap { deep(f, $0) } }
    func wide(_ f: Family) -> [Person.ID] { var o = [f.rootID!], i = 0; while i < o.count { o += f.childIDs(of: o[i]); i += 1 }; return o }

    /// Families with few different names, written down in several ways: whatever is placed without a question stands below the right father.
    func testNobodyOnTheWrongBranch() {
        var d = Dice(seed: 5), placed = 0, all = 0, asked = 0
        for round in 0..<300 {
            let f = namesakes(&d), style = round % 6, order = style % 2 == 0 ? wide(f) : deep(f, 0), long = [1, 1, 2, 2, 3, 3][style]
            var lines: [String] = []
            for p in order { let k = f.childIDs(of: p).map { f[$0]!.name }; if !k.isEmpty { lines.append(round % 12 < 6 ? "أبناء \(lineage(f, p, long)): " + k.joined(separator: "، ") : "أبناء \(lineage(f, p, long)):\n" + k.enumerated().map { "\($0 + 1)- \($1)" }.joined(separator: "\n")) } }
            let text = lines.joined(separator: "\n"), r = read(text)
            if !compare(f, r, "round \(round)\n" + text) { return }
            placed += r.family.count; all += f.count; asked += r.proposal.questions.count
        }
        print("wrong branch test, headings: \(placed) of \(all) names placed, \(asked) questions"); XCTAssertGreaterThan(placed * 10, all * 6)
    }
    func testNobodyOnTheWrongBranchInLists() {
        var d = Dice(seed: 9), placed: [Int: Int] = [:]
        for round in 0..<240 {
            let f = namesakes(&d), long = [2, 3, 4, 50][round % 4]; var order = wide(f)
            if round % 8 > 3 { for i in order.indices.reversed() { order.swapAt(i, d.next(i + 1)) } }
            let text = order.map { lineage(f, $0, long) }.joined(separator: "\n"), r = read(text)
            if !compare(f, r, "round \(round)\n" + text) { return }
            if long == 50, !hasNamesakeSon(f) { XCTAssertEqual(r.family.count, f.count, text) }          // whole lineages leave nothing open
            placed[long, default: 0] += r.family.count * 100 / f.count
        }
        print("wrong branch test, lineages with 2, 3, 4, all names: \([2, 3, 4, 50].map { placed[$0]! / 60 }) % placed")
    }
    func testNobodyOnTheWrongBranchInTables() {
        var d = Dice(seed: 13), placed: [Int: Int] = [:]
        for round in 0..<240 {
            let f = namesakes(&d); var order = wide(f); let style = round % 4
            if round % 8 > 3 { for i in order.indices.reversed() { order.swapAt(i, d.next(i + 1)) } }
            let up = { (p: Person.ID, k: Int) -> String in let a = f.ancestors(of: p); return a.count > k ? a[k].name : "" }
            let rows = order.map { p -> [String] in
                switch style {
                case 0: return [f[p]!.name, up(p, 0)]
                case 1: return [f[p]!.name, up(p, 0), up(p, 1)]
                case 2: return [String(p + 1), f[p]!.name, f[p]!.father.map { String($0 + 1) } ?? ""]
                default: return [lineage(f, p, 50)]
                }
            }
            let r = table([[["الاسم", "اسم الأب"], ["الاسم", "اسم الأب", "اسم الجد"], ["الرقم", "الاسم", "رقم الأب"], ["الاسم الكامل"]][style]] + rows)
            if !compare(f, r, "round \(round)\n" + rows.map { $0.joined(separator: " | ") }.joined(separator: "\n")) { return }
            if style == 2 { XCTAssertEqual(shape(r.family).count, shape(f).count) }
            if style == 2 || style == 3 && !hasNamesakeSon(f) { XCTAssertEqual(r.family.count, f.count) }
            placed[style, default: 0] += r.family.count * 100 / f.count
        }
        print("wrong branch test, tables with father, grandfather, numbers, lineage: \((0..<4).map { placed[$0]! / 60 }) % placed")
    }
    /// The layouts families use besides «name, father»: a father with his children, one column per generation, whole lineages without «بن», 1.2.3, one sheet per branch.
    func testNobodyOnTheWrongBranchInOtherTables() {
        var d = Dice(seed: 77), placed: [Int: Int] = [:], asked: [Int: Int] = [:], tried: [Int: Int] = [:]
        for round in 0..<270 {
            let f = namesakes(&d), style = round % 9, deepest = f.allPeople.map { f.ancestors(of: $0.id).count }.max()! + 1; if f.count < 6 || deepest < 3 { continue }
            func chain(_ p: Person.ID) -> [String] { ([p] + f.ancestors(of: p).map(\.id)).map { f[$0]!.name } }
            func kids(_ p: Person.ID) -> [String] { f.childIDs(of: p).map { f[$0]!.name } }
            func number(_ p: Person.ID) -> String { let up = [p] + f.ancestors(of: p).map(\.id); return (["1"] + zip(up, up.dropFirst()).map { "\(f.childIDs(of: $1).firstIndex(of: $0)! + 1)" }.reversed()).joined(separator: ".") }
            func paths(_ g: Family) -> [String: Int] { Dictionary(g.allPeople.map { p in ([p] + g.ancestors(of: p.id)).map(\.name).joined(separator: "<") }.map { ($0, 1) }, uniquingKeysWith: +) }
            func full(_ a: [String]) -> [String] { a + Array(repeating: "", count: deepest - a.count) }
            let all = deep(f, 0), men = all.filter { !kids($0).isEmpty }, most = men.map { kids($0).count }.max()!, words = ["الجد", "الأبناء", "الأحفاد", "أبناء الأحفاد"] + (5..<40).map { "الجيل \($0)" }
            var rows: [[String]] = [], sheets: [(String, [[String]])] = []
            switch style {
            case 0: rows = [["الأب", "الأبناء"]] + men.map { [chain($0).joined(separator: " بن "), kids($0).joined(separator: "، ")] }
            case 1: rows = [["اسم الأب"] + (0..<most).map { "الابن \($0 + 1)" }] + men.map { [chain($0).joined(separator: " بن ")] + kids($0) }
            case 2: rows = [Array(words.prefix(deepest))] + all.map { p in full(Array(repeating: "", count: chain(p).count - 1) + [chain(p)[0]]) }          // merged cells
            case 3: rows = [Array(words.prefix(deepest))] + all.filter { kids($0).isEmpty }.map { full(chain($0).reversed()) }
            case 4: rows = [["م", "الاسم الكامل"]] + all.enumerated().map { ["\($0 + 1)", chain($1).joined(separator: " ")] }
            case 5: rows = [["الرقم", "الاسم"]] + all.map { [number($0), f[$0]!.name] }
            case 6: rows = [["اسم الابن", "اسم الأب", "اسم الجد"]] + all.dropFirst().map { Array((chain($0) + ["", ""]).prefix(3)) }
            case 7: sheets = f.childIDs(of: 0).map { c in (f[c]!.name, [["الاسم", "الأب", "الجد"]] + deep(f, c).map { Array((chain($0) + ["", ""]).prefix(3)) }) }
            default: sheets = f.childIDs(of: 0).map { c in (f[c]!.name, [Array(words.prefix(deepest))] + deep(f, c).filter { kids($0).isEmpty }.map { full(chain($0).reversed()) }) }
            }
            if sheets.isEmpty { sheets = [("", rows)] }
            var p = ImportProposal(table: Table(sheets: sheets), into: empty()), e = FamilyEditor(p.family); _ = try? p.apply(to: &e); p = ImportProposal(table: Table(sheets: sheets), into: empty())
            let real = paths(f), what = "style \(style) round \(round)\n" + sheets.map { $0.1.map { $0.joined(separator: " | ") }.joined(separator: "\n") }.joined(separator: "\n--\n")
            for (k, c) in paths(e.family) where c > real[k, default: 0] { XCTFail("\(k)\n\(what)\n\(shape(f))\n\(shape(e.family))"); return }
            if e.family.count < f.count, p.questions.isEmpty, p.skipped.isEmpty { XCTFail("lost: \(what)\n\(shape(f))\n\(shape(e.family))"); return }
            placed[style, default: 0] += e.family.count * 100 / f.count; asked[style, default: 0] += p.questions.count; tried[style, default: 0] += 1
            if [2, 3, 5, 8].contains(style) || style == 4 && !hasNamesakeSon(f) { XCTAssertEqual(e.family.count, f.count, what) }          // nothing is open here
        }
        print("wrong branch test, other tables: \((0..<9).map { placed[$0]! / tried[$0]! }) % placed, \((0..<9).map { asked[$0]! }) questions")
    }
    /// The older generations stand in the tree already; the message names some of them again.
    func testNobodyOnTheWrongBranchInAGrownTree() {
        var d = Dice(seed: 33), placed = 0, all = 0
        for round in 0..<300 {
            let f = namesakes(&d), order = wide(f), known = Set(order.prefix(1 + f.count * (1 + round % 3) / 5)); let long = 1 + round % 3
            var base = Family(title: "", founder: f.founder, language: .ar); base.rootID = 0; base.load(f.allPeople.filter { known.contains($0.id) }); base.founder = f.founder
            let r: Read, text: String
            if round % 2 == 0 {
                text = order.compactMap { p in let k = f.childIDs(of: p).filter { round % 4 == 0 || !known.contains($0) }.map { f[$0]!.name }; return k.isEmpty ? nil : "أبناء \(lineage(f, p, long)): " + k.joined(separator: "، ") }.joined(separator: "\n"); r = read(text, into: base)
            } else {
                let rows = order.filter { round % 4 == 1 || !known.contains($0) }.map { p in (0..<(long + 1)).map { k in ([f[p]!.name] + f.ancestors(of: p).map(\.name)).dropFirst(k).first ?? "" } }
                text = rows.map { $0.joined(separator: " | ") }.joined(separator: "\n"); if rows.isEmpty { continue }
                r = table([["الاسم", "اسم الأب", "اسم الجد", "اسم جد الأب"].prefix(long + 1).map { $0 }] + rows, into: base)
            }
            func paths(_ g: Family) -> [String: Int] { Dictionary(g.allPeople.map { p in ([p] + g.ancestors(of: p.id)).map(\.name).joined(separator: "<") }.map { ($0, 1) }, uniquingKeysWith: +) }
            let real = paths(f); for (k, c) in paths(r.family) where c > real[k, default: 0] { XCTFail("round \(round): \(k)\n\(text)\n\(shape(base))\n\(shape(f))\n\(shape(r.family))"); return }
            placed += r.family.count; all += f.count
        }
        print("wrong branch test, grown tree: \(placed) of \(all) names there")
    }
    func testTurkishHeadingsOfARealFamily() {
        let f = bigFamily(80, .tr), text = wide(f).compactMap { p in let k = f.childIDs(of: p).map { f[$0]!.name }; return k.isEmpty ? nil : (f[p]!.father.map { f[$0]!.name + " oğlu " } ?? "") + Turkish.genitive(f[p]!.name) + " çocukları: " + k.joined(separator: ", ") }.joined(separator: "\n"), r = read(text)
        XCTAssertTrue(compare(f, r, text)); XCTAssertGreaterThan(r.family.count, 60); XCTAssertEqual(r.proposal.skipped.count, 0)
    }
    /// Whoever answers the questions truthfully gets the whole family, exactly as it is.
    func answered(_ start: ImportProposal, _ f: Family, _ truth: (ImportEntry) -> Person.ID?, _ what: String, file: StaticString = #filePath, line: UInt = #line) -> Int? {
        var p = start, n = 0
        func who(_ id: Int) -> Person.ID? { p.reading.entries.first { $0.id == id }.flatMap(truth) }
        var log: [String] = []
        while let q = p.questions.first {
            n += 1; if n > 400 { XCTFail("no end\n\(what)", file: file, line: line); return nil }
            let own = q.entries.compactMap(who), fathers = Set(own.map { f[$0]!.father })
            let titles = q.choices.map { $0.title[.ar] }
            if Set(titles).count < titles.count { XCTFail("choices look the same: \(titles)\n\(what)", file: file, line: line); return nil }
            var a: ImportAnswer?
            if q.kind == .samePerson { a = .different }
            else if fathers.count > 1 { a = .separate }
            else if let g = fathers.first ?? nil { a = q.choices.first { switch $0.answer { case .person(let x), .childOf(let x): return x == g; case .entry(let x): return who(x) == g; default: return false } }?.answer
                // otherwise he is looked up, as on the screen
                if a == nil { a = p.search(f[g]!.name, for: q, .ar).first { switch $0.answer { case .person(let x), .childOf(let x): return x == g; case .entry(let x), .childOfEntry(let x): return who(x) == g; default: return false } }?.answer }
            } else { a = .oldest }
            guard let a, p.answers[q.id] != a else { XCTFail("no true answer: \(q.id) \(q.entries) \(String(describing: a)) \(fathers) \(q.kind) \(q.names) \(q.sharedName) \(q.choices.map { $0.title[.ar] })\n\(what)\n\(shape(f))", file: file, line: line); return nil }
            log.append("\(q.id) \(q.names) \(q.entries) father \(fathers) → \(a) \(q.choices.map { "\($0.answer)" })"); p.answer(q.id, a)
        }
        var e = FamilyEditor(p.family); XCTAssertNoThrow(try p.apply(to: &e), file: file, line: line)
        func paths(_ g: Family) -> [String] { g.allPeople.map { p in ([p] + g.ancestors(of: p.id)).map(\.name).joined(separator: "<") }.sorted() }
        if paths(e.family) != paths(f) { XCTFail("not the same family\n\(log.joined(separator: "\n"))\n\(what)\n\(shape(f))\n\(shape(e.family))", file: file, line: line); return nil }
        return n
    }
    func testTrueAnswersGiveTheWholeFamily() {
        var d = Dice(seed: 41), asked = 0, names = 0
        for round in 0..<200 {
            let f = namesakes(&d), order = round % 2 == 0 ? wide(f) : deep(f, 0), long = 1 + round % 3, heads = order.filter { !f.childIDs(of: $0).isEmpty }
            let text = heads.map { p in "أبناء \(lineage(f, p, long)): " + f.childIDs(of: p).map { f[$0]!.name }.joined(separator: "، ") }.joined(separator: "\n")
            guard let n = answered(ImportProposal(text: text, into: empty()), f, { x in x.isReference ? nil : f.childIDs(of: heads[x.line - 1]).first { f[$0]!.name == x.name } }, "round \(round)\n" + text) else { return }
            asked += n; names += f.count
        }
        print("true answers, headings: \(names) names, \(asked) questions")
    }
    func testTrueAnswersForLists() {
        var d = Dice(seed: 47), asked = 0, names = 0
        for round in 0..<120 {
            let f = namesakes(&d), long = 2 + round % 3; var order = wide(f); if round % 2 == 1 { for i in order.indices.reversed() { order.swapAt(i, d.next(i + 1)) } }
            let text = order.map { lineage(f, $0, long) }.joined(separator: "\n")
            guard let n = answered(ImportProposal(text: text, into: empty()), f, { x in x.isReference ? nil : order[x.line - 1] }, "round \(round)\n" + text) else { return }
            asked += n; names += f.count
        }
        print("true answers, lists: \(names) names, \(asked) questions")
    }
    func testTrueAnswersForTables() {
        var d = Dice(seed: 43), asked = 0, names = 0
        for round in 0..<120 {
            let f = namesakes(&d); var order = wide(f); if round % 2 == 1 { for i in order.indices.reversed() { order.swapAt(i, d.next(i + 1)) } }
            let k = 2 + round % 3, rows = order.map { p in (0..<k).map { k in ([f[p]!.name] + f.ancestors(of: p).map(\.name)).dropFirst(k).first ?? "" } }
            let t = Table(rows: [["الاسم", "اسم الأب", "اسم الجد", "اسم جد الأب"].prefix(k).map { $0 }] + rows)
            guard let n = answered(ImportProposal(table: t, into: empty()), f, { x in x.isReference ? nil : order[x.line - 2] }, "round \(round)\n" + rows.map { $0.joined(separator: " | ") }.joined(separator: "\n")) else { return }
            asked += n; names += f.count
        }
        print("true answers, tables: \(names) names, \(asked) questions")
    }
    func testOutlinesKeepEverything() {
        var d = Dice(seed: 21)
        for round in 0..<120 {
            let f = namesakes(&d), text = deep(f, 0).map { p in let n = f.ancestors(of: p).count; return [String(repeating: "  ", count: n), String(repeating: "-", count: n) + (n > 0 ? " " : ""), String(repeating: "\t", count: n) + "• "][round % 3] + f[p]!.name }.joined(separator: "\n"), r = read(text)
            XCTAssertEqual(shape(r.family), shape(f), text); XCTAssertEqual(r.proposal.questions.count, 0)
        }
    }
    /// The same message a second time adds nobody.
    func testSameMessageTwice() {
        for t in ["أبناء ناصر: راشد، خالد\nأبناء راشد: علي، سعد", "ناصر\n- راشد\n-- علي\n- خالد", "الجد: ناصر بن حمد بن راشد\nأبناؤه: راشد، حمد\nأبناء راشد: ناصر، علي\nأبناء حمد: راشد", "Dedemiz: Hacı Mustafa\nOğulları: Ahmet, Ömer\nÖmer => Ali, Veli", "1️⃣ سيف بن خلفان\nأولاده: خلفان، محمد\n2️⃣ حميد بن خلفان\nأولاده: راشد"] {
            let a = read(t), b = read(t, into: a.family); XCTAssertGreaterThan(a.family.count, 3); XCTAssertEqual(shape(b.family), shape(a.family), t); XCTAssertLessThan(b.proposal.questions.count, 6)
        }
    }

    // MARK: a list inside a list
    /// «عيال راشد: سالم توفي وعنده محمد وعلي، فهد»: the grandsons do not land with the sons, and what the text leaves open is asked.
    func testChildrenInsideAList() {
        func tree(_ t: String) -> (String, Int) { let l: Language = Letters.hasArabic(t) ? .ar : .tr, p = ImportProposal(text: t.replacingOccurrences(of: " / ", with: "\n"), into: Family(title: "", founder: "", language: l)); var e = FamilyEditor(p.family); XCTAssertNoThrow(try p.apply(to: &e)); return (shape(e.family), p.questions.count) }
        for (t, w, q) in [("عيال راشد: سالم توفي وعنده محمد وعلي، فهد", "راشد(سالم†(محمد,علي),فهد)", 0), ("عيال راشد: سالم وله محمد وعلي، فهد", "راشد(سالم(محمد,علي),فهد)", 0), ("عيال راشد: سالم وعياله محمد وعلي، وفهد وعياله بدر وجاسم، وناصر", "راشد(سالم(محمد,علي),فهد(بدر,جاسم),ناصر)", 0),
                          ("عيال راشد: سالم وفهد وبناته نورة وحصة", "راشد(سالم,فهد,نورة♀,حصة♀)", 0), ("عيال راشد: سالم وعياله محمد، علي، فهد", "راشد(سالم(محمد))", 1), ("عيال راشد: سالم (زوجته نورة، عياله: محمد، علي)، فهد", "راشد(سالم(محمد,علي),فهد)", 0),
                          ("عيال راشد: سالم (محمد، علي)، فهد", "راشد(سالم(محمد,علي),فهد)", 0), ("Mustafa: Hüseyin (eşi: Fatma, çocukları: Kemal, Orhan), Ali", "Mustafa(Hüseyin(Kemal,Orhan),Ali)", 0), ("Mustafa: Hüseyin ve çocukları Kemal ve Orhan, Ali", "Mustafa(Hüseyin(Kemal,Orhan),Ali)", 0),
                          ("Mustafa: Hüseyin vefat etti, çocukları Kemal ve Orhan, Ali", "Mustafa(Hüseyin†,Ali)", 1), ("Hüseyin (eşi: Fatma, çocukları: Kemal, Orhan)", "Hüseyin(Kemal,Orhan)", 0), ("Mustafa: Hüseyin (Bursa, Ankara), Ali", "Mustafa(Hüseyin,Ali)", 0)] { let r = tree(t); XCTAssertEqual(r.0, w, t); XCTAssertEqual(r.1, q, t) }
    }
    /// «- سالم / - فهد / الأولاد: محمد»: the last one's, or the father's? A list that goes on, or one label for each, tells.
    func testLabelsBelowMarkedNames() {
        func tree(_ t: String) -> (String, Int) { let l: Language = Letters.hasArabic(t) ? .ar : .tr, p = ImportProposal(text: t.replacingOccurrences(of: " / ", with: "\n"), into: Family(title: "", founder: "", language: l)); var e = FamilyEditor(p.family); XCTAssertNoThrow(try p.apply(to: &e)); return (shape(e.family), p.questions.count) }
        for (t, w, q) in [("راشد / - سالم / - فهد / الاولاد: محمد", "راشد(سالم,فهد)", 1), ("راشد / - سالم / - فهد / الاولاد: / - محمد / - علي", "راشد(سالم,فهد)", 1), ("راشد / - سالم / الاولاد: محمد، علي / - فهد / الاولاد: بدر", "راشد(سالم(محمد,علي),فهد(بدر))", 0),
                          ("راشد / - سالم / - ناصر / الاولاد: محمد، علي / - فهد", "راشد(سالم,ناصر(محمد,علي),فهد)", 0), ("راشد / - سالم / - فهد / البنات: نورة", "راشد(سالم,فهد,نورة♀)", 0), ("Mustafa / 1. Hüseyin / 2. Ali / Oğlu: Kemal", "Mustafa(Hüseyin,Ali)", 1),
                          ("Mustafa / - Hüseyin / Çocukları: Kemal, Orhan / - Ali / Çocukları: Can", "Mustafa(Hüseyin(Kemal,Orhan),Ali(Can))", 0)] { let r = tree(t); XCTAssertEqual(r.0, w, t); XCTAssertEqual(r.1, q, t) }
    }
}
