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

    /// Spoken and unusual ones, written later.
    func testSpokenArabic1() {
        check(.ar, [
            ("السلام عليكم\nهذي أسماء العايلة\nجدنا الكبير مرزوق رحمه الله\nخلف ثلاثة: عوض وعايض ومعيض\nعوض عنده مرزوق وسالم وبنت اسمها جواهر\nعايض ما عنده عيال\nمعيض عنده ولد واحد عوض\nمرزوق ولد عوض عنده تركي ومشاري", "مرزوق(عوض(مرزوق(تركي,مشاري),سالم,جواهر♀),عايض,معيض(عوض))", 0, 2),
            ("عائلة الشمري\nمشعل\n  نواف\n    مشعل\n    فواز\n  ممدوح\n    نواف\n    عبدالعزيز", "مشعل(نواف(مشعل,فواز),ممدوح(نواف,عبدالعزيز))", 0, 1),
            ("١. حميد بن راشد\nأولاده: راشد، سيف، محمد (متوفي)\n٢. راشد بن حميد\nأولاده: حميد، عبدالله\n٣. سيف بن حميد\nأولاده: حميد، ماجد، موزة", "راشد(حميد(راشد(حميد,عبدالله),سيف(حميد,ماجد,موزة♀),محمد))", 0, 0),
            ("انا اسمي طلال وابوي بندر وجدي طلال وعمامي سعود وفيصل واخواني عبدالله ونايف واختي لطيفة\nسعود عنده طلال وبدر", "طلال(بندر(طلال,عبدالله,نايف,لطيفة♀),سعود(طلال,بدر),فيصل)", 0, 0),
            ("يعقوب يوسف العنزي\nأبناءه\nيوسف\nداوود\nصالح\nأبناء يوسف\nيعقوب\nعيسى\nأبناء داوود\nيعقوب", "يوسف(يعقوب(يوسف(يعقوب,عيسى),داوود(يعقوب),صالح))", 0, 0),
            ("جدنا الكبير مرزوق\nخلف ثلاثة: عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("مرزوق\nخلف ثلاثة: عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("مرزوق\nخلف ثلاثة عيال: عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("مرزوق خلف عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("مرزوق خلف ثلاثة عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("مرزوق عنده ثلاثة: عوض وعايض ومعيض", "مرزوق(عوض,عايض,معيض)", 0, 0),
            ("يعقوب يوسف العنزي\nأبناؤه\nيوسف\nداوود", "يوسف(يعقوب(يوسف,داوود))", 0, 0),
            ("يعقوب يوسف العنزي\nأبناؤه:\nيوسف\nداوود", "يوسف(يعقوب(يوسف,داوود))", 0, 0),
            ("يعقوب\nأبناءه\nيوسف\nداوود", "يعقوب(يوسف,داوود)", 0, 0),
            ("يعقوب يوسف العنزي\nأبناؤه: يوسف، داوود", "يوسف(يعقوب(يوسف,داوود))", 0, 0),
            ("احنا اربع اخوان: طلال ونايف وبدر وانا فهد\nابونا سعد", "سعد(طلال,نايف,بدر,فهد)", 0, 0),
            ("أبوي سعد\nاحنا اربعة: طلال ونايف وبدر وفهد", "سعد(طلال,نايف,بدر,فهد)", 0, 0),
            ("رأس العائلة: سعد\nأبناؤه: فهد، بدر", "سعد(فهد,بدر)", 0, 0),
            ("المؤسس: سعد\nأبناؤه: فهد، بدر", "سعد(فهد,بدر)", 0, 0),
            ("سعد\nأكبرهم فهد ثم بدر ثم ناصر", "سعد(فهد,بدر,ناصر)", 0, 0),
            ("سالم محمد\nأبناؤه: خالد، راشد", "محمد(سالم(خالد,راشد))", 0, 0),
            ("سعد محمد فهد\nعياله: خالد، راشد", "فهد(محمد(سعد(خالد,راشد)))", 0, 0),
            ("سعد العتيبي\nأبناؤه: خالد، راشد", "سعد(خالد,راشد)", 0, 0),
            ("أبوي سعد\nاخواني: طلال ونايف", "سعد(طلال,نايف)", 0, 0),
            ("أبوي سعد\nاخواني طلال ونايف وبدر", "سعد(طلال,نايف,بدر)", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenArabic2() {
        check(.ar, [
            ("اخواني طلال ونايف وبدر\nأبوي سعد", "سعد(طلال,نايف,بدر)", 0, 0),
            ("ابونا سعد", "سعد", 0, 0),
            ("ابونا سعد واعمامنا فهد وبدر وجدنا ناصر", "ناصر(سعد,فهد,بدر)", 0, 0),
            ("سعد\nأكبرهم فهد، بدر، ناصر", "سعد(فهد,بدر,ناصر)", 0, 0),
            ("سعد\nالأكبر فهد ثم بدر", "سعد(فهد,بدر)", 0, 0),
            ("سعد\nعياله ثلاثة\nأكبرهم فهد ثم بدر ثم ناصر", "سعد(فهد,بدر,ناصر)", 0, 0),
            ("سعد\nعياله: فهد، بدر\nأكبرهم فهد", "سعد(فهد,بدر)", 0, 0),
            ("مؤسس العائلة: سعد\nأبناؤه: فهد، بدر", "سعد(فهد,بدر)", 0, 0),
            ("جد العائلة: سعد\nأبناؤه: فهد، بدر", "سعد(فهد,بدر)", 0, 0),
            ("هلا والله هذي شجرتنا\nالجد الأول: دغيم\nابنه الوحيد: فلاح\nفلاح جاب ٤ عيال: دغيم، مطلق، بندر، سعود\nدغيم توفى صغير\nمطلق عياله فلاح وعبدالإله\nبندر عنده بس بنات: ريم ولمى\nسعود عنده فلاح", "دغيم(فلاح(دغيم,مطلق(فلاح,عبدالإله),بندر(ريم♀,لمى♀),سعود(فلاح)))", 0, 1),
            ("آل بو ناصر\nناصر بن علي بن ناصر\nأبناؤه خمسة\n1 علي\n2 حسين\n3 جاسم\n4 عباس\n5 زينب\nعلي بن ناصر\nأبناؤه\n1 ناصر\n2 محمود", "ناصر(علي(ناصر(علي(ناصر,محمود),حسين,جاسم,عباس,زينب♀)))", 0, 1),
            ("جدي محمد عنده زوجتين\nمن الأولى: خالد وعلي\nمن الثانية: سلمان ومنى\nخالد عنده محمد\nعلي عنده محمد وسارة", "محمد(خالد(محمد),علي(محمد,سارة♀),سلمان,منى♀)", 0, 0),
            ("سالم المري\n  ├ حمد\n  │   ├ سالم\n  │   └ جابر\n  └ راشد\n      └ سالم", "سالم المري(حمد(سالم,جابر),راشد(سالم))", 0, 0),
            ("عمي ناصر عنده فيصل وتركي، وعمي سعد ما تزوج، وابوي خالد عنده انا ماجد واخوي ناصر واختي العنود، وجدي ناصر بن فيصل", "فيصل(ناصر(ناصر(فيصل,تركي),سعد,خالد(ماجد,ناصر,العنود♀)))", 0, 0),
            ("عمر بن سالم الكثيري\nأبناؤه: سالم وأحمد وعوض\nسالم بن عمر خلف: عمر وعبدالله\nأحمد بن عمر خلف: عمر", "سالم(عمر(سالم(عمر,عبدالله),أحمد(عمر),عوض))", 0, 0),
            ("عمر بن سالم\nأبناؤه: سالم وأحمد وعوض\nسالم بن عمر عياله: عمر وعبدالله", "سالم(عمر(سالم(عمر,عبدالله),أحمد,عوض))", 0, 0),
            ("عمر بن سالم\nأبناؤه: سالم وأحمد وعوض\nسالم بن عمر: عمر وعبدالله", "سالم(عمر(سالم(عمر,عبدالله),أحمد,عوض))", 0, 0),
            ("محمد - ٣ عيال\n١- سالم\n٢- علي العم", "محمد(سالم,علي العم)", 0, 0),
            ("سالم خلف\nمطر\nراشد\n\nسيف خلف\nسالم\nمطر", "سيف(سالم(مطر,راشد),مطر)", 0, 0),
            ("محمد: ٣ عيال\n١- سالم: محمد، علي\n٢- علي", "محمد(سالم(محمد,علي),علي)", 0, 0),
            ("محمد - ٣ عيال\n١- سالم\n٢- علي", "محمد(سالم,علي)", 0, 0),
            ("محمد عنده ٣ عيال\n١- سالم - عياله محمد، علي\n٢- علي", "محمد(سالم(محمد,علي),علي)", 0, 0),
            ("جدنا الكبير: مطر بن سالم\nخلف ٣ عيال و بنتين\nسالم ، سيف ، عبيد ، موزة ، عوشة", "سالم(مطر(سالم,سيف,عبيد,موزة♀,عوشة♀))", 0, 0),
            ("محمد - ٣ عيال\nسالم\nعلي", "محمد(سالم,علي)", 0, 0),
            ("محمد: ثلاثة أبناء\nسالم\nعلي", "محمد(سالم,علي)", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenArabic3() {
        check(.ar, [
            ("عمي ناصر عنده فيصل وتركي\nوعمي سعد ما تزوج\nوابوي خالد عنده انا ماجد واخوي ناصر واختي العنود\nوجدي ناصر بن فيصل", "فيصل(ناصر(ناصر(فيصل,تركي),سعد,خالد(ماجد,ناصر,العنود♀)))", 0, 0),
            ("سعد\nالبنات: عوشة، موزة، شما، ميثاء، حصة، شيخة، عفراء، مهرة، روضة، علياء، اليازية، غاية، سلامة، ظبية، ميرة، قماشة، موضي، نوف، العنود، الجازي، وضحى", "سعد(عوشة♀,موزة♀,شما♀,ميثاء♀,حصة♀,شيخة♀,عفراء♀,مهرة♀,روضة♀,علياء♀,اليازية♀,غاية♀,سلامة♀,ظبية♀,ميرة♀,قماشة♀,موضي♀,نوف♀,العنود♀,الجازي♀,وضحى♀)", 0, 0),
            ("سعد\nعياله: عوشة، موزة، شما، ميثاء، حصة، شيخة، عفراء، مهرة، روضة، علياء، اليازية، غاية، سلامة، ظبية، ميرة، قماشة، موضي، نوف، العنود، الجازي، وضحى، بخيتة، مزنة، غزيل، شريفة، دلال، هيلة، منيرة، لولوة، سبيكة، طيبة، بدرية، غنيمة، نورية، أبرار، دانة، شوق، فجر، عوشه، اليازيه، ريانة، جود، لمار، لين، جوري، ترف، وجدان، بشاير، غلا، رهف، شهد، ديمة، العاتي، مشاعل، سارة", "سعد(عوشة♀,موزة♀,شما♀,ميثاء♀,حصة♀,شيخة♀,عفراء♀,مهرة♀,روضة♀,علياء♀,اليازية♀,غاية♀,سلامة,ظبية♀,ميرة♀,قماشة♀,موضي♀,نوف♀,العنود♀,الجازي♀,وضحى♀,بخيتة♀,مزنة♀,غزيل♀,شريفة♀,دلال♀,هيلة♀,منيرة♀,لولوة♀,سبيكة♀,طيبة♀,بدرية♀,غنيمة♀,نورية♀,أبرار♀,دانة♀,شوق♀,فجر♀,ريانة♀,جود,لمار♀,لين♀,جوري♀,ترف♀,وجدان♀,بشاير♀,غلا♀,رهف♀,شهد♀,ديمة♀,العاتي,مشاعل♀,سارة♀)", 2, 0),
            ("جدي سعد عياله فهد وناصر وبدر\nابوي فهد\nعمي ناصر عنده سعد", "سعد(فهد,ناصر(سعد),بدر)", 0, 0),
            ("سعد", "سعد", 0, 0),
            ("السلام عليكم ورحمة الله وبركاته\nكيف حالكم يا أهلي\nهذي شجرة العايلة حسب ما قال لي أبوي الله يطول بعمره\n\nجدنا الكبير: مطر بن سالم\nخلف ٣ عيال و بنتين\nسالم ، سيف ، عبيد ، موزة ، عوشة\n\nسالم الله يرحمه خلف\nمطر\nراشد\nحمد\n\nسيف خلف\nسالم\nمطر\n\nعبيد ما خلف عيال\n\nمطر بن سالم خلف\nسالم\nسعيد\n\nراشد بن سالم خلف\nسالم\nموزة", "سالم(مطر(سالم(مطر,راشد(سالم,موزة♀),حمد),سيف(سالم,مطر),عبيد,موزة♀,عوشة♀))", 1, 3),
            ("عيال خلف\nنواف\nعايد\nعيال نواف\nخلف\nعيال عايد\nخلف", "خلف(نواف(خلف),عايد(خلف))", 0, 0),
            ("هذي شجرة بيت العم سلطان\nسلطان بن خالد\n١- خالد (٣ أولاد: سلطان، فهد، ناصر)\n٢- عبدالله (ولدين: سلطان، خالد)\n٣- نوف", "خالد(سلطان(خالد(سلطان,فهد,ناصر),عبدالله(سلطان,خالد),نوف♀))", 0, 1),
            ("الاسم: حمد\nالأب: سالم\nالجد: حمد\nالإخوان: راشد، سعيد\nالأولاد: سالم، مايد\nالأعمام: خليفة، محمد", "حمد(سالم(حمد(سالم,مايد),راشد,سعيد),خليفة,محمد)", 0, 0),
            ("جدي الكبير اسمه عيد، جاب عبدالله ومبارك ودخيل. عبدالله عياله عيد وفهد. مبارك ما جاه عيال. دخيل عنده عيد ومبارك وبنتين هيفاء وريم.", "عيد(عبدالله(عيد,فهد),مبارك,دخيل(عيد,مبارك,هيفاء♀,ريم♀))", 0, 0),
            ("من نسل محمد بن حمد:\nحمد وله محمد وعلي\nراشد وله محمد\nسالم توفي صغيرا\nأحمد وله محمد وحمد وخليفة", "حمد(محمد(حمد(محمد,علي),راشد(محمد),سالم,أحمد(محمد,حمد,خليفة)))", 0, 0),
            ("أحفاد جدي صالح رحمه الله من ابنه إبراهيم: صالح، ياسر، عمر\nومن ابنه عبدالعزيز: صالح، ريان\nومن بنته نورة: فيصل", "صالح(إبراهيم(صالح,ياسر,عمر),عبدالعزيز(صالح,ريان),نورة♀(فيصل))", 0, 0),
            ("مبارك الدوسري - توفي ١٤٠٠\n|-- دوسري\n|   |-- مبارك\n|   |-- سعد\n|-- محمد - ت ١٤٣٠\n    |-- مبارك", "مبارك الدوسري(دوسري(مبارك,سعد),محمد(مبارك))", 0, 0),
            ("جدي الكبير اسمه عيد، جاب عبدالله ومبارك ودخيل\nعبدالله عياله عيد وفهد\nدخيل عنده عيد ومبارك وبنتين هيفاء وريم", "عيد(عبدالله(عيد,فهد),مبارك,دخيل(عيد,مبارك,هيفاء♀,ريم♀))", 0, 0),
            ("جدي عبدالله\nأبوي خالد\nأنا عبدالله", "عبدالله(خالد(عبدالله))", 0, 0),
            ("جدي اسمه عبدالله\nأبوي اسمه خالد\nوعمي اسمه سعود\nوأنا اسمي عبدالله\nوولدي اسمه خالد", "عبدالله(خالد(عبدالله(خالد)),سعود)", 0, 0),
            ("جدي اسمه سالم\nأبوي اسمه خالد\nوأنا اسمي عبدالله", "سالم(خالد(عبدالله))", 0, 0),
            ("أبوي اسمه خالد\nوجدي اسمه عبدالله\nوأنا اسمي عبدالله", "عبدالله(خالد(عبدالله))", 0, 0),
            ("أبوي اسمه خالد\nوأنا اسمي عبدالله", "خالد(عبدالله)", 0, 0),
            ("عيال راشد: خلف الله، ضيف الله، جاب الله", "راشد(خلف الله,ضيف الله,جاب الله)", 0, 0),
            ("أبوي اسمه خالد وجدي اسمه عبدالله وعندي ولد اسمه فهد وبنت اسمها نورة", "عبدالله(خالد)", 1, 0),
            ("أنا عبدالله\nعندي ولد اسمه فهد وبنت اسمها نورة\nأبوي خالد", "خالد(عبدالله(فهد,نورة♀))", 0, 0),
            ("اسمي خالد وولدي اسمه فهد", "خالد(فهد)", 0, 0),
            ("أبوي خالد\nأنا عبدالله\nولدي فهد\nبنتي نورة", "خالد(عبدالله(فهد,نورة♀))", 0, 0),
            ("أبويا اسمه محمد وجدي أحمد وإخواتي سعيد وعلي", "أحمد(محمد(سعيد,علي))", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenArabic4() {
        check(.ar, [
            ("والدي محمد رحمه الله\nوالدتي نورة\nأنا سعد وإخواني فهد وناصر وأختي هيا\nأولادي محمد وعبدالله", "محمد(سعد(محمد,عبدالله),فهد,ناصر,هيا♀)", 0, 0),
            ("أبوي محمد وأمي نورة وعندي أخوين سعد وفهد وأخت وحدة هيا وأنا ناصر وعيالي محمد وسارة", "محمد(سعد,فهد,هيا♀,ناصر(محمد,سارة♀))", 0, 0),
            ("أبوي محمد\nوعندي أخوين سعد وفهد وأخت وحدة هيا\nوأنا ناصر وعيالي محمد وسارة", "محمد(سعد,فهد,هيا♀,ناصر(محمد,سارة♀))", 0, 0),
            ("أبوي محمد وعندي أخ واحد سعد", "محمد(سعد)", 0, 0),
            ("أنا ناصر ولي ثلاث أخوات: نورة وهيا وريم\nأبوي سعد", "سعد(ناصر,نورة♀,هيا♀,ريم♀)", 0, 0),
            ("أبويا محمد\nإخواتي سعيد وعلي ومنى\nأنا أحمد", "محمد(سعيد,علي,منى♀,أحمد)", 0, 0),
            ("أبوي سعد\nأخواتي نورة وهيا وريم\nأنا ناصر", "سعد(نورة♀,هيا♀,ريم♀,ناصر)", 0, 0),
            ("أنا ناصر وعندي أولاد: سعد، فهد، نورة\nأبوي سعد", "سعد(ناصر(سعد,فهد,نورة♀))", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenTurkish1() {
        check(.tr, [
            ("Merhaba, bizim aile şöyle:\nEn büyük dedemiz Halil İbrahim Aksoy\n4 çocuğu var: Mustafa, Ömer, Zeliha, Fadime\nMustafa'nın 2 oğlu: Halil, Yusuf\nÖmer'in çocukları Halil İbrahim ile Sultan\nZeliha evlenmedi\nFadime'nin oğlu Bekir", "Halil İbrahim Aksoy(Mustafa(Halil,Yusuf),Ömer(Halil İbrahim,Sultan),Zeliha♀,Fadime♀(Bekir))", 0, 1),
            ("Dedemin adı Rasim. 3 oğlu var. En büyüğü Nihat sonra Cevat sonra Fikret. Nihat'ın Rasim ve Elif diye iki çocuğu var. Cevat'ın çocuğu olmadı. Fikret'in kızları Buse, Beyza.", "Rasim(Nihat(Rasim,Elif♀),Cevat,Fikret(Buse♀,Beyza♀))", 0, 0),
            ("Osman Yıldız\n -Hasan Yıldız\n   -Osman Yıldız\n   -Zehra Yıldız (Kara)\n -Hüseyin Yıldız\n   -Ali Yıldız", "Osman Yıldız(Hasan Yıldız(Osman Yıldız,Zehra Yıldız♀),Hüseyin Yıldız(Ali Yıldız))", 0, 0),
            ("babam selahattin annem hatice biz 4 kardeşiz: murat, serkan, ayla, ben (tolga). muratın kızı ela. serkanın oğulları kaan ve selahattin. dedem kadir", "Kadir(Selahattin(Murat(Ela♀),Serkan(Kaan,Selahattin),Ayla♀,Tolga))", 0, 0),
            ("Kök: Şükrü\nŞükrü -> Ahmet, Mehmet\nAhmet -> Şükrü, Selma\nMehmet -> Derya", "Şükrü(Ahmet(Şükrü,Selma♀),Mehmet(Derya))", 0, 0),
            ("İbrahim (1890 - 1965)\n  Mehmet Ali (1920 - 1999)\n    İbrahim (1950)\n      Mehmet Ali (1980)\n  Hatice (1925 - 2010)", "İbrahim(Mehmet Ali(İbrahim(Mehmet Ali)),Hatice♀)", 0, 0),
            ("Dedemin adı Rasim. 3 oğlu var. En büyüğü Nihat sonra Cevat sonra Fikret.", "Rasim(Nihat,Cevat,Fikret)", 0, 0),
            ("Dedem Rasim\nEn büyüğü Nihat, sonra Cevat, sonra Fikret", "Rasim(Nihat,Cevat,Fikret)", 0, 0),
            ("Dedem Rasim. Çocukları Nihat, Cevat.\nNihat'ın Rasim ve Elif diye iki çocuğu var.", "Rasim(Nihat(Rasim,Elif♀),Cevat)", 0, 0),
            ("Dedem Rasim. Çocukları Nihat, Cevat.\nCevat'ın çocuğu olmadı.", "Rasim(Nihat,Cevat)", 0, 0),
            ("Dedem Rasim. Çocukları Nihat, Cevat.\nCevat'ın çocuğu yok.", "Rasim(Nihat,Cevat)", 0, 0),
            ("babam selahattin\nbiz 4 kardeşiz: murat, serkan, ayla, ben (tolga)", "Selahattin(Murat,Serkan,Ayla♀,Tolga)", 0, 0),
            ("babam selahattin\nbiz dört kardeşiz murat, serkan, ayla ve ben", "Selahattin(Murat,Serkan,Ayla♀)", 0, 1),
            ("babam selahattin annem hatice\nkardeşlerim murat, serkan, ayla", "Selahattin(Murat,Serkan,Ayla♀)", 0, 0),
            ("babam selahattin annem hatice kardeşlerim murat, serkan, ayla dedem kadir", "Kadir(Selahattin(Murat,Serkan,Ayla♀))", 0, 0),
            ("babam selahattin annem hatice dedem kadir", "Kadir(Selahattin)", 0, 1),
            ("Kök: Şükrü\nŞükrü -> Ahmet, Mehmet", "Şükrü(Ahmet,Mehmet)", 0, 0),
            ("En büyük dede: Şükrü\nÇocukları: Ahmet, Mehmet", "Şükrü(Ahmet,Mehmet)", 0, 0),
            ("Babamız Selahattin, dedemiz Kadir, amcalarımız Ali ve Veli", "Kadir(Selahattin,Ali,Veli)", 0, 0),
            ("Babamız Selahattin\nAnnemiz Hatice\nBiz: Murat, Serkan, Tolga", "Selahattin(Murat,Serkan,Tolga)", 0, 0),
            ("Dedemiz Kadir\nBabamız Selahattin\nKardeşlerimiz Murat, Serkan", "Kadir(Selahattin(Murat,Serkan))", 0, 0),
            ("Ailenin büyüğü: Şükrü\nÇocukları: Ahmet, Mehmet", "Şükrü(Ahmet,Mehmet)", 0, 0),
            ("Aile reisi: Şükrü\nÇocukları: Ahmet, Mehmet", "Şükrü(Ahmet,Mehmet)", 0, 0),
            ("Selam kuzenler, listeyi yazıyorum eksik varsa söyleyin\nHacı Mehmet dede - 5 çocuk\n1) İsmail (rahmetli) - çocukları Mehmet, Fatma\n2) Rıza - çocuğu yok\n3) Hatice - oğlu Cemil\n4) Osman amca - Mehmet, Ayşegül, Tarık\n5) Emine hala - bekar", "Hacı Mehmet(İsmail(Mehmet,Fatma♀),Rıza,Hatice♀(Cemil),Osman(Mehmet,Ayşegül♀,Tarık),Emine♀)", 0, 1),
            ("Dedem Arif, babaannem Naciye. Onların Sami, Hulusi ve Neriman isimli üç çocukları olmuş. Babam Sami. Amcam Hulusi'nin iki oğlu var; Arif ve Onur. Halam Neriman'ın kızı Pelin.", "Arif(Sami,Hulusi(Arif,Onur),Neriman♀(Pelin♀))", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenTurkish2() {
        check(.tr, [
            ("Veysel Kaplan'ın çocukları:\nDurmuş, Satılmış, Döne\n\nDurmuş Kaplan'ın çocukları:\nVeysel, İlknur\n\nSatılmış Kaplan'ın çocukları:\nVeysel, Emrah, Döne", "Veysel Kaplan(Durmuş(Veysel,İlknur♀),Satılmış(Veysel,Emrah,Döne♀),Döne♀)", 0, 0),
            ("Ramazan + Hanife\n  Bayram + Songül\n    Ramazan\n    Hanife\n  Kurban + Nurten\n    Bayram", "Ramazan(Bayram(Ramazan,Hanife♀),Kurban(Bayram))", 0, 3),
            ("1. nesil Yunus\n2. nesil Hamza, Davut\n3. nesil Yunus (Hamza oğlu), Sare (Hamza kızı), Yunus (Davut oğlu)", "Yunus(Hamza(Yunus,Sare♀),Davut(Yunus))", 0, 0),
            ("Ben Cihan. Oğullarım Mete ve Yiğit. Babam Şeref, onun babası Mete. Dedem Mete'nin öbür oğlu Şevket, onun da oğlu Mete var.", "Mete(Şeref(Cihan(Mete,Yiğit)),Şevket(Mete))", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail\n2) Rıza", "Mehmet(İsmail,Rıza)", 0, 0),
            ("Mehmet - 5 çocuk\n1) İsmail\n2) Rıza", "Mehmet(İsmail,Rıza)", 0, 0),
            ("Hacı Mehmet: 5 çocuk\n1) İsmail\n2) Rıza", "Hacı Mehmet(İsmail,Rıza)", 0, 0),
            ("Mehmet dede: 5 çocuk\n1) İsmail\n2) Rıza", "Mehmet(İsmail,Rıza)", 0, 0),
            ("Dedem Arif. Dedemin Sami, Hulusi ve Neriman isimli üç çocuğu olmuş.", "Arif(Sami,Hulusi,Neriman♀)", 0, 0),
            ("Dedem Arif. Sami, Hulusi ve Neriman isimli üç çocukları olmuş.", "Arif(Sami,Hulusi,Neriman♀)", 0, 0),
            ("Mete'nin oğlu Şeref. Mete'nin diğer oğlu Şevket, onun da oğlu Mete var.", "Mete(Şeref,Şevket(Mete))", 0, 0),
            ("Mete'nin oğlu Şevket, onun oğlu Mete.", "Mete(Şevket(Mete))", 0, 0),
            ("Dedem Mete'nin diğer oğlu Şevket", "Mete(Şevket)", 0, 0),
            ("Selam kuzenler\nHacı Mehmet dede - 5 çocuk\n1) İsmail\n2) Rıza", "Hacı Mehmet(İsmail,Rıza)", 0, 1),
            ("Hacı Mehmet dede - 5 çocuk\n1) İsmail\n2) Rıza", "Hacı Mehmet(İsmail,Rıza)", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail (rahmetli) - çocukları Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail - çocukları Mehmet, Fatma\n2) Rıza - çocuğu yok", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail\n2) Hatice - oğlu Cemil\n3) Osman amca - Mehmet, Ayşegül, Tarık\n4) Emine hala - bekar", "Mehmet(İsmail,Hatice♀(Cemil),Osman(Mehmet,Ayşegül♀,Tarık),Emine♀)", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail\n2) Osman amca\n3) Emine hala", "Mehmet(İsmail,Osman,Emine♀)", 0, 0),
            ("Mehmet: 5 çocuk\n1) İsmail - çocukları Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet - 5 çocuk\n1) İsmail - çocukları Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede: 5 çocuk\n1) İsmail: Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede:\n1) İsmail: Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede - 5 çocuk\n1) İsmail: Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Mehmet dede - 5 çocuk\nİsmail - çocukları Mehmet, Fatma\nRıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenTurkish3() {
        check(.tr, [
            ("Mehmet dede'nin 5 çocuğu var\n1) İsmail - çocukları Mehmet, Fatma\n2) Rıza", "Mehmet(İsmail(Mehmet,Fatma♀),Rıza)", 0, 0),
            ("Dedem Arif, babaannem Naciye. Onların Sami, Hulusi ve Neriman isimli üç çocukları olmuş. Babam Sami.", "Arif(Sami,Hulusi,Neriman♀)", 0, 0),
            ("Babam Mevlüt. Biz iki kardeşiz, ben Ziya, ablam Rukiye.", "Mevlüt(Ziya,Rukiye♀)", 0, 0),
            ("Haluk'un çocukları Tevfik ben ve Pınar", "Haluk(Tevfik,Pınar♀)", 0, 0),
            ("Mete'nin öbür oğlu Şevket", "Mete(Şevket)", 0, 0),
            ("Mehmet'in 2 çocuğu var\nAli: Can\nVeli", "Mehmet(Ali(Can),Veli)", 0, 0),
            ("Mehmet: 2 çocuk\nAli (Can)\nVeli (Mehmet)", "Mehmet(Ali,Veli)", 0, 0),
            ("Dedem Arif. Çocukları Sami, Hulusi. Babam Sami.", "Arif(Sami,Hulusi)", 0, 0),
            ("Dedem Arif, babaannem Naciye. Çocukları Sami, Hulusi. Babam Sami.", "Arif(Sami,Hulusi)", 0, 0),
            ("Dedem Arif, babaannem Naciye. Sami, Hulusi isimli iki çocukları olmuş. Babam Sami.", "Arif(Sami,Hulusi)", 0, 0),
            ("Hasan\nÇocukları: Satı, Döne, Dudu, Hacer, Elmas, Sultan, Gülizar, Zekiye, Nazlı, Ümmü, Huriye, Makbule, Melahat, Nebahat, Perihan, Şükran, Türkan, Gönül, Songül, Yıldız, Defne, Asya, Zümra, Eylül, Mira, Azra, Ecrin, Nehir, Duru, Lina, Ela, Bade, Naz, Hiranur, İkra", "Hasan(Satı♀,Döne♀,Dudu♀,Hacer♀,Elmas♀,Sultan,Gülizar♀,Zekiye♀,Nazlı♀,Ümmü♀,Huriye♀,Makbule♀,Melahat♀,Nebahat♀,Perihan♀,Şükran♀,Türkan♀,Gönül♀,Songül♀,Yıldız,Defne♀,Asya♀,Zümra♀,Eylül♀,Mira♀,Azra♀,Ecrin♀,Nehir♀,Duru,Lina♀,Ela♀,Bade,Naz♀,Hiranur♀,İkra♀)", 0, 0),
            ("Dedem Arif. Çocukları Sami, Hulusi. Amcam Hulusi. Babam Sami. Amcamın oğlu Arif.", "Arif(Sami,Hulusi(Arif))", 0, 0),
            ("Dedem Mete'nin oğlu Şevket, onun oğlu Mete.", "Mete(Şevket(Mete))", 0, 0),
            ("Dedem Mete'nin oğlu Şevket, onun da oğlu Mete var.", "Mete(Şevket(Mete))", 0, 0),
            ("Mete'nin oğlu Şevket, onun da oğlu Mete var.", "Mete(Şevket(Mete))", 0, 0),
            ("Dedem Mete'nin oğlu Şevket. Onun da oğlu Mete var.", "Mete(Şevket(Mete))", 0, 0),
            ("Musa'nın oğlu İdris, onun oğlu Musa, onun oğlu Emir\nMusa'nın diğer oğlu Yunus, onun kızı Esma", "Musa(İdris(Musa(Emir)))", 1, 0),
            ("Hasan'ın çocukları: Ali, Veli\nAli'nin oğlu Hasan\nHasan'ın diğer oğlu Kemal", "Hasan(Ali(Hasan),Veli,Kemal)", 0, 0),
            ("Salih 3 çocuk\nNuri 2 çocuk\nSalih\nHakan\nKamil çocuk yok", "Salih(Nuri(Salih,Hakan),Kamil)", 0, 0),
            ("Musa'nın oğlu İdris, onun oğlu Musa, onun oğlu Emir\nMusa'nın diğer oğlu Yunus", "Musa(İdris(Musa(Emir)))", 1, 0),
            ("Merhaba teyzecim aile ağacı için isimler:\nDedem Hüseyin Avni (d.1922 ö.1998)\nBabaannem Müzeyyen\nÇocuklar: Kenan, Sevim, Gülten, Orhan\nKenan amcanın çocukları Hüseyin Avni ve Ebru\nSevim halanın Tolga\nGülten hala hiç evlenmedi\nOrhan (babam) - ben ve Selin (benim adım Barış)", "Hüseyin Avni(Kenan(Hüseyin Avni,Ebru♀),Sevim♀,Gülten♀,Orhan(Selin♀))", 1, 2),
            ("Aile: Demirci\nAta: Abdülkadir\n2. kuşak: Mahmut, Sadık\n3. kuşak: Abdülkadir (Mahmut), Remzi (Mahmut), Şevki (Sadık)", "Abdülkadir", 1, 1),
            ("Tahir Efendi\noğlu Nazım, Kâzım, kızı Şerife\nNazım\noğlu Tahir, Cahit\nKâzım\nkızı Nermin", "Tahir Efendi(Nazım(Tahir,Cahit),Kâzım(Nermin♀),Şerife♀)", 0, 0),
            ("annemin babası Süleyman, annemin annesi Zeynep. annemin kardeşleri Hasan, Hüsniye. annem Emine. ben Kerem, kız kardeşim Zeynep", "", 1, 4),
            ("İdris Kaptan'ın 3 hanımdan 8 çocuğu var\nilk hanımı Fatma'dan: Temel, Dursun, Hatice\nikinci hanımı Ayşe'den: Cemal, İdris\nüçüncü hanımı Emine'den: Yaşar, Fadime, Osman\nTemel'in çocukları: İdris, Fatma", "İdris Kaptan(Temel(İdris,Fatma♀),Dursun,Hatice♀,Cemal,İdris,Yaşar,Fadime♀,Osman)", 0, 3),
        ])
    }

    /// Spoken and unusual ones, written later.
    func testSpokenTurkish4() {
        check(.tr, [
            ("İdris Kaptan'ın 3 hanımdan 8 çocuğu var\nilk hanımı Fatma'dan: Temel, Dursun, Hatice\nikinci hanımı Ayşe'den: Cemal, İdris\nTemel'in çocukları: İdris, Fatma", "İdris Kaptan(Temel(İdris,Fatma♀),Dursun,Hatice♀,Cemal,İdris)", 0, 2),
            ("Dedemin adı Abdullah\nBabamın adı Halit\nBenim adım Abdullah\nOğlumun adı Halit", "Abdullah(Halit(Abdullah(Halit)))", 0, 0),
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
