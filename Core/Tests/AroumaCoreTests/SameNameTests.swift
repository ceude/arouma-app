import XCTest
@testable import AroumaCore

/// Lists in which a name comes twice: grandsons are called like their grandfathers. Who is meant follows from the order of the text, and if it does not, it is asked.
final class SameNameTests: XCTestCase {
    /// `page`: pasted on the page of the oldest ancestor. Whatever is asked: once every question is answered, all names are in the tree, with the first answers and with the second ones.
    func check(_ text: String, _ wanted: String, into founder: String? = nil, page: Bool = false, questions: Int = 0, skipped: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let f = founder.map { family($0) } ?? empty(); let p = ImportProposal(text: text, into: f, childrenOf: page ? f.rootID : nil); var e = FamilyEditor(f)
        XCTAssertNoThrow(try p.apply(to: &e), file: file, line: line); XCTAssertEqual(shape(e.family), wanted, text, file: file, line: line)
        XCTAssertEqual(p.questions.count, questions, "\(p.questions.map { $0.names })", file: file, line: line); XCTAssertEqual(p.skipped.count, skipped, "\(p.skipped.map(\.text))", file: file, line: line)
        for k in 0...1 { complete(p, f, k, text, file: file, line: line) }
    }
    @discardableResult func complete(_ start: ImportProposal, _ f: Family, _ k: Int, _ text: String, file: StaticString = #filePath, line: UInt = #line) -> Family {
        var p = start, n = 0, e = FamilyEditor(f)
        while let q = p.questions.first, case let c = q.choices.filter({ $0.answer != .leaveOut }), !c.isEmpty, n < 20 { p.answer(q.id, c[min(k, c.count - 1)].answer); n += 1 }
        XCTAssertEqual(p.questions.count, 0, text, file: file, line: line)
        XCTAssertNoThrow(try p.apply(to: &e), file: file, line: line); let there = Set(e.family.allPeople.map { Letters.key($0.name) })
        for x in p.reading.entries where !x.isReference { XCTAssertTrue(there.contains(Letters.key(x.name)) || there.contains { $0.hasPrefix(Letters.key(x.name) + " ") || Letters.key(x.name).hasPrefix($0 + " ") }, "\(x.name) is lost: \(text)", file: file, line: line) }
        return e.family
    }

    /// Lineages one below the other: the order says who is meant, and two short lines are better than a long one.
    func testLineagesWithNamesakes() {
        check("سالم بن محمد بن سالم\nخالد بن راشد بن سالم", "سالم(محمد(سالم),راشد(خالد))")
        check("علي بن محمد بن سالم\nخالد بن راشد بن سالم\nسالم بن محمد بن سالم", "سالم(محمد(علي,سالم),راشد(خالد))")
        check("سالم\nمحمد بن سالم\nراشد بن سالم\nسالم بن محمد", "سالم(محمد(سالم),راشد)")
        check("راشد بن خليفة\nسعيد بن خليفة\nخليفة بن راشد\nمحمد بن راشد\nخليفة بن سعيد", "خليفة(راشد(خليفة,محمد),سعيد(خليفة))")
        check("مساعد بن سعد\nسعد بن مساعد\nمساعد بن فهد\nفهد بن مساعد", "مساعد(سعد(مساعد),فهد(مساعد))")
        check("سعيد بن حمد\nحمد بن سعيد\nمحمد بن سعيد\nسعيد بن محمد", "سعيد(حمد(سعيد),محمد(سعيد))")
        check("Ali oğlu Veli\nVeli oğlu Ali", "Ali(Veli(Ali))")
        check("Ali oğlu Veli (1930)\nAli oğlu Hasan (1933)\nVeli oğlu Ali (1955)\nAli oğlu Can (1980)", "Ali(Veli(Ali(Can)),Hasan)")
    }

