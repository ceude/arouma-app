import XCTest
@testable import AroumaCore

/// The words people put around the names: labels, remarks, order, relatives, greetings, corrections. Each case: text, tree, number of questions, number of lines left out.
final class SpokenWordsTests: XCTestCase {
    private func all(_ cases: [(text: String, tree: String, questions: Int, skipped: Int)], line: UInt = #line) {
        for (n, c) in cases.enumerated() {
            let r = read(c.text, line: line), p = r.proposal, at = line + UInt(n) + 1
            XCTAssertEqual(shape(r.family), c.tree, c.text, line: at)
            XCTAssertEqual(p.questions.count, c.questions, "\(c.text): \(p.questions.map { $0.names.joined(separator: ",") })", line: at)
            XCTAssertEqual(p.skipped.count, c.skipped, "\(c.text): \(p.skipped.map(\.text))", line: at)
        }
    }
    private func question(_ t: String, _ names: [String], _ choices: Int, file: StaticString = #filePath, line: UInt = #line) {
        let q = read(t).proposal.questions.filter { $0.names == names }; XCTAssertEqual(q.count, 1, t, file: file, line: line); XCTAssertEqual(q.first?.choices.count, choices, t, file: file, line: line)
    }
    private func note(_ t: String, _ name: String, _ note: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(read(t).family.allPeople.first { $0.name == name }?.note, note, t, file: file, line: line)
    }

