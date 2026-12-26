import XCTest
@testable import AroumaCore

/// Lists as ordinary people write them in a message. What the tree has to look like was looked through by hand, one by one; whatever is asked, no name is lost once it is answered.
final class PlainListTests: XCTestCase {
    private func check(_ l: Language, _ rows: [(String, String, Int, Int)], file: StaticString = #filePath, line: UInt = #line) {
        for (i, (text, wanted, questions, skipped)) in rows.enumerated() {
            let f = empty(l), p = ImportProposal(text: text, into: f); var e = FamilyEditor(f)
            XCTAssertNoThrow(try p.apply(to: &e), text, file: file, line: line); XCTAssertEqual(shape(e.family).replacingOccurrences(of: "†", with: ""), wanted, "\(i): \(text)", file: file, line: line)
            XCTAssertEqual(p.questions.count, questions, "\(i): \(text) \(p.questions.map(\.names))", file: file, line: line); XCTAssertEqual(p.skipped.count, skipped, "\(i): \(text) \(p.skipped.map(\.text))", file: file, line: line)
            for k in 0...1 { complete(p, f, k, text, file: file, line: line) }
        }
    }

    func testArabic1() {
        check(.ar, [
            ("سعد\nعياله:\n- فهد\n- وليد\nفهد\nعياله:\n- سعد\nوليد\nعياله:\n- بدر", "سعد(فهد(سعد),وليد(بدر))", 0, 0),
            ("سعد\n١- فهد\n٢- وليد\n\n١- فهد\nعياله: سعد، سلطان", "سعد(فهد(سعد,سلطان),وليد)", 0, 0),
            ("سعد عنده ناصر وفيصل وبنته نورة", "سعد(ناصر,فيصل,نورة♀)", 0, 0),
            ("سعد عياله فهد ومحمد\nمحمد أبو سعد عياله سعد وبدر", "سعد(فهد,محمد(سعد,بدر))", 0, 0),
            ("السلام عليكم يا عيال العم\nناصر عياله فهد وسعد\nفهد عياله بدر", "ناصر(فهد(بدر),سعد)", 0, 1),
            ("سعد\nزوجاته: نورة وريم\nعياله: فهد وبدر", "سعد(فهد,بدر)", 0, 2),
            ("سعد بن فهد\nعياله: فهد، علي\nإخوانه: ناصر، بدر", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد عنده فهد ونورة\nنورة زوجها ناصر وعيالها: بدر، سعد", "سعد(فهد,نورة♀(بدر,سعد))", 0, 0),
            ("عيال عمي سعد: فهد، وليد\nعيال عمي فهد: سعد، ماجد\nجدي: محمد\nأبوي: عبدالله", "محمد(سعد(فهد,وليد),فهد(سعد,ماجد),عبدالله)", 0, 0),
            ("الفرع الأول: سالم\nالأبناء: محمد، خلفان", "سالم(محمد,خلفان)", 0, 0),
            ("فهد عنده سعد وناصر وبنت: نورة", "فهد(سعد,ناصر,نورة♀)", 0, 0),
            ("سعد\nعياله:\nفهد\nوليد\nفهد\nعياله:\nسعد\nبدر", "سعد(فهد(سعد,بدر),وليد)", 0, 0),
            ("عبدالله متزوج حصة\nخلف منها: ابراهيم، يوسف", "عبدالله(ابراهيم,يوسف)", 0, 1),
            ("فهد عنده ولد سماه سعد على جده", "فهد(سعد)", 0, 0),
            ("سعد عنده فهد وهيا من نورة، وبدر من ريم", "سعد(فهد,هيا♀,بدر)", 0, 0),
            ("سعد عنده ثلاث عيال، فهد ووليد ومحمد", "سعد(فهد,وليد,محمد)", 0, 0),
            ("سلسلة النسب:\nفهد بن سعد بن محمد\nعلي بن سعد بن محمد", "محمد(سعد(فهد,علي))", 0, 0),
            ("أبو محمد: سالم\nعياله: محمد، علي", "سالم(محمد,علي)", 0, 0),
            ("سعد\nفهد (بدر، سلطان)\nوليد (سعد)", "سعد(فهد(بدر,سلطان),وليد(سعد))", 0, 0),
            ("مطر\nخلف:\nسالم\nسيف", "مطر(سالم,سيف)", 0, 0),
            ("ماشاء الله\nسعد\nعياله: فهد، وليد", "سعد(فهد,وليد)", 0, 1),
            ("سعد\nعياله: فهد، وليد\nالفاتحة على روحهم", "سعد(فهد,وليد)", 0, 1),
            ("شجرة عائلة الهاجري 🌴\nسعد\nعياله: فهد، وليد", "سعد(فهد,وليد)", 0, 1),
            ("الجد سعد\nالفرع الأول: سالم\nالأبناء: محمد، خلفان\nالفرع الثاني: راشد\nالأبناء: سعد، سالم", "سعد(سالم(محمد,خلفان),راشد(سعد,سالم))", 0, 0),
            ("سعد بن محمد\nالفرع الأول\nسالم\nعياله: محمد، سعد\nالفرع الثاني\nراشد\nعياله: خلفان", "محمد(سعد(سالم(محمد,سعد),راشد(خلفان)))", 0, 2),
            ("عيال حمد: راشد وبنته نورة، فهد", "حمد(راشد(نورة♀),فهد)", 0, 0),
            ("راشد وبنته نورة", "راشد(نورة♀)", 0, 0),
            ("سعد بن فهد\nعياله:\nفهد\nعلي\nإخوانه:\nناصر\nبدر", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد عنده فهد وماجد من نورة وبدر وسلطان من ريم", "سعد(فهد,ماجد,بدر,سلطان)", 0, 0),
            ("عيال سعد من نورة: فهد وماجد، ومن ريم: بدر", "سعد(فهد,ماجد,بدر)", 0, 0),
        ])
    }

    func testArabic2() {
        check(.ar, [
            ("سعد\nأبوه: فهد\nعياله: ناصر، بدر", "فهد(سعد(ناصر,بدر))", 0, 0),
            ("سعد\nفهد\nوليد", "", 1, 0),
            ("سعد\nفهد (بدر، سلطان)\nوليد (ناصر، خالد)", "سعد(فهد(بدر,سلطان),وليد(ناصر,خالد))", 0, 0),
            ("مطر\nعياله: خلف\nخلف:\nسالم\nسيف", "مطر(خلف(سالم,سيف))", 0, 0),
            ("سعد\nأبوه فهد\nجده محمد\nعياله ناصر، بدر", "محمد(فهد(سعد(ناصر,بدر)))", 0, 0),
            ("سعد\nله ثلاثة أولاد وبنت:\n١ فهد\n٢ وليد\n٣ محمد\n٤ نورة\n\n١ فهد\nله: سعد، سلطان\n٢ وليد\nله: سعد، فهد", "سعد(فهد(سعد,سلطان),وليد(سعد,فهد),محمد,نورة♀)", 0, 0),
            ("الفرع الأول: سالم\nالأبناء: محمد، خلفان\nالأحفاد من محمد: سالم، حمدان\nالأحفاد من خلفان: سالم\n\nالفرع الثاني: حمدان\nالأبناء: سعيد، سالم\nالأحفاد من سعيد: حمدان", "سالم(محمد(سالم,حمدان),خلفان(سالم))", 1, 0),
            ("عيال عمي سعد: \nفهد، محمد، وليد\nعيال عمي فهد: \nسعد، ماجد\nجدي: محمد\nأبوي: عبدالله", "محمد(سعد(فهد,محمد,وليد),فهد(سعد,ماجد),عبدالله)", 0, 0),
            ("فارس بن محمد\nابوه محمد بن فارس\nجده فارس بن سالم\nاخوه سالم بن محمد\nعمه خالد بن فارس", "سالم(فارس(محمد(فارس,سالم),خالد))", 0, 0),
            ("سعد بن فهد\nإخوانه: ناصر، بدر\nأولاده: فهد، علي", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد أنجب من نورة: محمد وفهد", "سعد(محمد,فهد)", 0, 0),
            ("احفاد الجد سعيد\nمن ابنه علي : سعيد وراشد\nمن ابنه محمد : سعيد وعلي وفاطمة", "سعيد(علي(سعيد,راشد),محمد(سعيد,علي,فاطمة♀))", 0, 0),
            ("فهد عنده سعد وناصر وتوأم: علي وحسن", "فهد(سعد,ناصر,علي,حسن)", 0, 0),
            ("فهد عنده سعد وناصر وبنتين: نورة وهيا", "فهد(سعد,ناصر,نورة♀,هيا♀)", 0, 0),
            ("سعد عنده فهد وهيا وناصر من نورة، وبدر من ريم\nفهد عنده سعد", "سعد(فهد(سعد),هيا♀,ناصر,بدر)", 0, 0),
            ("سعد عنده فهد وهيا وناصر من نورة، وبدر من ريم", "سعد(فهد,هيا♀,ناصر,بدر)", 0, 0),
            ("سعد عنده فهد وهيا وناصر من نورة", "سعد(فهد,هيا♀,ناصر)", 0, 0),
            ("سعد عنده فهد وناصر من نورة وبدر وسلطان من ريم", "سعد(فهد,ناصر,بدر,سلطان)", 0, 0),
            ("فارس بن محمد\nاخوه سالم بن محمد", "محمد(فارس,سالم)", 0, 0),
            ("فارس بن محمد\nجده فارس بن سالم", "سالم(فارس(محمد(فارس)))", 0, 0),
            ("فارس بن محمد\nجده فارس بن سالم\nاخوه سالم بن محمد", "سالم(فارس(محمد(فارس,سالم)))", 0, 0),
            ("فارس بن محمد\nجده فارس\nاخوه سالم بن محمد", "فارس(محمد(فارس,سالم))", 0, 0),
            ("فارس بن محمد\nجده: فارس بن سالم\nاخوه: سالم", "سالم(فارس(محمد(فارس,سالم)))", 0, 0),
            ("فارس بن محمد\nجده: فارس\nاخوه: سالم", "فارس(محمد(فارس,سالم))", 0, 0),
            ("فارس بن محمد\nابوه محمد بن فارس\nاخوه سالم بن محمد", "فارس(محمد(فارس,سالم))", 0, 0),
            ("علي بن محمد\nجده فهد بن سالم\nاخوه سالم بن محمد", "سالم(فهد(محمد(علي,سالم)))", 0, 0),
            ("علي بن محمد\nجده فهد بن سالم\nاخوه سعد بن محمد\nعمه ناصر بن فهد", "سالم(فهد(محمد(علي,سعد),ناصر))", 0, 0),
            ("فارس بن محمد\nابوه محمد بن فارس\nاخوه سالم", "فارس(محمد(فارس,سالم))", 0, 0),
            ("علي بن محمد\nابوه محمد بن فهد\nاخوه سالم بن محمد", "فهد(محمد(علي,سالم))", 0, 0),
            ("علي بن محمد\nابوه: محمد بن فهد\nاخوانه: سالم، سعد", "فهد(محمد(علي,سالم,سعد))", 0, 0),
        ])
    }

    func testArabic3() {
        check(.ar, [
            ("عبدالله تزوج حصة\nخلف منها: ابراهيم، يوسف\nوتزوج منيرة\nخلف منها: سعد، هند", "عبدالله(ابراهيم,يوسف,سعد,هند♀)", 0, 2),
            ("عبدالله تزوج حصة\nخلف منها: ابراهيم، يوسف\nثم تزوج منيرة وخلف منها سعد وهند", "عبدالله(ابراهيم,يوسف,سعد,هند♀)", 0, 2),
            ("عبدالله تزوج حصة وخلف منها ابراهيم ويوسف\nوتزوج منيرة وخلف منها سعد وهند", "عبدالله(ابراهيم,يوسف,سعد,هند♀)", 0, 1),
            ("جدي الأول مبارك خلف: عيسى وجاسم\nالعم عيسى عياله مبارك وعلي", "مبارك(عيسى(مبارك,علي),جاسم)", 0, 0),
            ("جدي مبارك خلف عيسى وجاسم\nالعم عيسى عياله مبارك وعلي", "مبارك(عيسى(مبارك,علي),جاسم)", 0, 0),
            ("عيال عمي سعد: فهد، وليد\nعيال عمي فهد: سعد، ماجد", "", 1, 0),
            ("فهد عنده سعد وناصر ومن البنات: نورة وهيا", "فهد(سعد,ناصر,نورة♀,هيا♀)", 0, 0),
            ("الجد: هزاع\nالأب: زايد\nالأبناء: هزاع، خليفة\nالجد: هزاع\nالأب: طحنون\nالأبناء: هزاع", "هزاع(زايد(هزاع,خليفة),طحنون(هزاع))", 0, 0),
            ("بدر بن فهد بن سعد\nوله: فهد، سعد\nأخوه سعد بن فهد بن سعد\nوله: فهد\nعمه ناصر بن سعد\nوله: سعد، فهد", "سعد(فهد(بدر(فهد,سعد),سعد(فهد)),ناصر(سعد,فهد))", 0, 0),
            ("سعد تزوج نورة وخلف منها محمد وفهد", "سعد(محمد,فهد)", 0, 0),
            ("عيال عمي سعد: خالد، وليد\nعيال عمي فهد: سعد، ماجد", "", 1, 0),
            ("عيال عمي سعد: فهد، وليد\nعيال عمي ناصر: سعد، ماجد", "", 1, 0),
            ("عيال عمي سعد: خالد، وليد\nعيال عمي فهد: بدر، ماجد", "", 1, 0),
            ("أحفاد سعد: فهد، نورة\nأبناء سعد: محمد، علي\nأبناء محمد: فهد\nأبناء علي: نورة", "سعد(محمد(فهد),علي(نورة♀))", 0, 0),
            ("عبدالله تزوج حصة وخلف منها:\nابراهيم\nيوسف\nوتزوج منيرة وخلف منها:\nسعد\nهند", "عبدالله(ابراهيم,يوسف,سعد,هند♀)", 0, 0),
            ("فهد بن سعد\nأبناء ناصر: سعد ومحمد", "ناصر(سعد(فهد),محمد)", 0, 0),
            ("راشد بن محمد المطوع\nسالم\nخالد", "محمد(راشد)", 1, 0),
            ("اولاد: خالد بن عبدالعزيز\nعبدالعزيز، تركي، بندر، سارة\nاولاد: عبدالعزيز بن خالد\nخالد، محمد\nاولاد: تركي بن خالد\nخالد", "عبدالعزيز(خالد(عبدالعزيز(خالد,محمد),تركي(خالد),بندر,سارة♀))", 0, 0),
            ("الجد: حمود\nالأبناء: سليمان، حماد، عايض\nأبناء سليمان: حمود، بدر\nأبناء حماد: حمود، سليمان\nأبناء عايض: لا يوجد\nأحفاد سليمان من حمود: سليمان، وليد", "حمود(سليمان(حمود(سليمان,وليد),بدر),حماد(حمود,سليمان),عايض)", 0, 0),
            ("مطر بن سالم\nخلف: سالم، سيف", "سالم(مطر(سالم,سيف))", 0, 0),
            ("مطر: خلف، سالم\nخلف: سالم، سيف", "مطر(خلف(سالم,سيف),سالم)", 0, 0),
            ("أحفاد سعد من نورة: محمد، علي", "", 1, 0),
            ("سعد بن فهد\nأولاد: محمد، علي\nأولاد محمد: سعد", "فهد(سعد(محمد(سعد),علي))", 0, 0),
            ("سعيد\nالابن الأكبر: محمد\nالابن الثاني: مفرح\nاحفاد سعيد من محمد: سعيد، علي، شايع\nاحفاد سعيد من مفرح: سعيد، ظافر", "سعيد(محمد(سعيد,علي,شايع),مفرح(سعيد,ظافر))", 0, 0),
            ("سعد بن فهد\nعياله: فهد، علي\nإخوانه:\nناصر\nبدر", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد بن فهد\nعياله:\nفهد\nعلي\nإخوانه: ناصر، بدر", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد بن فهد\nإخوانه:\nناصر\nبدر\nعياله:\nفهد\nعلي", "فهد(سعد(فهد,علي),ناصر,بدر)", 0, 0),
            ("سعد بن محمد\nالفرع الأول\nسالم\nعياله: محمد، سعد\nالفرع الثاني\nراشد\nعياله: محمد", "محمد(سعد(سالم(محمد,سعد),راشد(محمد)))", 0, 2),
            ("سعد عنده فهد من نورة", "سعد(فهد)", 0, 0),
            ("عبدالله تزوج نورة وعنده منها فهد", "عبدالله(فهد)", 0, 0),
        ])
    }

    func testArabic4() {
        check(.ar, [
            ("أبناء سعد من نورة\nفهد\nعلي\nأبناء سعد من ريم\nبدر", "سعد(فهد,علي,بدر)", 0, 0),
            ("ناصر عياله من نورة\nفهد\nعلي", "ناصر(فهد,علي)", 0, 0),
            ("أحفاد سعيد:\nمن ابنه علي: سعيد وراشد\nمن ابنه محمد: سعيد وعلي وفاطمة", "سعيد(علي(سعيد,راشد),محمد(سعيد,علي,فاطمة♀))", 0, 0),
            ("أحفاد سعيد\nسالم\nراشد", "", 1, 0),
            ("أحفاد الجد سعيد\nسالم\nراشد", "", 1, 0),
            ("أبناء الجد سعيد: علي ومحمد\nأبناء علي: سعيد", "سعيد(علي(سعيد),محمد)", 0, 0),
            ("عيال جدي سعد: فهد وناصر\nفهد عنده سعد", "سعد(فهد(سعد),ناصر)", 0, 0),
        ])
    }

    func testTurkish1() {
        check(.tr, [
            ("Dedem Yakup\nMehmet amcam, onun oğlu Can\nKemal amcam, onun oğlu Ali", "Yakup(Mehmet(Can),Kemal(Ali))", 0, 0),
            ("Kazımın çocukları Recep ve Şaban. Recepin çocukları Ali ve Can. Şabanın çocukları Veli ve Umut.", "Kazım(Recep(Ali,Can),Şaban(Veli,Umut))", 0, 0),
            ("Dedem Yakup\nMehmet amcam: Kemal, Selin", "Yakup(Mehmet(Kemal,Selin♀))", 0, 0),
            ("Nurinin büyük oğlu Salih küçük oğlu Hakan", "Nuri(Salih,Hakan)", 0, 0),
            ("Dedem Veli'nin 2 çocuğu oldu. Sırasıyla Ali, Hasan\nAli'nin oğlu Veli", "Veli(Ali(Veli),Hasan)", 0, 0),
            ("Ömer\n Elif - Mehmet ile evli\n Ali", "Ömer(Elif♀,Ali)", 0, 1),
            ("Hüseyin\n   Rıza\n      Hasan\n    Mehmet\n      Ayşe", "Hüseyin(Rıza(Hasan),Mehmet(Ayşe♀))", 0, 0),
            ("Dedem Hüseyin\nAmcam Mehmet\nAmcamın oğlu Hüseyin", "Hüseyin(Mehmet(Hüseyin))", 0, 0),
            ("Dedem Mustafa babam Ömer", "Mustafa(Ömer)", 0, 0),
            ("Dedem Yakup\nDedemin çocukları Harun Mehmet Kemal", "Yakup(Harun,Mehmet,Kemal)", 0, 0),
            ("Dedem Yakup\nAmcam Mehmet (Kemal, Selin)", "Yakup(Mehmet(Kemal,Selin♀))", 0, 0),
            ("Ömer'in çocukları Elif ve Can'dır.\nElif'in çocuğu yoktur.", "Ömer(Elif♀,Can)", 0, 0),
            ("Mustafa 1928 Sivas doğumlu\nOğlu Ömer sağ", "Mustafa(Ömer)", 0, 0),
            ("Hasanın çocukları Ali, Veli\nAlinin oğlu Hasan, kızı Ece", "Hasan(Ali(Hasan,Ece♀),Veli)", 0, 0),
            ("Mustafa'nın çocukları ve torunları\nAli: Can, Ece\nVeli: Mustafa", "Mustafa(Ali(Can,Ece♀),Veli(Mustafa))", 0, 0),
            ("1) Mustafa\n1a) Ali\n1b) Veli", "Mustafa(Ali,Veli)", 0, 0),
            ("I. Ali\nII. Veli\nIII. Can", "", 1, 0),
            ("Hasan'ın çocukları Ramazan, Ali\nRamazanın çocuğu yok", "Hasan(Ramazan,Ali)", 0, 0),
            ("Dede: Hasan\n1. kol: Ali\nÇocukları: Can, Hasan\n2. kol: Veli\nÇocukları: Ece", "Hasan(Ali(Can,Hasan),Veli(Ece♀))", 0, 0),
            ("Hasan (Ali, Veli)\nAli (Hasan)\nVeli (Can, Ece)", "Hasan(Ali(Hasan),Veli(Can,Ece♀))", 0, 0),
            ("Ali\nBabası: Hasan\nÇocukları: Can, Cem\nKardeşleri: Veli, Nuri", "Hasan(Ali(Can,Cem),Veli,Nuri)", 0, 0),
            ("Hasan oğlu Ali\nÇocukları: Can, Hasan\nKardeşleri: Veli, Nuri", "Hasan(Ali(Can,Hasan),Veli,Nuri)", 0, 0),
            ("Ali\nBabası: Hasan\nÇocukları: Can, Cem", "Hasan(Ali(Can,Cem))", 0, 0),
            ("Ali Kaya\nBabası Hasan\nDedesi Mehmet\nÇocukları Can, Cem", "Mehmet(Hasan(Ali Kaya(Can,Cem)))", 0, 0),
            ("Hasan\nAli (Can, Cem)\nVeli (Ece)", "Hasan(Ali(Can,Cem),Veli(Ece♀))", 0, 0),
            ("Recepin çocukları Ali ve Can. Şabanın çocukları Veli ve Umut.", "", 1, 0),
            ("Recep'in çocukları Ali ve Can. Şaban'ın çocukları Veli ve Umut.", "", 1, 0),
            ("Recepin çocukları Ali ve Can.\nŞabanın çocukları Veli ve Umut.", "", 1, 0),
            ("Kazımın çocukları Recep ve Veli. Recepin çocukları Ali ve Can. Velinin çocukları Hasan ve Umut.", "Kazım(Recep(Ali,Can),Veli(Hasan,Umut))", 0, 0),
            ("Dedem Yakup\nAmcam Mehmet: Kemal, Selin", "Yakup(Mehmet(Kemal,Selin♀))", 0, 0),
        ])
    }

    func testTurkish2() {
        check(.tr, [
            ("Dedem Yakup\nAmcam: Mehmet, Kemal", "Yakup(Mehmet,Kemal)", 0, 0),
            ("Dedem Yakup\nMehmet amcam (öğretmen)\nKemal amcam: 3 çocuğu var", "Yakup(Mehmet,Kemal)", 0, 0),
            ("Hasan\nElif Mehmet ile evli\nCan", "", 1, 1),
            ("Hüseyin ile Döndü evlendi. Çocukları: Ali, Can", "Hüseyin(Ali,Can)", 0, 1),
            ("Hüseyin Döndü ile evlendi. Çocukları: Ali, Can", "Hüseyin(Ali,Can)", 0, 1),
            ("Dedem Hüseyin\nAmcam Mehmet\nAmcamın oğlu Hüseyin\nAmcamın kızı Ece\nAmcam Ali\nAmcamın oğlu Can", "Hüseyin(Mehmet(Hüseyin,Ece♀),Ali(Can))", 0, 0),
            ("Dedem Hüseyin\nAmcalarım Mehmet, Ali\nAmcamın oğlu Can", "Hüseyin(Mehmet,Ali)", 1, 0),
            ("1) Mustafa\n1.a) Ali\n1.b) Veli\n2) Hasan", "", 1, 0),
            ("Mustafa'nın çocukları ve torunları:\nAli: Can, Ece\nVeli: Mustafa", "Mustafa(Ali(Can,Ece♀),Veli(Mustafa))", 0, 0),
            ("Mehmet'in büyük oğlu Ali, ortanca oğlu Can küçük kızı Ece", "Mehmet(Ali,Can,Ece♀)", 0, 0),
            ("Hasan oğlu Ali\nAli kızı Ece", "Hasan(Ali(Ece♀))", 0, 0),
            ("Babam Kemal annem Fatma", "Kemal", 0, 1),
            ("Mustafa Sivas doğumlu\nOğlu Ömer evli", "Mustafa(Ömer)", 0, 0),
            ("Dedem Yakup\nMehmet amcam (öğretmen)\nKemal amcam vefat etti", "Yakup(Mehmet,Kemal)", 0, 0),
            ("Emre\nBabası: Kemal\nÇocukları: Emre, Murat", "Kemal(Emre,Murat)", 1, 0),
            ("Babası: Kemal\nDedesi: Hasan\nÇocukları: Emre, Murat", "Hasan(Kemal(Emre,Murat))", 0, 0),
            ("Dedem İsa\nbabam Musa\nannem Meryem\nabim Yahya\nablam Zehra\nben Harun\nküçük kardeşim İshak\nabimin çocukları: Yakup, Yusuf\nablamın çocukları: Lokman", "İsa(Musa(Yahya(Yakup,Yusuf),Zehra♀(Lokman),Harun,İshak))", 0, 0),
            ("babam ahmet\namcam mehmet\nhalam ayşe\ndedem hüseyin\nben ali\nkardeşim hüseyin\nmehmet amcamın çocukları hüseyin ve fatma\nayşe halamın oğlu ahmet", "Hüseyin(Ahmet(Ali,Hüseyin),Mehmet(Hüseyin,Fatma♀),Ayşe♀(Ahmet))", 0, 0),
            ("Benim adım Emre. Babam Mustafa, dedem Emrullah. Amcalarım Selim ve Tahir. Halam Nuriye. Selimin oğlu Emrullah, Tahirin kızları Sevgi ve Seda. Kardeşlerim Emrullah ve Melek.", "Emrullah(Mustafa(Emre,Emrullah,Melek),Selim(Emrullah),Tahir(Sevgi♀,Seda♀),Nuriye♀)", 0, 0),
            ("Mustafa Demir'in oğlu Ali Demir'dir. Ali Demir'in Mustafa, Hüseyin ve Gülsüm adında üç çocuğu vardır. Hüseyin'in çocukları Ali ve Merve'dir. Mustafa'nın çocuğu yoktur.", "Mustafa Demir(Ali Demir(Mustafa,Hüseyin(Ali,Merve♀),Gülsüm♀))", 0, 0),
            ("Ali Demir'in Mustafa, Hüseyin ve Gülsüm adında üç çocuğu vardır.", "Ali Demir(Mustafa,Hüseyin,Gülsüm♀)", 0, 0),
            ("Ali Demir'in çocukları Mustafa, Hüseyin. Hüseyin'in çocukları Ali ve Merve'dir. Mustafa'nın çocuğu yoktur.", "Ali Demir(Mustafa,Hüseyin(Ali,Merve♀))", 0, 0),
            ("1) Ali\n 1a) Bekir\n  1a1) Ali\n  1a2) Seda\n 1b) Cemil\n  1b1) Ali", "Ali(Bekir(Ali,Seda♀),Cemil(Ali))", 0, 0),
            ("Mehmet\n1a) Ali\n1b) Veli", "Mehmet(Ali,Veli)", 0, 0),
            ("Nurinin ilk çocuğu Salih ikinci çocuğu Ece üçüncü çocuğu Hakan\nSalihin tek çocuğu Nuri", "Nuri(Salih(Nuri),Ece♀,Hakan)", 0, 0),
            ("Nurinin torunu Berk, Salihin oğlu\nNurinin çocukları Salih ve Hakan\nSalihin diğer oğlu Nuri", "Nuri(Salih(Berk,Nuri),Hakan)", 0, 0),
            ("Cemal dedem 1935 yılında doğdu 2001 de vefat etti\nEşi Nazmiye\nÇocukları Erol Erdal ve Emel\nErolun oğlu Cemal 1985 doğumlu\nErdalın kızı Nazmiye 1990 doğumlu, oğlu Cemal 1993 doğumlu\nEmelin çocukları Pınar ile Barış", "Cemal(Erol(Cemal),Erdal(Nazmiye♀,Cemal),Emel♀(Pınar♀,Barış))", 0, 1),
            ("Hayrullahın çocukları zeki metin ali rıza\nzekinin çocukları hayrullah pelin\nmetinin çocuğu yok\nali rızanın çocukları hayrullah metehan", "Hayrullah(Zeki(Hayrullah,Pelin♀),Metin,Ali Rıza(Hayrullah Metehan))", 0, 0),
            ("Salih'in çocukları Nuri, Kamil ve Yaşar'dır.\nYaşar'ın tek çocuğu Ömer'dir.\nÖmer'in de bir kızı var, adı Zeynep.", "Salih(Nuri,Kamil,Yaşar(Ömer(Zeynep♀)))", 0, 0),
            ("Dedem Ramazan (1915-1988) babaannem Elmas\nçocukları\n1 Şaban 1938\n2 Recep 1941 (2015 vefat)", "Ramazan(Şaban,Recep)", 0, 0),
        ])
    }

    func testTurkish3() {
        check(.tr, [
            ("Dedem Salih 1932 yılında Rize'de doğdu. Sevda ile evlendi. Nuri, Kamil ve Yaşar adında 3 oğlu oldu. Nuri'nin çocukları Salih ve Hakan.", "Salih(Nuri(Salih,Hakan),Kamil,Yaşar)", 0, 1),
            ("Hüseyin\nAli Sevim'le evlendi, Cem ve Ceyda oldu.", "Ali(Cem,Ceyda♀)", 1, 1),
            ("Dedem Hüseyin\nAmcam Mehmet\nAmcamın oğlu Hüseyin\nAmcamın kızı Ece\nAmcam Ali\nAmcamın oğlu Can\nHalam Ayşe\nHalamın oğlu Cem\nAmcalarımın çocukları Efe, Su", "Hüseyin(Mehmet(Hüseyin,Ece♀),Ali(Can),Ayşe♀(Cem))", 1, 0),
            ("Dedem Ramazan babaannem Elmas\nçocukları\n1 Şaban\n2 Recep", "Ramazan(Şaban,Recep)", 0, 0),
            ("Dedem Ramazan (1915-1988) babaannem Elmas\nçocukları\nŞaban\nRecep", "Ramazan(Şaban,Recep)", 0, 0),
            ("Dedem Ramazan\nçocukları\n1 Şaban\n2 Recep", "Ramazan(Şaban,Recep)", 0, 0),
            ("Dedem Cemal\nÇocukları Erol Erdal ve Emel\nErolun oğlu Cemal", "Cemal(Erol(Cemal),Erdal,Emel♀)", 0, 0),
            ("Hayrullahın çocukları zeki metin ali rıza", "Hayrullah(Zeki,Metin,Ali Rıza)", 0, 0),
            ("Hayrullahın çocukları Zeki Metin Ali Rıza\nali rızanın oğlu Can", "Hayrullah(Zeki,Metin,Ali Rıza(Can))", 0, 0),
            ("Dedem Ramazan\nçocukları\n1 Şaban 1938\n2 Recep 1941", "Ramazan(Şaban,Recep)", 0, 0),
            ("Dedem Ramazan\nçocukları\n1 Şaban 1938\n2 Recep 1941 (2015 vefat)", "Ramazan(Şaban,Recep)", 0, 0),
            ("Ramazan\nçocukları\n1 Şaban 1938\n2 Recep 1941 (2015 vefat)", "Ramazan(Şaban,Recep)", 0, 0),
            ("Dedem Ramazan (1915-1988)\nçocukları\n1 Şaban 1938\n2 Recep 1941", "Ramazan(Şaban,Recep)", 0, 0),
            ("Cemal'in çocukları Erol Erdal ve Emel\nErolun oğlu Cemal", "Cemal(Erol(Cemal),Erdal,Emel♀)", 0, 0),
            ("Cemal'in çocukları Erol Erdal\nErolun oğlu Cemal", "Cemal(Erol(Cemal),Erdal)", 0, 0),
            ("Dedem Cemal\nÇocukları Erol Erdal\nErolun oğlu Cemal", "Cemal(Erol(Cemal),Erdal)", 0, 0),
            ("Emre\nBabam Kemal\nDedem Hasan\nAmcam Ali\nKardeşim Can", "Hasan(Kemal(Emre,Can),Ali)", 0, 0),
            ("Ali\nBabası Hasan\nDedesi Mehmet\nKardeşi Can\nAmcası Veli\nAmcasının oğlu Ali", "Mehmet(Hasan(Ali,Can),Veli(Ali))", 0, 0),
            ("Berk oğlu Salih", "Berk(Salih)", 0, 0),
            ("Berk bin Salih\nNurinin çocukları Salih ve Hakan\nSalihin oğlu Nuri", "Nuri(Salih(Berk,Nuri),Hakan)", 0, 0),
            ("Nurinin torunu Berk\nNurinin çocukları Salih ve Hakan\nSalihin oğlu Nuri", "Nuri(Salih(Nuri),Hakan)", 1, 0),
            ("Dedem Kazım, babam Recep, amcam Şaban. Kardeşlerim Ali, Kazım. Ben Can.", "Kazım(Recep(Ali,Kazım,Can),Şaban)", 0, 0),
            ("Dedem Kazım, babam Recep, amcam Şaban. Şaban amcamın çocukları Umut, Veli. Kardeşlerim Ali, Kazım. Ben Can.", "Kazım(Recep(Ali,Kazım,Can),Şaban(Umut,Veli))", 0, 0),
            ("Dedem Kazım\nbabam Recep\namcam Şaban\nŞaban amcamın çocukları Umut, Veli\nKardeşlerim Ali, Kazım\nBen Can", "Kazım(Recep(Ali,Kazım,Can),Şaban(Umut,Veli))", 0, 0),
            ("Dedemin adı Cevdet\nBabamın adı Rıfat\nBenim adım Can", "Cevdet(Rıfat(Can))", 0, 0),
            ("Dedenin adı Cevdet\nçocukları Rıfat ve Hamdi", "Cevdet(Rıfat,Hamdi)", 0, 0),
            ("Oğulları İdris ve Yunus. İdris 1950 doğumlu, Yunus 1955 doğumlu", "", 1, 0),
            ("Musa\nOğulları İdris ve Yunus\nİdris 1950 doğumlu, Yunus 1955 doğumlu\nİdrisin çocukları Musa, Esma", "Musa(İdris(Musa,Esma♀),Yunus)", 0, 0),
            ("Musa\nOğulları İdris ve Yunus\nİdris 1950 doğumlu\nYunus 1955 doğumlu\nİdrisin çocukları Musa, Esma", "Musa(İdris(Musa,Esma♀),Yunus)", 0, 0),
            ("Ali Sevim'le evlendi, Cem ve Ceyda oldu", "Ali(Cem,Ceyda♀)", 0, 1),
        ])
    }

    func testTurkish4() {
        check(.tr, [
            ("Ali Sevim'le evlendi\nÇocukları Cem ve Ceyda", "Ali(Cem,Ceyda♀)", 0, 1),
            ("Kurucu: Mehmet\n1. kuşak: Ali, Osman\n2. kuşak: Alinin çocukları Mehmet, Hatice. Osmanın çocukları Mehmet, Salih", "Mehmet(Ali(Mehmet,Hatice♀),Osman(Mehmet,Salih))", 0, 0),
            ("Seda evli 2 çocuk\n  Kaan\n  Defne", "Seda(Kaan,Defne♀)", 0, 0),
            ("Hüseyin evli 2 çocuğu var Kemal, Orhan", "Hüseyin(Kemal,Orhan)", 0, 0),
            ("Molla Kasım'ın oğulları Derviş Ali ve Derviş Veli\nDerviş Ali'nin oğlu Kasım", "Molla Kasım(Derviş Ali(Kasım),Derviş Veli)", 0, 0),
            ("Dedem Cemal\nÇocukları Elif Naz ve Kerem\nKerem'in oğlu Can", "Cemal(Elif Naz♀,Kerem(Can))", 0, 0),
            ("Dedem Cemal\nÇocukları Mustafa Emre ve Kerem\nMustafa Emre'nin oğlu Can", "Cemal(Mustafa Emre(Can),Kerem)", 0, 0),
            ("Hayrullahın çocukları zeki metin ali rıza\nzekinin çocukları hayrullah pelin\nali rızanın çocukları hayrullah metehan", "Hayrullah(Zeki(Hayrullah,Pelin♀),Metin,Ali Rıza(Hayrullah Metehan))", 0, 0),
            ("dedem ismail vefat 1980 babam yasar vefat 2015 ben ismail 1975 kardesim hulya 1978 benim cocuklar yasar ve defne hulyanin oglu efe", "İsmail(Yasar(İsmail(Yasar,Defne♀),Hulya♀(Efe)))", 0, 0),
            ("Ali amcamın çocukları: Hasan, Can\nHasan amcamın çocukları: Ali, Ece", "", 1, 0),
            ("Rıza Tekin'in torunu Hüseyin Tekin\nRıza Tekin oğlu Bilal Tekin\nBilal Tekin oğlu Hüseyin Tekin", "Rıza Tekin(Bilal Tekin(Hüseyin Tekin))", 0, 0),
            ("İletildi\nDedem Hüseyin\nÇocukları Ali Osman Gülten\nAli nin çocukları Cem Ceyda\nOsman nın çocukları Berna Kerem", "Hüseyin(Ali(Cem,Ceyda♀),Osman(Berna♀,Kerem),Gülten♀)", 0, 1),
            ("Salihin torunları Hakan ve Dilek\nSalihin oğlu Nuri\nNurinin oğlu Hakan\nSalihin oğlu Kamil\nKamilin kızı Dilek", "Salih(Nuri(Hakan),Kamil(Dilek♀))", 0, 0),
            ("Nurinin torunu Berk, Salihin oğlu\nNurinin çocukları Salih ve Hakan", "Nuri(Salih(Berk),Hakan)", 0, 0),
            ("Dedem Hüseyin\nÇocukları Ali Osman Gülten", "Hüseyin(Ali Osman,Gülten♀)", 0, 0),
            ("Dedem Hüseyin\nÇocukları Ali Osman Gülten\nAli Osman'ın oğlu Can", "Hüseyin(Ali Osman(Can),Gülten♀)", 0, 0),
            ("Salih oğlu Berk\nNurinin çocukları Salih ve Hakan", "Nuri(Salih(Berk),Hakan)", 0, 0),
            ("Salih'in oğlu Berk\nNuri'nin çocukları Salih ve Hakan", "Nuri(Salih(Berk),Hakan)", 0, 0),
            ("Berk, Salih'in oğlu\nNuri'nin çocukları Salih ve Hakan", "Nuri(Salih(Berk),Hakan)", 0, 0),
            ("Hüseyin Kurt'un torunları: Cem, Ceyda, Berna\nHüseyin Kurt'un çocukları: Ali, Osman\nCem ve Ceyda Ali'nin çocukları\nBerna Osman'ın kızı", "Hüseyin Kurt(Ali(Cem,Ceyda♀),Osman(Berna♀))", 0, 0),
            ("Hasan oğlu Ali\nÇocukları:\nCan\nHasan\nKardeşleri:\nVeli\nNuri", "Hasan(Ali(Can,Hasan),Veli,Nuri)", 0, 0),
        ])
    }


    /// Only grandsons are named: whoever types the name of their father has them below their grandfather.
    func testFatherOfGrandsonsIsTyped() {
        for (l, text, name, wanted) in [(Language.ar, "أحفاد سعيد\nسالم\nراشد", "علي", "سعيد(علي(سالم,راشد))"), (.tr, "Hasan'ın torunları: Can, Cem", "Ali", "Hasan(Ali(Can,Cem))")] {
            let f = empty(l); var p = ImportProposal(text: text, into: f), e = FamilyEditor(f)
            guard let q = p.questions.first else { XCTFail(text); continue }
            XCTAssertTrue(q.allowsNewFather); p.answer(q.id, .childOfNew(name)); XCTAssertEqual(p.questions.count, 0, text); XCTAssertNoThrow(try p.apply(to: &e)); XCTAssertEqual(shape(e.family), wanted)
        }
    }
}