    /// «X: …» below the list in which X stands means that X, and never belongs below the last man of the list.
    func testHeadingAfterTheList() {
        check("1- محمد\n2- سالم\nمحمد: حمد\nسالم: علي", "راشد(محمد(حمد),سالم(علي))", into: "راشد", page: true)
        check("عيال سعيد\nسيف\nناصر عنده سعيد", "سعيد(سيف,ناصر(سعيد))")
        check("عيال حميد: سالم وعلي\nسالم:\nعلي: حمد", "حميد(سالم,علي(حمد))")
        check("علي عنده فايز ومحمد وفايز عنده علي ومحمد عنده سعد", "علي(فايز(علي),محمد(سعد))")
        check("عيال ناصر سعد وماجد\nعيال ماجد ناصر", "ناصر(سعد,ماجد(ناصر))")
        check("الجد: مبارك\nجاسم\nخالد", "مبارك(جاسم,خالد)")
        check("عيال يوسف: احمد وعلي\nاحمد عنده يوسف ومحمد\nعيال محمد: احمد", "يوسف(احمد(يوسف,محمد(احمد)),علي)")
        check("Mehmet\nÇocukları:\n- Ali\n- Veli\nVeli'nin çocukları:\n- Efe\nAli'nin çocukları:\n- Can", "Mehmet(Ali(Can),Veli(Efe))")
        check("İsmail\nOğlu: Ali\n Çocukları: Can, Cem", "İsmail(Ali(Can,Cem))")
        check("Hüseyin'in çocukları\n1. Ali\n2. Osman\n1. Ali'nin çocukları\n- Cem", "Hüseyin(Ali(Cem),Osman)")
        check("Mehmet\n- Ali\n- - Can\n- Veli", "Mehmet(Ali(Can),Veli)")
        check("Mehmet'in oğulları: Ahmet, Mustafa\nAhmet'in oğlu Mehmet\nMustafa'nın oğlu Mehmet", "Mehmet(Ahmet(Mehmet),Mustafa(Mehmet))")
    }

    /// Several sentences on one line.
    func testSentencesOnOneLine() {
        check("Ali'nin çocukları Can ve Cem. Can'ın çocukları Efe ve Ada. Cem'in çocukları Alp ve Ece.", "Ali(Can(Efe,Ada♀),Cem(Alp,Ece♀))")
        check("Dedem Kazım. Oğulları Tahsin, Cemal. Tahsin'in oğlu Murat, kızı Derya.", "Kazım(Tahsin(Murat,Derya♀),Cemal)")
        check("Mehmet Emin Bozkurt, oğulları Yavuz, Selim. Yavuz'un oğulları Timur, Cengiz.", "Mehmet Emin Bozkurt(Yavuz(Timur,Cengiz),Selim)")
        check("Mehmet 'in çocukları: Ali, Veli\nAli nin çocukları: Can", "Mehmet(Ali(Can),Veli)")
        check("Hüseyin: Ali'nin babası\nAli: Cem'in babası", "Hüseyin(Ali(Cem))")
        check("الكبير اسمه محمد وعياله احمد وخالد. احمد عياله محمد وسعد. خالد عياله محمد.", "محمد(احمد(محمد,سعد),خالد(محمد))")
    }

    /// One of a couple is the child, the other one married in.
    func testCouples() {
        check("İsmail\n Fadime + Orhan\n  Efe", "İsmail(Fadime♀(Efe))", skipped: 1)
        check("Mehmet\n Ali - Zehra\n Veli - Naz", "Mehmet(Ali,Veli)", skipped: 2)
        check("Mehmet + Ayşe = Ali, Veli\nAli + Nur = Can, Cem", "Mehmet(Ali(Can,Cem),Veli)", skipped: 2)
    }

    /// The first name with or without the name of the family is one man, if only one fits.
    func testNameWithAndWithoutTheSurname() {
        check("İsmail Kaya\n- Ali Kaya\nAli'nin oğlu Can", "İsmail Kaya(Ali Kaya(Can))")
        check("İsmail Kaya\n- Ali\nAli Kaya'nın çocukları: Can, Cem", "İsmail Kaya(Ali(Can,Cem))")
        check("Mehmet Kaya\nAli (Mehmet'in oğlu)", "Mehmet Kaya(Ali)")
        check("Hüseyin Kaya\n1- Ali Kaya\n2- Veli Kaya\nAli\n- Can\n- Cem\nVeli\n- Efe", "Hüseyin Kaya(Ali Kaya(Can,Cem),Veli Kaya(Efe))")
    }