    func testArabicMessages() {
        all([
            ("عيال غانم\nالأول بدر\nعيال بدر\nغانم", "غانم(بدر(غانم))", 0, 0),
            ("عيال سعد\nالكبير محمد\nالصغير فهد\nمحمد عنده علي", "سعد(محمد(علي),فهد)", 0, 0),
            ("عيال سعد\nاكبرهم محمد\nفهد\nمحمد عنده علي", "سعد(محمد(علي),فهد)", 0, 0),
            ("عيال سعد\nالتوأم فهد\nمحمد\nفهد عنده علي", "سعد(فهد(علي),محمد)", 0, 0),
            ("سعد\nابنه الاكبر علي\nعلي عنده خالد", "سعد(علي(خالد))", 0, 0),
            ("عيال سعد: محمد الكبير، محمد الصغير", "سعد(محمد الكبير,محمد الصغير)", 0, 0),
            ("عيال سعد\nالبكر بكر\nالاخيرة اخيرة", "سعد(بكر,اخيرة)", 0, 0),
            ("عيال سعد\nالكبير: محمد\nالاوسط: علي\nالصغيرة: نورة", "سعد(محمد,علي,نورة♀)", 0, 0),
            ("عيال سعد: الكبير محمد، ثم علي، واصغرهم نورة", "سعد(محمد,علي,نورة♀)", 0, 0),
            ("الأب: طلال\nالأولاد: مشاري، ضاري", "طلال(مشاري,ضاري)", 0, 0),
            ("الجد: عبداللطيف\nالجدة: موضي\nالأبناء: يوسف، بدر", "عبداللطيف(يوسف,بدر)", 0, 0),
            ("الأب: طلال\nالأم: نورة\nالأولاد: مشاري، ضاري", "طلال(مشاري,ضاري)", 0, 0),
            ("الجد: سالم\nالأب: طلال\nالأم: نورة\nالأولاد: مشاري، ضاري", "سالم(طلال(مشاري,ضاري))", 0, 0),
            ("الاسم: محمد\nالأب: طلال\nالاسم: سعد\nالأب: طلال", "طلال(محمد,سعد)", 0, 0),
            ("الوالد: طلال\nالابن: مشاري\nالابن: ضاري", "طلال(مشاري,ضاري)", 0, 0),
            ("سعد بن فهد متزوج نورة بنت خالد\nأولاده: فهد، عبدالله", "فهد(سعد(فهد,عبدالله))", 0, 1),
            ("سعد بن فهد زوجته نورة بنت خالد\nأولاده: فهد، عبدالله", "فهد(سعد(فهد,عبدالله))", 0, 1),
            ("سعد متزوج من نورة بنت خالد\nعياله فهد وعبدالله", "سعد(فهد,عبدالله)", 0, 1),
            ("سعد وزوجته نورة بنت خالد\nعياله فهد وعبدالله", "سعد(فهد,عبدالله)", 0, 1),
            ("عيال سعد\nفهد متزوج\nنورة متزوجة من سالم", "سعد(فهد,نورة♀)", 0, 0),
            ("عيال سعد\nفهد متزوج هيا بنت محمد\nنورة متزوجة من سالم بن علي", "سعد(فهد,نورة♀)", 0, 1),
            ("سلمان عنده (بدر، فهد)\nبدر عنده (سلمان)", "سلمان(بدر(سلمان),فهد)", 0, 0),
            ("عيال سلمان (بدر ، فهد)", "سلمان(بدر,فهد)", 0, 0),
            ("سلمان: (بدر ، فهد)", "سلمان(بدر,فهد)", 0, 0),
            ("سلمان\nعياله ( سعد . محمد )", "سلمان(سعد,محمد)", 0, 0),
            ("عيال هلال ٣ (سالم وحمد)", "هلال(سالم,حمد)", 0, 0),
            ("عيال سلمان (بومحمد)\nسالم\nحمد", "سلمان(سالم,حمد)", 0, 0),
            ("عيال سلمان (\nسالم\nحمد\n)", "سلمان(سالم,حمد)", 0, 0),
            ("عيال سلمان\n(سالم، حمد)", "سلمان(سالم,حمد)", 0, 0),
            ("عيال سلمان\nسالم (بدر، فهد)\nحمد", "سلمان(سالم(بدر,فهد),حمد)", 0, 0),
            ("عيال جابر\nسعد\nرحمة\nوديمة\nصباح", "جابر(سعد,رحمة♀,وديمة♀,صباح)", 0, 0),
            ("صباح بن جابر\nسعد بن صباح", "جابر(صباح(سعد))", 0, 0),
            ("عيال رحمة\nسعد رحمه الله\nوارد", "رحمة(سعد†,وارد)", 0, 0),
            ("عيال سعد: نورة وديمة", "سعد(نورة♀,ديمة♀)", 0, 0),
            ("عيال سعد: نورة، رحمة، علي رحمه الله", "سعد(نورة♀,رحمة♀,علي†)", 0, 0),
            ("صباح الخير\nعيال سعد: علي", "سعد(علي)", 0, 1),
            ("صباح النور\nعيال سعد: علي", "سعد(علي)", 0, 1),
            ("عيال سعد: صباح، خميس، جمعة، رجب\nعيال صباح: علي", "سعد(صباح(علي),خميس,جمعة,رجب)", 0, 0),
            ("عيال سعد\nمحمد - طبيب\nعلي - ساكن الدمام\nعيال علي: مافي", "سعد(محمد,علي)", 0, 0),
            ("عيال سعد\nمحمد - توفى الله يرحمه\nعلي", "سعد(محمد†,علي)", 0, 0),
            ("عيال سعد\nفهد ، حي يرزق\nخالد: لم يخلف", "سعد(فهد,خالد)", 0, 0),
            ("عيال سعد\nمحمد - مهندس - الرياض\nعلي، متقاعد\nطالب\nفهد - طالب جامعي", "سعد(محمد,علي,طالب,فهد)", 0, 0),
            ("عيال سعد\nمحمد يشتغل في ارامكو\nعلي يسكن الخبر\nنورة (معلمة)", "سعد(محمد,علي,نورة♀)", 0, 0),
            ("عيال سعد: محمد (طبيب، الكويت)، علي", "سعد(محمد,علي)", 0, 0),
            ("عيال سعد: محمد - طالب - علي", "سعد(محمد,طالب,علي)", 0, 0),
            ("عائلة سعد بن فهد\nالأبناء: محمد، علي", "فهد(سعد(محمد,علي))", 0, 0),
            ("عائلة الجد يوسف\nعبدالله\nأحمد", "يوسف(عبدالله,أحمد)", 0, 0),
            ("عائلة الفارس\nسعد\nالأبناء: محمد، علي", "سعد(محمد,علي)", 0, 1),
            ("عائلة سعد بن فهد\nالأبناء: محمد، علي\nعائلة خالد بن فهد\nالأبناء: ناصر، بدر", "فهد(سعد(محمد,علي),خالد(ناصر,بدر))", 0, 0),
            ("عائلة سعد\nالأولاد: محمد، علي", "سعد(محمد,علي)", 0, 0),
            ("شجرة عائلة سعد\nسعد\nالأولاد: محمد، علي", "سعد(محمد,علي)", 0, 1),
            ("أبو خالد: السلام عليكم\nسعود: محمد عنده فهد", "محمد(فهد)", 0, 1),
            ("أبو خالد: السلام عليكم ورحمة الله\nأم عبدالله: وعليكم السلام\nأبو خالد: عيال سعد: محمد وفهد\nأم عبدالله: محمد عنده علي", "سعد(محمد(علي),فهد)", 0, 2),
            ("سعد: محمد، فهد\nمحمد: علي", "سعد(محمد(علي),فهد)", 0, 0),
            ("عيال سعد: فهد\nتصحيح: سعد عنده فهد وسلمان", "سعد(فهد,سلمان)", 0, 0),
            ("عيال غازي: محمد وفهد\nعفوا ناسي ولد غازي سعد", "غازي(محمد,فهد,سعد)", 0, 0),
            ("عيال غازي: محمد وفهد\nعفوا نسيت بنت محمد اسمها ريم", "غازي(محمد(ريم♀),فهد)", 0, 0),
            ("سلمان\nولده: احمد\nولده: خالد", "سلمان(احمد,خالد)", 0, 0),
            ("سلمان\nابنه: احمد\nبنته: نورة", "سلمان(احمد,نورة♀)", 0, 0),
            ("سلمان\nالابن الأكبر: محمد\nالابن الاصغر: علي", "سلمان(محمد,علي)", 0, 0),
            ("يعقوب بن يوسف\nاخوانه: عيسى، سلمان", "يوسف(يعقوب,عيسى,سلمان)", 0, 0),
            ("فلاح ولده صقر وصقر ولده نايف", "فلاح(صقر(نايف))", 0, 0),
            ("عيال محمد\nعبدالله ٢٥ سنة\nسعد جوال ٠٥٥١٢٣٤٥٦٧", "محمد(عبدالله,سعد)", 0, 0),
            ("سعد ٣ عيال: ناصر، فهد", "سعد(ناصر,فهد)", 0, 0),
            ("عيال سعد\nناصر توفي وله من العمر ٨٠ سنة\nفهد", "سعد(ناصر†,فهد)", 0, 0),
            ("جدي ناصر كان عنده سعد\nسعد عنده فهد بس", "ناصر(سعد(فهد))", 0, 0),
            ("سعد ما عنده غير بنت: دانة", "سعد(دانة♀)", 0, 0),
            ("عيال سعد\nمحمد متزوج من نجلاء وعندهم جاسم\nبندر توه متزوج", "سعد(محمد(جاسم),بندر)", 0, 0),
            ("جاسم عنده بنت: مريم وثلاث اولاد: احمد وعلي وسعد", "جاسم(مريم♀,احمد,علي,سعد)", 0, 0),
            ("جاسم عنده ٢ أولاد: حسن وعلي، وبنت وحدة: زهرة", "جاسم(حسن,علي,زهرة♀)", 0, 0),
            ("هذولا عيال جاسم\nاحمد\nعلي", "جاسم(احمد,علي)", 0, 0),
            ("انا محمد بن خالد بن سعد\nعندي ولدين خالد وسلمان", "سعد(خالد(محمد(خالد,سلمان)))", 0, 0),
            ("انا محمد بن خالد بن سعد\nعيالي خالد وسلمان", "سعد(خالد(محمد(خالد,سلمان)))", 0, 0),
            ("حمد عنده من نورة: سعد وسالم ومن سارة: فهد", "حمد(سعد,سالم,فهد)", 0, 0),
            ("عبدالله تزوج مرتين الاولى امينة وجابت له عيسى والثانية سبيكة وجابت له خليفة", "عبدالله(عيسى,خليفة)", 0, 0),
            ("جدنا الكبير سعد\nسعد خلف محمد وعبدالله\nواسمحوا لنا على التقصير", "سعد(محمد,عبدالله)", 0, 1),
            ("اللهم صل على محمد\nعيال سعد: محمد", "سعد(محمد)", 0, 1),
            ("يوسف الجد الاكبر\nعياله محمد", "يوسف(محمد)", 0, 0),
            ("محمد جد العايلة\nعياله سعد", "محمد(سعد)", 0, 0),
            ("عيال سعد: محمد، علي\nما ادري اسم الثالث", "سعد(محمد,علي)", 0, 1),
            ("عيال سعد: محمد، علي\nصح عليك\nتمام\nلا غلط", "سعد(محمد,علي)", 0, 3)
        ])
    }
    func testTurkishMessages() {
        all([
            ("Mehmet Ali Kaya'nın çocukları: Can, Cem", "Mehmet Ali Kaya(Can,Cem)", 0, 0),
            ("Ali Rıza Demir'in çocukları: Can, Cem", "Ali Rıza Demir(Can,Cem)", 0, 0),
            ("Mehmet Kaya'nın çocukları: Ali Osman Kaya, Cem Kaya\nAli Osman Kaya'nın çocukları: Efe Kaya", "Mehmet Kaya(Ali Osman Kaya(Efe Kaya),Cem Kaya)", 0, 0),
            ("Dedem Hasan'ın babası Süleyman", "Süleyman(Hasan)", 0, 0),
            ("Hüseyin'in çocukları (Hamit, Hamdi)", "Hüseyin(Hamit,Hamdi)", 0, 0),
            ("Hüseyin: 3 çocuk (Hamit, Hamdi, Hamide)", "Hüseyin(Hamit,Hamdi,Hamide♀)", 0, 0),
            ("Mehmet → Ali → (Eda, Seda)", "Mehmet(Ali(Eda♀,Seda♀))", 0, 0),
            ("Dedem İsa, babaannem Hacer. 2 çocukları var: Musa, Davut.", "İsa(Musa,Davut)", 0, 0),
            ("Bilal\n1. eşi Safiye: Hasan, Hüseyin\n2. eşi Rukiye: Zeynep", "Bilal(Hasan,Hüseyin,Zeynep♀)", 0, 2),
            ("Bilal'in 1. eşinden çocukları: Hasan\n2. eşinden çocukları: Zeynep", "Bilal(Hasan,Zeynep♀)", 0, 0),
            ("Hasan\n- Ali, İstanbul\n- Veli (İstanbul, emekli)", "Hasan(Ali,Veli)", 0, 0),
            ("Hasan\n- Ali Kaya - Köln\n- Veli - bekar - Berlin", "Hasan(Ali Kaya,Veli)", 0, 0),
            ("Ahmet\nÇocuk sayısı: 2\nÇocukları: Ali, Veli", "Ahmet(Ali,Veli)", 0, 1),
            ("Ahmet\nÇocuk: Ali", "Ahmet(Ali)", 0, 0),
            ("Tarih: 15 Mart 2024\nAhmet'in çocukları: Ali", "Ahmet(Ali)", 0, 1),
            ("Ahmet\nDoğum yeri: Sivas\nÇocukları: Ali", "Ahmet(Ali)", 0, 0),
            ("Dedem Hasan\nOnun babası Süleyman", "Süleyman(Hasan)", 0, 0),
            ("Dedem Nuri, onun babası Rıfkı", "Rıfkı(Nuri)", 0, 0),
            ("Babam Vedat\nOnun babası Nuri", "Nuri(Vedat)", 0, 0),
            ("Hasan\nOğlu Ali\nKızı Ayşe", "Hasan(Ali,Ayşe♀)", 0, 0),
            ("Hasan\nOğlu Ali\nKızı Ayşe\nAli'nin oğlu Can", "Hasan(Ali(Can),Ayşe♀)", 0, 0),
            ("Hasan\nAli (oğlu)\nVeli - oğlu", "Hasan(Ali,Veli)", 0, 0),
            ("Hasan'ın çocukları: Ali, Veli\nAli nin çocukları: Can", "Hasan(Ali(Can),Veli)", 0, 0),
            ("Hüseyin in çocukları: Mehmet, Osman\nMehmet 'in çocukları: Can\nOsman nın oğlu Efe", "Hüseyin(Mehmet(Can),Osman(Efe))", 0, 0),
            ("Hasan\n- Ali\nbu kadar, gerisini annem bilir", "Hasan(Ali)", 0, 1),
            ("Hasan\n- Ali\nSaygılar", "Hasan(Ali)", 0, 1),
            ("Hasan\n- Ali\nAllah'a emanet olun", "Hasan(Ali)", 0, 1),
            ("Listeyi atıyorum\nHasan\n- Ali", "Hasan(Ali)", 0, 1),
            ("Köyümüz Sivas Zara\nHasan\n- Ali", "Hasan(Ali)", 0, 1),
            ("Osman'ın çocukları kimdi\nOsman'ın çocukları: Ali", "Osman(Ali)", 0, 0),
            ("Hasan\n- Ali\nAli 2010 yılında vefat etti", "Hasan(Ali†)", 0, 0),
            ("Hasan\n- Ali\nAli 2010 yılında vefat etti\nAli'nin oğlu Can", "Hasan(Ali†(Can))", 0, 0),
            ("Grandpa: Hasan\nDad: Mehmet\nMe: Emre", "Hasan(Mehmet(Emre))", 0, 0),
            ("Ali's daughter Elif", "Ali(Elif♀)", 0, 0),
            ("Ali's daughter Elif\nAli's son Can", "Ali(Elif♀,Can)", 0, 0)
        ])
    }
    func testRemarksLabelsAndRelatives() {
        all([
            ("الأب: راشد\nالأم: نورة\nالأبناء: سالم، فهد", "راشد(سالم,فهد)", 0, 0),
            ("الأب: راشد\nالأم: نورة\nالابن: سالم", "راشد(سالم)", 0, 0),
            ("الأب: راشد\nالابن: سالم\nالبنت: نورة", "راشد(سالم,نورة♀)", 0, 0),
            ("انا محمد\nابوي سالم\nجدي راشد\nعمي فهد\nاخوي خالد", "راشد(سالم(محمد,خالد),فهد)", 0, 0),
            ("عيال راشد:\nسالم\nفهد\nدمتم بخير", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nكذا خلصنا", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nمكة المكرمة", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nالكويت 2025", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nالرياض", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nجدة", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nجدة\n1446", "راشد(سالم,فهد)", 0, 2),
            ("عيال راشد:\nسالم\nفهد\nلا تنسون الدعاء", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\nسالم\nفهد\nالرياض ١٤٤٦هـ", "راشد(سالم,فهد)", 0, 1),
            ("Baba: Kemal\nÇocuk: Emre", "Kemal(Emre)", 0, 0),
            ("Baba: Kemal\nÇocuk 1: Emre\nÇocuk 2: Elif", "Kemal(Emre,Elif♀)", 0, 0),
            ("Baba: Kemal\nAnne: Zehra\n1. çocuk: Emre\n2. çocuk: Elif", "Kemal(Emre,Elif♀)", 0, 0),
            ("Mustafa: Hüseyin, Ali\nTamam\nOk\ntmm\nGörüşürüz\nAynen", "Mustafa(Hüseyin,Ali)", 0, 5),
            ("Mustafa: Hüseyin, Ali\nTamamdır\nevet\nolur\nsüper\nhaklısın\nSaygılarımla\nBursa", "Mustafa(Hüseyin,Ali)", 0, 7),
            ("Mustafa: Hüseyin, Ali\nAli Ankara'da oturuyor", "Mustafa(Hüseyin,Ali)", 0, 0),
            ("Mustafa: Hüseyin, Kemal\nKemal öğretmen emekli", "Mustafa(Hüseyin,Kemal)", 0, 0),
            ("Mustafa: Hüseyin, Ali\nHüseyin hanımı Fatma", "Mustafa(Hüseyin,Ali)", 0, 1),
            ("Mustafa: Hüseyin, Ali\nHüseyin eşi Fatma", "Mustafa(Hüseyin,Ali)", 0, 1),
            ("Mustafa: Hüseyin, Ali\nHüseyin hanımı Fatma\nÇocukları: Can", "Mustafa(Hüseyin(Can),Ali)", 0, 1),
            ("عيال راشد: سالم وفهد\nسالم زوجته نورة", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد: سالم وفهد\nسالم مرته نورة", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد: سالم وفهد\nسالم حرمه نورة\nفهد زوجته سارة", "راشد(سالم,فهد)", 0, 2),
            ("عيال راشد: سالم وفهد\nسالم بن راشد زوجته نورة بنت خالد", "راشد(سالم,فهد)", 0, 1),
            ("عيال راشد:\n1- سالم (ابو بدر) متقاعد\n2- فهد مدرس", "راشد(سالم,فهد)", 0, 0),
            ("عيال راشد:\nسالم مهندس\nفهد دكتور\nنورة معلمة", "راشد(سالم,فهد,نورة♀)", 0, 0),
            ("عيال راشد\nفهد مواليد 1372هـ الموافق 1953م\nخالد مواليد 14/3/1405هـ الموافق 7/12/1984م", "راشد(فهد,خالد)", 0, 0),
            ("عيال راشد\nفهد ولد عام 1953م الموافق 1372هـ", "راشد(فهد)", 0, 0),
            ("عيال راشد\nخالد\nأ.د. احمد\nسعد", "راشد(خالد,احمد,سعد)", 0, 0),
            ("عيال راشد\nد. خالد\nأ د سعد\nم. علي\nأ.د بدر", "راشد(خالد,سعد,علي,بدر)", 0, 0),
            ("عيال راشد: سالم وفهد\nسالم الله يرحمه\nفهد توفي 1420", "راشد(سالم†,فهد†)", 0, 0),
            ("Mustafa: Hüseyin, Ali\nAli 1999'da vefat etti", "Mustafa(Hüseyin,Ali†)", 0, 0),
            ("Mustafa: Hüseyin, Ali, Orhan\nAli 1935 doğumlu\nOrhan vefat etti", "Mustafa(Hüseyin,Ali,Orhan†)", 0, 0)
        ])
    }
    func testWhatWentWrongOnTheWay() {
        all([
            ("سعد\nولد: احمد\nولد: علي\nبنت: سارة\nعيال احمد\nولد: محمد\nبنت: ريم", "سعد(احمد(محمد,ريم♀),علي,سارة♀)", 0, 0),
            ("عيال حميد\nسالم: متزوج\nعلي: أعزب", "حميد(سالم,علي)", 0, 0),
            ("أحمد بن محمد\nخالد بن محمد: لم يخلف", "محمد(أحمد,خالد)", 0, 0),
            ("عمر عنده ثلاثة: سالم وأحمد وعوض\nسالم: عمر\nعوض: لم يخلف", "عمر(سالم(عمر),أحمد,عوض)", 0, 0),
            ("ابوي: سعود وعياله انا فهد واخوي محمد", "سعود(فهد,محمد)", 0, 0),
            ("وابوي: سعود وعياله انا فهد واخواني محمد وخالد", "سعود(فهد,محمد,خالد)", 0, 0),
            ("وابوي سعود وعياله فهد ومحمد", "سعود(فهد,محمد)", 0, 0),
            ("الشايب مطلق\nعياله سعد ومحمد", "مطلق(سعد,محمد)", 0, 0),
            ("بناتي: ريم ودانة\nعيالي: خالد ونواف\nانا اسمي بدر\nابوي خالد", "خالد(بدر(ريم♀,دانة♀,خالد,نواف))", 0, 0),
            ("عيال جابر\nصباح\nسلام\nنور", "جابر(صباح,سلام,نور)", 0, 0),
            ("ناصر\nفهد\nهذول عيال عبدالعزيز\nناصر عنده عبدالعزيز", "عبدالعزيز(ناصر(عبدالعزيز),فهد)", 0, 0),
            ("ناصر\nفهد\nهذول عيال عبدالعزيز", "عبدالعزيز(ناصر,فهد)", 0, 0),
            ("Ahmet'in iki oğlu oldu, biri Mustafa biri Kemal.\nMustafa'dan Ayten, Aydın ve Ayla oldu.", "Ahmet(Mustafa(Ayten♀,Aydın,Ayla♀),Kemal)", 0, 0),
            ("Dedem Hüseyin 1925te doğmuş 1999da vefat etmiş\nÇocukları Hamit", "Hüseyin†(Hamit)", 0, 0),
            ("Ahmet\n- Cem çok küçükken öldü", "Ahmet(Cem†)", 0, 0),
            ("İletildi\nDedem Hüseyin\nÇocukları Ali", "Hüseyin(Ali)", 0, 1),
            ("Hasan\n son Ali\n daughter Aisha\n child Omar", "Hasan(Ali,Aisha♀,Omar)", 0, 0),
            ("سالم\nأولاده من نورة:\nسعد\nفهد\nأولاده من سارة:\nخالد", "سالم(سعد,فهد,خالد)", 0, 0),
            ("Osman'ın çocukları kimdi?\nBerna, Kerem", "Osman(Berna♀,Kerem)", 0, 0)
        ])
    }
    func testRemarksBehindAColon() {
        all([
            ("Hasan'ın çocukları\nAyşe: dul\nAli: Can\nVeli: boşanmış", "Hasan(Ayşe♀,Ali(Can),Veli)", 0, 0),
            ("Oğlu: Can\nKızı: Ela\nBabası: Kemal", "Kemal(Can,Ela♀)", 0, 0),
            ("عيال ناصر\nسالم: توفي ١٤٠٠\nفهد: توفي\nبدر: مواليد ١٩٩٠", "ناصر(سالم†,فهد†,بدر)", 0, 0),
            ("راشد\nالابن الأول: سالم\nعياله: علي\nالابن الثاني: ناصر\nعياله: فهد\nالبنت: هند\nالبنت: ريم", "راشد(سالم(علي),ناصر(فهد))", 1, 0),
            ("راشد\nالابن الأول: سالم\nالابن الثاني: ناصر\nالبنت: هند\nالبنت: ريم", "راشد(سالم,ناصر,هند♀,ريم♀)", 0, 0),
            ("راشد\nالابن الكبير: سالم\nالابن الصغير: ناصر\nالبنت الكبيرة: هند\nالبنت الصغيرة: ريم", "راشد(سالم,ناصر,هند♀,ريم♀)", 0, 0),
            ("عيال عمتي نورة: سعد وفهد", "نورة(سعد,فهد)", 0, 0),
            ("د. سالم\nعياله: د. فهد وأ. بدر", "سالم(فهد,بدر)", 0, 0),
            ("سالم\nعياله: فهد ووائل وودام", "سالم(فهد,وائل,ودام)", 0, 0),
            ("عيال مطلق\nمطلق\nفهد", "مطلق(مطلق,فهد)", 0, 0),
            ("عيال سعد: مطلق وفهد\nفهد: مطلق", "سعد(مطلق,فهد(مطلق))", 0, 0),
            ("عيال خالد\nسعد: متزوج ولا عنده عيال\nفهد", "خالد(سعد,فهد)", 0, 0),
            ("Hasan\nOğlu Ali\nÇocukları:\nCan\nCem\nOğlu Veli", "Hasan(Ali(Can,Cem),Veli)", 0, 0),
            ("Hasan's children:\nAli: married\nOmar: Zaid\nMona: divorced", "Hasan(Ali,Omar(Zaid),Mona♀)", 0, 0)
        ])
    }
    func testOppositeCases() {
        all([
            ("عيال ناصر\nسالم: أرمل\nهند: مطلقة\nفهد: سعد وبدر", "ناصر(سالم,هند♀,فهد(سعد,بدر))", 0, 0),
            ("عيال ناصر:\n١- سالم: ما عنده\n٢- فهد: سعد\n٣- بدر: توفي", "ناصر(سالم,فهد(سعد),بدر†)", 0, 0),
            ("ناصر عياله: سالم وفهد\nسالم: متزوج\nفهد: علي", "ناصر(سالم,فهد(علي))", 0, 0),
            ("راشد\nالابن الأول: سالم\nعياله: علي\nالابن الثاني: ناصر\nعياله: فهد\nالبنت الكبرى: هند", "راشد(سالم(علي),ناصر(فهد),هند♀)", 0, 0),
            ("راشد\nالابن: سالم\nالبنت: هند", "راشد(سالم,هند♀)", 0, 0),
            ("ابوي: ماجد وعياله انا بدر واخوي نواف", "ماجد(بدر,نواف)", 0, 0),
            ("وابوي ماجد وعياله نواف وبدر", "ماجد(نواف,بدر)", 0, 0),
            ("عيال ماجد\nوجدي\nوليد", "ماجد(وجدي,وليد)", 0, 0),
            ("عيال ماجد: وليد ووجدي", "ماجد(وليد,وجدي)", 0, 0),
            ("بناتي: هند\nانا سالم\nابوي ناصر", "ناصر(سالم(هند♀))", 0, 0),
            ("سلام\nعيالي: سعد وفهد\nانا ناصر", "ناصر(سعد,فهد)", 0, 1),
            ("عيال سلام\nسعد\nسلام", "سلام(سعد,سلام)", 0, 0),
            ("بدر\nسالم\nناصر\nهذول عيال راشد", "راشد(بدر,سالم,ناصر)", 0, 0),
            ("بدر\nسالم\nهذول عيال راشد\nبدر عنده فهد", "راشد(بدر(فهد),سالم)", 0, 0),
            ("سالم\nأولاده من هند: سعد وفهد\nأولاده من منى: بدر", "سالم(سعد,فهد,بدر)", 0, 0),
            ("سالم\nأولاده من هند:\nسعد\nفهد\nأولاده من منى:\nبدر", "سالم(سعد,فهد,بدر)", 0, 0),
            ("عيال سالم\nفهد\nسعد\nدمتم بخير\nمكة المكرمة", "سالم(فهد,سعد)", 0, 2),
            ("عيال سالم\nفهد\nسعد\nجدة\n1446", "سالم(فهد,سعد)", 0, 2),
            ("عيال سالم\nفهد\nالرياض\nسعد\nجدة", "سالم(فهد,سعد)", 0, 1),
            ("عيال خالي سالم: سعد وفهد", "سالم(سعد,فهد)", 0, 0)
        ])
    }
    func testOppositeCasesTurkish() {
        all([
            ("Kemal\n Oğlu Can\n Kızı Ela\n Oğlu Efe", "Kemal(Can,Ela♀,Efe)", 0, 0),
            ("John\n son Tom\n son Joe\n daughter Amy", "John(Tom,Joe,Amy♀)", 0, 0),
            ("John's children: Tom, Joe\nTom's son Max\nJoe's daughter Amy", "John(Tom(Max),Joe(Amy♀))", 0, 0),
            ("Kemal'in çocukları kimler?\nCan, Efe", "Kemal(Can,Efe)", 0, 0),
            ("Kemal'in iki oğlu vardı, biri Can biri Efe", "Kemal(Can,Efe)", 0, 0),
            ("Kemal ailesi\nÇocukları: Can, Efe", "Kemal(Can,Efe)", 0, 0),
            ("Kemal hanımı Suzan\nçocukları: Can, Efe", "Kemal(Can,Efe)", 0, 1),
            ("Kemal'in çocukları: Can, Efe\nCan hanımı Suzan\nçocukları: Ali", "Kemal(Can(Ali),Efe)", 0, 1),
            ("Kemal'in çocukları: Can, Efe\nCan eşi Suzan\nEfe eşi Derya", "Kemal(Can,Efe)", 0, 2),
            ("Baba: Kemal\nAnne: Suzan\nÇocuk 1: Can\nÇocuk 2: Ela", "Kemal(Can,Ela♀)", 0, 0),
            ("Kemal\nOğlu Can\nTorunu Efe", "Kemal(Can(Efe))", 0, 0),
            ("Çocuklarım: Can, Ela\nBen Kemal\nBabam Hasan", "Hasan(Kemal(Can,Ela♀))", 0, 0),
            ("Hasan'ın çocukları: Can, Efe\nSelamlar\nBursa", "Hasan(Can,Efe)", 0, 2),
            ("John's children: Tom, Joe\nok thanks", "John(Tom,Joe)", 0, 1),
            ("John\nChild 1: Tom\nChild 2: Amy", "John(Tom,Amy)", 0, 0)
        ])
    }
    func testOrdinaryLists() {
        all([
            ("عيال حمد: راشد جوال 0501234567، فهد ٠٥٥٥٥٥٥٥٥٥", "حمد(راشد,فهد)", 0, 0),
            ("(عيال حمد: راشد، فهد)", "حمد(راشد,فهد)", 0, 0),
            ("عيال حمد\n(راشد)\n(فهد)", "حمد(راشد,فهد)", 0, 0),
            ("عيال حمد: راشد وفهد\nتصحيح: بدر مو فهد", "حمد(راشد,بدر)", 0, 0),
            ("عيال حمد: رحمة وصباح وسعد", "حمد(رحمة♀,صباح,سعد)", 0, 0),
            ("حمد\nعنده\nوديمة\nسعد", "حمد(وديمة♀,سعد)", 0, 0),
            ("حمد: راشد (مهندس)، فهد (دكتور)، بدر", "حمد(راشد,فهد,بدر)", 0, 0),
            ("اول واحد راشد\nثاني واحد فهد\nثالث واحد بدر\nوابوهم حمد", "حمد(راشد,فهد,بدر)", 0, 0),
            ("حمد\nزوجته الاولى: مها\nعيالها: راشد\nزوجته الثانية: هيا\nعيالها: فهد", "حمد(راشد,فهد)", 0, 2),
            ("حياكم الله\nهذي اسماء عيال حمد: راشد، فهد\nوشكرا على جهودكم\nالله يعطيكم العافية", "حمد(راشد,فهد)", 0, 3),
            ("Merhaba arkadaşlar\nKemal'in çocukları: Ali, Veli\nTeşekkürler, iyi günler", "Kemal(Ali,Veli)", 0, 2),
            ("Kemal\n- Ali, doktor\n- Veli, öğretmen", "Kemal(Ali,Veli)", 0, 0),
            ("Kemal: Ali (45 yaşında), Veli", "Kemal(Ali,Veli)", 0, 0),
            ("Kemal in çocukları Ali ve Veli", "Kemal(Ali,Veli)", 0, 0),
            ("Kemal nin çocukları: Ali, Veli\nAli nin oğlu Can", "Kemal(Ali(Can),Veli)", 0, 0),
            ("Kemal'in çocukları: Ali, Veli\nDüzeltme: Veli değil Can", "Kemal(Ali,Can)", 0, 0),
            ("Kemal\n1. eşi Ayşe\nÇocukları: Ali\n2. eşi Fatma\nÇocukları: Veli", "Kemal(Ali,Veli)", 0, 2),
            ("En büyükleri Ali\nOrtancası Veli\nEn küçükleri Can\nBabaları Kemal", "Kemal(Ali,Veli,Can)", 0, 0),
            ("Kemal'in çocukları: Ali, Veli\nTel: 0532 111 22 33", "Kemal(Ali,Veli)", 0, 1),
            ("Kemal'in çocukları:\nAli 0532 111 22 33\nVeli 0533 111 22 33", "Kemal(Ali,Veli)", 0, 0),
            ("Hi all\nKemal's kids: Ali and Omar\nThanks, take care", "Kemal(Ali,Omar)", 0, 2),
            ("Kemal\n- Ali, doctor\n- Omar, lives in Doha", "Kemal(Ali,Omar)", 0, 0),
            ("الاب: حمد\nالابناء: راشد، فهد\nالام: مها", "حمد(راشد,فهد)", 0, 0),
            ("الاب\nحمد\nالابناء\nراشد\nفهد", "حمد(راشد,فهد)", 0, 0),
            ("عيال حمد\nراشد\nفهد\nبس والله هذا اللي اذكره", "حمد(راشد,فهد)", 0, 1),
            ("حمد وله من الابناء: راشد وفهد", "حمد(راشد,فهد)", 0, 0),
            ("حمد خلف اثنين راشد وفهد", "حمد(راشد,فهد)", 0, 0),
            ("حمد أولاده ياسر، جمال\nالمدينة المنورة", "حمد(ياسر,جمال)", 0, 1)
        ])
    }
    func testParentsSonsAndCorrections() {
        all([
            ("En büyük çocuk Rüstem\nOrtanca Hamza\nEn küçük Hatun\nbabaları Halis", "Halis(Rüstem,Hamza,Hatun♀)", 0, 0),
            ("Halis'in çocukları: en büyük Rüstem, ortanca Hamza, en küçük Hatun", "Halis(Rüstem,Hamza,Hatun♀)", 0, 0),
            ("Halis'in çocukları: Büyük Ali, Küçük Ali", "Halis(Büyük Ali,Küçük Ali)", 0, 0),
            ("Halis'in çocukları: Ali, Son", "Halis(Ali,Son)", 0, 0),
            ("Ali'nin çocukları: Hasan, Zehra\npardon Zehra değil Zahide olacak", "Ali(Hasan,Zahide♀)", 0, 0),
            ("علي وعبدالله اخوان ابوهم حسين\nعلي عنده حسن", "حسين(علي(حسن),عبدالله)", 0, 0),
            ("الاخوان: حسن، يوسف\nابوهم: محمد", "محمد(حسن,يوسف)", 0, 0),
            ("عيال حمد: راشد، فهد\nابوهم حمد", "حمد(راشد,فهد)", 0, 1),
            ("عيال حمد: راشد وولده سالم وبنته هند، فهد", "حمد(راشد(سالم,هند♀),فهد)", 0, 0),
            ("Kemal'in oğlu Ali ve kızı Ayşe", "Kemal(Ali,Ayşe♀)", 0, 0),
            ("Kemal'in çocukları: Ali, Veli, kızı Ayşe", "Kemal(Ali,Veli,Ayşe♀)", 0, 0),
            ("Kemal'in çocukları: oğlu Ali, oğlu Can", "Kemal(Ali,Can)", 0, 0),
            ("Kemal's children: Ali and his son Can, Veli", "Kemal(Ali(Can),Veli)", 0, 0),
            ("عيال حمد: راشد\nفهد\nامهم مها", "حمد(راشد,فهد)", 0, 1),
            ("Kemal'in çocukları: Ali, Veli\nAnneleri Ayşe", "Kemal(Ali,Veli)", 0, 1),
            ("عيال حمد: راشد، فهد\nعيال فهد: سالم\nتصحيح: بدر مو فهد", "حمد(راشد,بدر(سالم))", 0, 0),
            ("عيال حمد: راشد، فهد\nتصحيح: راشد مو فهد", "حمد(راشد,فهد)", 0, 1),
            ("( عيال حمد:\nراشد\nفهد )", "حمد(راشد,فهد)", 0, 0),
            ("الجد\nحمد\nالاولاد\nراشد\nفهد", "حمد(راشد,فهد)", 0, 0)
        ])
    }
    func testFirstPersonAndTheirFather() {
        all([
            ("ابوي حمد\nانا راشد\nولدي سعد\nواخوي فهد", "حمد(راشد(سعد),فهد)", 0, 0),
            ("انا راشد\nولدي: سعد", "راشد(سعد)", 0, 0),
            ("انا فهد\nابوي حمد\nواخوي راشد وولده سالم", "حمد(فهد,راشد(سالم))", 0, 0),
            ("Babam Hasan\nBen Ali\nOğlum Can\nKızım Ela", "Hasan(Ali(Can,Ela♀))", 0, 0),
            ("Ali\nVeli\nBunların babası Kemal", "Kemal(Ali,Veli)", 0, 0),
            ("راشد وفهد وابوهم حمد", "حمد(راشد,فهد)", 0, 0),
            ("اول واحد راشد\nثاني واحد فهد\nوابوهم: حمد", "حمد(راشد,فهد)", 0, 0)
        ])
    }
    /// The bold first line of the app's own message is the family; a bold name above his children is their father.
    func testBoldFirstLine() {
        for (t, tree, title) in [("*الفهيد*\n\n*مشاري*: سالم، خالد\n*سالم بن مشاري*: فهد", "مشاري(سالم(فهد),خالد)", "الفهيد"), ("*Korkmazgil*\n\n*Hasan*: Ali, Veli", "Hasan(Ali,Veli)", "Korkmazgil")] {
            let r = read(t); XCTAssertEqual(shape(r.family), tree); XCTAssertTrue(r.proposal.questions.isEmpty, t); XCTAssertEqual(r.proposal.suggestedFamilyName, title)
        }
        all([
            ("*ناصر*\n- راشد\n- خالد", "ناصر(راشد,خالد)", 0, 0),
            ("*سالم*\n\n*سالم*: راشد، خالد", "سالم(راشد,خالد)", 0, 0),
            ("*سالم*\n\n*راشد*: علي، فهد", "راشد(علي,فهد)", 1, 0)
        ])
    }
    /// What is really open is asked, and both fathers are offered.
    func testOpenCasesAreAsked() {
        question("راشد\nالابن الأول: سالم\nعياله: علي\nالابن الثاني: ناصر\nعياله: فهد\nالبنت: هند", ["هند"], 2)
        question("عيال حمد: راشد، ولده سالم، فهد", ["سالم"], 2)
        question("Kemal'in çocukları: Ali, oğlu Can, Veli", ["Can"], 2)
        question("Hasan\nOğlu Ali\nAli'nin oğlu Can\noğlu Veli", ["Veli"], 3)
        question("Kemal'in oğlu Can\nCan'ın oğlu Efe\noğlu Ali\nAli'nin oğlu Veli", ["Ali"], 2)
        question("الجد حسن\nابناءه: حسين، محمد\nاحفاده من حسين: حسن، جواد", ["حسن", "جواد"], 3)
        question("عيال عمتي\nسالم\nفهد", ["سالم", "فهد"], 1)
        question("الابن الأول: سالم\nالابن الثاني: ناصر\nالبنت: هند", ["سالم", "ناصر", "هند"], 1)
    }
    func testRemarksAreKeptWithHim() {
        note("عيال ناصر\nسالم: متزوج\nفهد: سعد", "سالم", "متزوج"); note("عيال خالد\nسعد: متزوج ولا عنده عيال\nفهد", "سعد", "متزوج ولا عنده عيال")
        note("عيال سعد\nعلي: ما عنده\nبدر", "علي", "ما عنده"); note("Hasan'ın çocukları\nAyşe: dul\nAli: Can", "Ayşe", "dul")
        note("Kemal\n- Ali\n- Veli askerde şehit oldu", "Veli", "askerde şehit oldu")
        let r = read("عيال ناصر\nسالم: توفي ١٤٠٠\nفهد: توفي\nبدر"); XCTAssertEqual(shape(r.family), "ناصر(سالم†,فهد†,بدر)")
    }
}