    /// «راشد بن محمد» above names alone.
    func testHeadWithHisFather() {
        check("راشد بن محمد المطوع\nسالم\nفهد", "راشد(سالم,فهد)", into: "راشد", questions: 1)
        check("جد العائلة راشد بن محمد\nسالم\nفهد", "راشد(سالم,فهد)", into: "راشد", questions: 1)
        check("راشد بن محمد\n- سالم\n- فهد", "راشد(سالم,فهد)", into: "راشد", questions: 1)
        check("راشد بن محمد بن سعد\nسالم\nفهد\nعيال سالم: علي", "راشد(سالم(علي),فهد)", into: "راشد", questions: 1)
        check("جد العائلة راشد\nسالم\nفهد", "راشد(سالم,فهد)")
        check("Ahmet oğlu Mehmet\nAli\nVeli", "Mehmet(Ali,Veli)", into: "Mehmet", questions: 1)
    }

    /// Somebody else in between: then nothing is certain.
    func testHeadAndOtherLineages() {
        for (t, n) in [("راشد\nعلي بن محمد\nخالد", 2), ("راشد بن محمد\nعلي بن محمد\nخالد", 3)] { let p = ImportProposal(text: t, into: family("راشد")); XCTAssertEqual(p.additions.count, 0, t); XCTAssertEqual(p.questions.count, n, t) }
    }

    /// Pasted on the page of a person: a new father is his son, also when a grandson has his name.
    func testPageOfAPerson() {
        check("خالد: محمد وسعد", "محمد(خالد(محمد,سعد))", into: "محمد", page: true)
        check("أبناء خالد: محمد وسعد", "محمد(خالد(محمد,سعد))", into: "محمد", page: true)
        check("خالد وعياله محمد وسعد", "محمد(خالد(محمد,سعد))", into: "محمد", page: true)
        check("Ali: Mehmet, Hasan", "Mehmet(Ali(Mehmet,Hasan))", into: "Mehmet", page: true)
        check("محمد مات صغير\nخالد", "محمد(خالد)", into: "محمد", page: true, questions: 1)
        check("Mehmet küçükken öldü\nHasan", "Mehmet(Hasan)", into: "Mehmet", page: true, questions: 1)
    }

    /// A name with only a date or a remark says something about the man listed before.
    func testLineAboutAListedMan() {
        check("عيال راشد: سالم وفهد\nسالم الله يرحمه\nفهد توفي 1420", "راشد(سالم†,فهد†)")
        check("Mustafa: Hüseyin, Ali, Orhan\nAli 1935 doğumlu\nHüseyin (1930-2001)\nOrhan vefat etti", "Mustafa(Hüseyin†,Ali,Orhan†)")
        check("Hasan\n- Ali\nAli 2010 yılında vefat etti", "Hasan(Ali†)")
    }

    /// "çocukları Kemal Orhan" are two, "oğlu Kemal Orhan" is one, and so is "Mehmet Ali".
    func testTwoNamesAfterAPluralWord() {
        check("Mustafa'nın çocukları Hüseyin, Ali\nHüseyin'in çocukları Kemal Orhan", "Mustafa(Hüseyin(Kemal,Orhan),Ali)")
        check("Mustafa'nın çocukları Hüseyin, Ali\nHüseyin'in oğlu Kemal Orhan", "Mustafa(Hüseyin(Kemal Orhan),Ali)")
        check("Mustafa'nın çocukları Mehmet Ali", "Mustafa(Mehmet Ali)")
        check("Mehmet Kaya'nın çocukları: Can Kaya, Cem Kaya\nCan Kaya'nın çocukları: Efe Kaya", "Mehmet Kaya(Can Kaya(Efe Kaya),Cem Kaya)")
    }

    // MARK: questions
    /// The choices of the only question about these names.
    func choices(_ text: String, _ names: [String], into founder: String? = nil, file: StaticString = #filePath, line: UInt = #line) -> [String] {
        let p = ImportProposal(text: text, into: founder.map { family($0) } ?? empty()), q = p.questions.filter { $0.names == names }; XCTAssertEqual(q.count, 1, "\(p.questions.map { $0.names })", file: file, line: line)
        return q.first?.choices.map { $0.title[Letters.hasArabic(text) ? .ar : .tr] } ?? []
    }
    func testRightAnswerIsAmongTheChoices() {
        XCTAssertEqual(choices("Mehmet'in oğulları: Ahmet, Mustafa\nAhmet'in oğlu Mehmet\nMustafa'nın oğlu Mehmet\nMehmet'in oğlu Can", ["Can"]), ["Mehmet", "Mehmet oğlu Ahmet oğlu Mehmet", "Mehmet oğlu Mustafa oğlu Mehmet"])
        XCTAssertEqual(choices("Ali'nin çocukları: Ahmet, Rıza\nAhmet'in çocukları: Eren", ["Ahmet", "Rıza"], into: "Ahmet"), ["Ahmet", "Ahmet üstünde"])
        XCTAssertEqual(choices("Ahmet'in babası Ali\nAhmet'in çocukları Eren, Can", ["Ahmet"], into: "Ahmet"), ["Ahmet üstünde", "Ahmet"])
        XCTAssertEqual(choices("راشد بن محمد\nسالم\nفهد", ["سالم", "فهد"]).prefix(2), ["راشد بن محمد", "محمد"])
        XCTAssertEqual(choices("محمد: راشد\nسعيد: خالد", ["راشد"], into: "راشد").first, "راشد")
        XCTAssertEqual(choices("سعد بن مساعد\nمساعد بن سعد\nخالد بن مساعد\nمساعد بن خالد\nعلي بن مساعد", ["علي"]).count, 3)
    }
    /// Two lists without a father: whatever is answered, nobody is lost and nothing is asked twice.
    func testAnswersKeepAllNames() {
        for t in ["مبارك\nجاسم\nخالد", "Mehmet Kaya\nAli\nVeli", "1) Nuri\na) Vedat\nb) Sedat\n2) Kadri\na) Suna", "عيال محمد: خالد وعلي\nعيال خالد: محمد وسعد\nالتوأم محمد وسعد", "راشد بن محمد\nسالم بن محمد\nفهد"] { for k in 0...1 { complete(ImportProposal(text: t, into: empty()), empty(), k, t) } }
        for t in ["Ali'nin çocukları: Ahmet, Rıza\nAhmet'in çocukları: Eren", "Ahmet'in babası Ali\nAhmet'in çocukları Eren, Can", "Ali oğlu Ahmet\nAli oğlu Veli"] { for k in 0...1 { complete(ImportProposal(text: t, into: family("Ahmet")), family("Ahmet"), k, t) } }
    }
    func testDatesOfAListedMan() {
        let f = read("Mustafa: Hüseyin, Ali\nAli 1999'da vefat etti\nHüseyin 1935 doğumlu").family, ali = f.allPeople.first { $0.name == "Ali" }
        XCTAssertEqual(ali?.death?.year, 1999); XCTAssertEqual(ali?.passedAway, true); XCTAssertEqual(f.allPeople.first { $0.name == "Hüseyin" }?.birth?.year, 1935)
        XCTAssertEqual(read("عيال راشد: سالم وفهد\nسالم الله يرحمه\nفهد توفي 1420").family.allPeople.filter(\.passedAway).map(\.name), ["سالم", "فهد"])
    }

    // MARK: tables
    let head = ["الاسم", "اسم الأب"]
    func testFathersInACircle() {
        let rows = [["فهد", "سالم", "1410"], ["سالم", "راشد", "1380"], ["راشد", "حمد", "1350"], ["حمد", "سالم", "1320"]]
        for r in [rows, rows.reversed()] { let t = table([head + ["الميلاد"]] + r); XCTAssertEqual(shape(t.family), "سالم(حمد(راشد(سالم(فهد))))"); XCTAssertEqual(t.proposal.questions.count, 0) }
        // without the years فهد may be a son of the one or of the other
        let t = table([head] + rows.map { Array($0.prefix(2)) }); XCTAssertEqual(shape(t.family), "سالم(حمد(راشد(سالم)))"); XCTAssertEqual(t.proposal.questions.map(\.names), [["فهد"]]); XCTAssertEqual(t.proposal.questions[0].choices.count, 2)
        XCTAssertEqual(shape(table([["İsim", "Baba Adı"], ["Hasan", "Ali"], ["Veli", "Hasan"], ["Ali", "Veli"]]).family), "Ali(Hasan(Veli(Ali)))")
        // nobody is older than his father
        XCTAssertEqual(shape(table([["İsim", "Baba Adı", "Doğum"], ["Ahmet", "Hüseyin", "1870"], ["Hüseyin", "Ahmet", "1932"], ["Ali", "Hüseyin", "1960"]]).family), "Hüseyin(Ahmet(Hüseyin(Ali)))")
    }
    func testRowOfTheOldestAncestor() {
        for n in ["سالم", "سالم القحطاني"] {
            let f = family("سالم"), rows = [head, [n, ""], ["حمد", "سالم"], ["فهد", "حمد"], ["سالم", "فهد"]], r = table(rows, into: f)
            XCTAssertEqual(shape(r.family), "سالم(حمد(فهد(سالم)))"); XCTAssertEqual(r.proposal.questions.count, 0, n)
        }
    }
    func testOrderInTheFathersCell() {
        let h = head + ["الأبناء"]
        XCTAssertEqual(shape(table([h, ["سالم", "", "حمد وزيد وسعد"], ["زيد", "سالم", ""], ["حمد", "سالم", "بدر"]]).family), "سالم(حمد(بدر),زيد,سعد)")
        XCTAssertEqual(shape(table([h, ["سالم", "", "حمد وزيد وسعد"], ["سعد", "سالم", ""], ["حمد", "سالم", ""]]).family), "سالم(حمد,زيد,سعد)")
    }

    // MARK: found by the walk of ordinary users
    /// The grandson has the name of his grandfather: usual in the Gulf, and the table has only two columns.
    func testGrandsonWithTheNameOfTheGrandfather() {
        let son = ["الأب", "الابن"]
        XCTAssertEqual(shape(table([son, ["سعد", "محمد"], ["سعد", "فهد"], ["محمد", "سعد"]]).family), "سعد(محمد(سعد),فهد)")
        XCTAssertEqual(shape(table([son, ["سعد", "محمد"], ["سعد", "فهد"], ["محمد", "سعد"], ["محمد", "علي"], ["فهد", "سعد"]]).family), "سعد(محمد(سعد,علي),فهد(سعد))")
        XCTAssertEqual(shape(table([["Baba", "Oğul"], ["Ali", "Veli"], ["Ali", "Can"], ["Veli", "Ali"]]).family), "Ali(Veli(Ali),Can)")
        XCTAssertEqual(shape(read("الاسم\tالأبناء\nسعد\tمحمد، فهد\nمحمد\tسعد، ناصر").family), "سعد(محمد(سعد,ناصر),فهد)")
        XCTAssertEqual(shape(read("İsim\tÇocukları\nAli\tVeli, Can\nVeli\tEce").family), "Ali(Veli(Ece♀),Can)")
        // from the sons up to the fathers
        XCTAssertEqual(shape(table([["الابن", "الأب"], ["خالد", "ناصر"], ["سعد", "محمد"], ["علي", "محمد"], ["ناصر", "سعد"], ["محمد", "سعد"]]).family), "سعد(ناصر(خالد),محمد(سعد,علي))")
        // every father above his sons: the uncles were written before there was a second سعد
        let t = table([head, ["سعد", ""], ["محمد", "سعد"], ["فهد", "سعد"], ["ناصر", "سعد"], ["سعد", "محمد"], ["علي", "محمد"], ["سعد", "فهد"]])
        XCTAssertEqual(shape(t.family), "سعد(محمد(سعد,علي),فهد(سعد),ناصر)"); XCTAssertEqual(t.proposal.questions.count, 0)
        // written behind the grandson he may be a son of either
        XCTAssertEqual(table([head, ["سعد", ""], ["محمد", "سعد"], ["سعد", "محمد"], ["بدر", "سعد"]]).proposal.questions.map(\.names), [["بدر"]])
    }
    /// «ابوي سعود» is no son of my uncle, although the uncle has a son of that name.
    func testMyFatherIsNoCousin() {
        for t in ["عمي خالد عياله سعود وفهد\nابوي سعود عياله انا فهد ومحمد", "عمي خالد عياله سعود وفهد\nوابوي سعود\nوانا فهد"] { let q = read(t).proposal.questions; XCTAssertEqual(q.first?.names, ["خالد", "سعود"], t) }
        XCTAssertEqual(shape(read("جدي محمد\nعمي خالد عياله محمد وفهد\nابوي سعود عياله انا فهد ومحمد").family), "محمد(خالد(محمد,فهد),سعود(فهد,محمد))")
        XCTAssertEqual(read("عيال عمي\nخالد وعياله: سعود وفهد\nوابوي: سعود وعياله انا فهد ومحمد").proposal.questions.first?.names, ["سعود"])
        XCTAssertEqual(read("Amcam Halit, çocukları: Suat ve Fahri\nBabam Suat, çocukları: Fahri ve Mehmet").proposal.questions.first?.names, ["Halit", "Suat"])
    }
    func testTheOldestAndHisWife() {
        XCTAssertEqual(shape(read("جدنا الكبير سعد\nسعد خلف محمد وعبدالله\nمحمد خلف سعد وفهد\nفهد خلف محمد وسلمان").family), "سعد(محمد(سعد,فهد(محمد,سلمان)),عبدالله)")
        XCTAssertEqual(shape(read("الجد: سعد\nالجدة: موضي\nمحمد\nفهد").family), "سعد(محمد,فهد)")
        for t in ["Dede: Hasan\nBabaanne: Fatma\nAli\nVeli", "Baba: Hasan\nAnne: Fatma\nAli\nVeli", "Dedem Hasan\nAli\nVeli"] { XCTAssertEqual(shape(read(t).family), "Hasan(Ali,Veli)", t) }
        XCTAssertEqual(shape(read("Dede: Hasan\nBaba: Ali\nVeli\nCan").family), "Hasan(Ali(Veli,Can))")
    }
    func testNamesOfTheWriterAndByNames() {
        XCTAssertEqual(shape(read("Babam Suat, çocukları: ben Fahri ve Mehmet").family), "Suat(Fahri,Mehmet)")
        XCTAssertEqual(shape(read("Suat'ın çocukları: ben (Hakan), Mehmet").family), "Suat(Hakan,Mehmet)")
        XCTAssertEqual(shape(read("سعود عياله: فهد (انا)، محمد").family), "سعود(فهد,محمد)")
        // the by-name behind the lineage is his, not his father's
        for t in ["سعد بن محمد (أبو فهد)\nخالد بن محمد", "سعد بن محمد أبو فهد\nخالد بن محمد"] { XCTAssertEqual(read(t).family.allPeople.filter { !$0.note.isEmpty }.map(\.name), ["سعد"], t) }
        XCTAssertEqual(shape(read("سالم: ابو خالد\nعياله: خالد").family), "سالم(خالد)")
    }
    func testSentencesBehindEachOther() {
        XCTAssertEqual(shape(read("Hikmet'in 2 oğlu 1 kızı var. Büyük oğlu Selçuk, küçük oğlu Tarık, kızı Filiz. Selçuk'un oğlu Doruk.").family), "Hikmet(Selçuk(Doruk),Tarık,Filiz♀)")
        XCTAssertEqual(shape(read("Cemil'in babası Rasim. Rasim'in babası Hurşit. Cemil'in oğlu Tarık.").family), "Hurşit(Rasim(Cemil(Tarık)))")
        XCTAssertEqual(read("عيال راشد:\nسالم\nفهد\n(توفي)").family.allPeople.filter(\.passedAway).map(\.name), ["فهد"])
    }
}
