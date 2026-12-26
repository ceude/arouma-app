import XCTest
@testable import AroumaCore

/// How a pasted list meets the tree: who is meant, what is asked, and what the user can answer.
final class ImportQuestionTests: XCTestCase {
    /// Pastes, gives the answers one after the other (always to the first question) and compares the tree and the number of open questions.
    @discardableResult func check(_ t: String, _ wanted: String, into f: Family? = nil, page: Person.ID? = nil, _ answers: [ImportAnswer] = [], open: Int = 0, file: StaticString = #filePath, line: UInt = #line) -> ImportProposal {
        var p = ImportProposal(text: t, into: f ?? empty(Letters.hasArabic(t) ? .ar : .tr), childrenOf: page)
        for a in answers { guard let q = p.questions.first else { XCTFail("no question left for \(a)", file: file, line: line); break }; p.answer(q.id, a) }
        var e = FamilyEditor(p.family); XCTAssertNoThrow(try p.apply(to: &e), file: file, line: line)
        XCTAssertEqual(shape(e.family), wanted, t, file: file, line: line)
        XCTAssertEqual(p.questions.count, open, "\(t)\n\(p.questions.map { "\($0.names) \($0.text(.ar)) \($0.choices.map { $0.title[.ar] })" })", file: file, line: line)
        return p
    }
    func plate(_ title: String, _ founder: String) -> Family { Family(title: title, founder: founder, language: Letters.hasArabic(founder) ? .ar : .tr, founderPassedAway: true) }

    // MARK: the oldest ancestor on the first line
    func testListBeginsWithTheOldestAncestor() {
        let m = plate("Karaduman", "Mustafa Karaduman"), r = plate("المطوع", "راشد")
        for t in ["Mustafa\nHüseyin\nAli", "Mustafa Karaduman\nHüseyin\nAli", "MUSTAFA\nHUSEYIN\nALI", "- Mustafa\n- Hüseyin\n- Ali", "Dedemin adı Mustafa\nHüseyin\nAli", "Hacı Mustafa\n\nHüseyin\nAli", "Dede: Mustafa\nHüseyin\nAli", "Mustafa (rahmetli)\nHüseyin\nAli"] {
            check(t, "Mustafa†(Hüseyin,Ali)", into: m); check(t, "Mustafa†(Hüseyin,Ali)", into: m, page: 1)
        }
        for t in ["راشد\nسالم بن راشد\nفهد بن راشد", "راشد المطوع\nسالم\nفهد", "الجد: راشد\nسالم بن راشد\nفهد بن راشد", "الجد راشد\nسالم\nفهد", "راشد رحمه الله\nسالم\nفهد", "الشيخ راشد\nسالم\nفهد", "راشد:\nسالم\nفهد"] { check(t, "راشد†(سالم,فهد)", into: r) }
        check("راشد\nسالم بن راشد\nفهد بن راشد", "راشد†(سالم,فهد)", into: plate("المطوع", "راشد بن محمد"))
        check("MUSTAFA\nHUSEYIN: KEMAL, OMER\nALI: YUSUF\nZELIHA", "Mustafa†(Hüseyin(Kemal,Ömer),Ali(Yusuf),Zeliha♀)", into: m)
        check("راشد\nسالم بن راشد\nفهد بن راشد\nمحمد بن سالم\nوليد بن فهد", "راشد†(سالم(محمد),فهد(وليد))", into: r)
        check("راشد\n\nسالم\n\nفهد\n\nوليد", "راشد†(سالم,فهد,وليد)", into: r)          // an empty line after every name
        check("Mustafa\nHüseyin\nAli\nHüseyin: Kemal, Orhan, Can", "Mustafa(Hüseyin(Kemal,Orhan,Can),Ali)", into: family("Mustafa(Hüseyin(Kemal,Orhan),Ali)"))
        // the page of somebody else, and a tree that has the names already
        check("راشد\nعلي\nسعد", "ناصر(راشد(علي,سعد),خالد)", into: family("ناصر(راشد,خالد)"), page: 1)
        let p = check("Mustafa\nHüseyin\nAli\nRecep", "Mustafa(Hüseyin,Ali,Recep)", into: family("Mustafa(Hüseyin,Ali)")); XCTAssertEqual(p.known, ["Hüseyin", "Ali"])
    }
    /// The same name lower down in the list, a longer name, or a tree with namesakes: nothing is decided in silence.
    func testNotEveryListBeginsWithTheOldestAncestor() throws {
        let r = plate("المطوع", "راشد")
        check("سالم\nراشد\nفهد", "راشد†", into: r, open: 1)
        check("سالم\nفهد", "راشد†", into: r, open: 1)
        check("Mustafa Kemal\nHüseyin", "Mustafa†", into: plate("Karaduman", "Mustafa"), open: 1)          // a double name is another man
        check("خلف\nهادي\nوليد", "راشد†", into: r, open: 1)
        check("راشد\nسالم\nفهد\n\nمحمد\nعلي", "راشد†(سالم,فهد)", into: r, open: 1); check("راشد\n\nسالم\nفهد\n\nمحمد\nعلي", "راشد†(سالم,فهد)", into: r, open: 1)          // an empty line may begin another family
        XCTAssertEqual(ImportProposal(text: "Mustafa, Hüseyin, Ali", into: plate("Karaduman", "Mustafa Karaduman")).questions.first?.choices.map { $0.title[.tr] }, ["Mustafa Karaduman’ın kendisi"]); check("Mustafa, Hüseyin, Ali", "Mustafa†(Hüseyin,Ali)", into: plate("Karaduman", "Mustafa Karaduman"), [.person(1), .childOf(1)])
        // nobody becomes his own father, whatever is tapped
        check("سالم\nفهد\nراشد", "راشد†(سالم,فهد)", into: r, [.childOf(1)], open: 1); check("سالم\nفهد\nراشد", "راشد†(سالم,فهد)", into: r, [.childOf(1), .same])
        let f = family("Mustafa(Hüseyin(Mustafa,Kemal),Ali)"), q = try XCTUnwrap(ImportProposal(text: "Mustafa\nYusuf\nDeniz", into: f).questions.only)
        XCTAssertEqual(q.kind, .whichPerson); XCTAssertEqual(q.choices.count, 3); XCTAssertEqual(q.names, ["Yusuf", "Deniz"])
        check("Mustafa\nYusuf\nDeniz", "Mustafa(Hüseyin(Mustafa,Kemal),Ali,Yusuf,Deniz)", into: f, [q.choices[0].answer]); check("Mustafa\nYusuf\nDeniz", "Mustafa(Hüseyin(Mustafa(Yusuf,Deniz),Kemal),Ali)", into: f, [q.choices[1].answer])
    }

    // MARK: grandchildren
    func testGrandchildrenAskForTheSon() throws {
        for (t, elder, sons) in [("Mustafa: Hüseyin, Ali\nMustafa'nın torunları: Kemal, Can", "Mustafa", ["Mustafa oğlu Hüseyin", "Mustafa oğlu Ali"]), ("Mustafa: Hüseyin, Ali\nHüseyin: Kemal, Orhan\nTorunları: Emre, Umut", "Hüseyin", ["Hüseyin oğlu Kemal", "Hüseyin oğlu Orhan"]),
                                 ("Mustafa: Hüseyin, Ali\nHüseyin'in torunları: Emre, Barış", "Hüseyin", []), ("Mustafa'nın çocukları: Hüseyin, Ali\nTorunları:\n- Can\n- Umut", "Mustafa", ["Mustafa oğlu Hüseyin", "Mustafa oğlu Ali"])] {
            let q = try XCTUnwrap(ImportProposal(text: t, into: empty(.tr)).questions.only, t); XCTAssertTrue(q.text(.tr).contains(elder), q.text(.tr)); XCTAssertTrue(q.allowsNewFather)
            XCTAssertEqual(q.choices.filter { $0.answer != .separate }.map { $0.title[.tr] }, sons, t)
        }
        for t in ["أحفاد خالد: فهد، وليد", "أحفاد خالد:\nفهد\nوليد", "أحفاد خالد بن ناصر: فهد، وليد"] {
            let q = try XCTUnwrap(ImportProposal(text: t, into: family("ناصر(راشد(علي),خالد(سعد,هادي))")).questions.only, t); XCTAssertEqual(q.choices.filter { $0.answer != .separate }.map { $0.title[.ar] }, ["سعد بن خالد", "هادي بن خالد"], t); XCTAssertTrue(q.text(.ar).contains("أحفاد خالد"))
            check(t, "ناصر(راشد(علي),خالد(سعد(فهد,وليد),هادي))", into: family("ناصر(راشد(علي),خالد(سعد,هادي))"), [q.choices[0].answer])
        }
        // his son is not there yet, or he himself is not: the name that is typed goes between them
        check("Hüseyin'in torunları: Emre, Murat", "Mustafa(Hüseyin(Kemal(Emre,Murat)),Ali)", into: family("Mustafa(Hüseyin,Ali)"), [.childOfNew("Kemal")])
        check("Ahmet'in torunları: Kerem, Defne", "Ahmet(Hasan(Kerem,Defne♀))", [.childOfNew("Hasan")])
        check("أحفاده: فهد، سعد", "ناصر(راشد(علي(فهد,سعد)),خالد)", into: family("ناصر(راشد(علي),خالد)"), page: 1, [.childOf(2)])
        // the names wait with the family and know their grandfather there, too
        let r = read("Mustafa: Hüseyin, Ali\nMustafa'nın torunları: Kemal, Orhan"), back = ImportProposal(pendingOf: r.family), q = try XCTUnwrap(back.questions.only)
        XCTAssertEqual(q.choices.prefix(2).map(\.answer), [.childOf(2), .childOf(3)]); XCTAssertTrue(q.text(.tr).contains("Mustafa"))
        let kept = try JSONDecoder().decode([ImportEntry].self, from: JSONEncoder().encode(r.family.pending)); XCTAssertEqual(kept, r.family.pending)
        check("Mustafa'nın çocukları: Hüseyin, Ali", "Mustafa(Hüseyin,Ali)")
    }

    // MARK: the same list again
    func testTheSameListWithNews() {
        let a = family("Mustafa(Hüseyin(Kemal,Mustafa),Ali)"), first = "Mustafa: Hüseyin, Ali\nHüseyin: Kemal, Mustafa"
        check(first, shape(a), into: a)
        check(first + "\nAli: Yusuf", "Mustafa(Hüseyin(Kemal,Mustafa),Ali(Yusuf))", into: a)
        check("Mustafa: Hüseyin, Ali, Recep\nHüseyin: Kemal, Mustafa, Umut", "Mustafa(Hüseyin(Kemal,Mustafa,Umut),Ali,Recep)", into: a)
        check("Mustafa'nın çocukları: Hüseyin, Ali\nHüseyin'in çocukları: Kemal, Mustafa\nKemal'in oğlu Can", "Mustafa(Hüseyin(Kemal(Can),Mustafa),Ali)", into: a)
        check("أبناء ناصر: راشد، خالد\nأبناء راشد: ناصر، علي\nأبناء خالد: هادي", "ناصر(راشد(ناصر,علي),خالد(هادي))", into: family("ناصر(راشد(ناصر,علي),خالد)"))
        let big = family("Mustafa(Hüseyin(Kemal(Murat,Emre,Elif♀),Orhan,Mustafa),Ali(Yusuf,Mustafa,Kemal),Zeliha♀)")
        check("Mustafa: Hüseyin, Ali, Zeliha\nHüseyin: Kemal, Orhan, Mustafa\nKemal: Murat, Emre, Elif, Deniz\nAli: Yusuf, Mustafa, Kemal, Sibel", "Mustafa(Hüseyin(Kemal(Murat,Emre,Elif♀,Deniz),Orhan,Mustafa),Ali(Yusuf,Mustafa,Kemal,Sibel♀),Zeliha♀)", into: big)
        // twice inside one text
        check("Mustafa: Hüseyin, Ali\nHüseyin: Kemal, Orhan\nMustafa: Hüseyin, Ali\nHüseyin: Kemal, Orhan, Sevgi\nAli: Yusuf", "Mustafa(Hüseyin(Kemal,Orhan,Sevgi♀),Ali(Yusuf))"); check(first + "\n" + first + "\nAli: Yusuf", "Mustafa(Hüseyin(Kemal,Mustafa),Ali(Yusuf))")
        check("أبناء ناصر: راشد، خالد\nأبناء ناصر: راشد، خالد، وليد", "ناصر(راشد,خالد,وليد)"); check("Mustafa: Hüseyin, Ali\nAli: Veli\nAli: Veli, Can", "Mustafa(Hüseyin,Ali(Veli,Can))"); check("MUSTAFA: HUSEYIN, ALI\nHUSEYIN: KEMAL, OMER\nHüseyin: Kemal, Ömer, Orhan", "Mustafa(Hüseyin(Kemal,Ömer,Orhan),Ali)")
        let known = check("ناصر: راشد\nراشد: علي\nناصر: راشد، خالد، هادي", "ناصر(راشد(علي),خالد,هادي)", into: family("ناصر(راشد,خالد)")); XCTAssertEqual(known.known, ["خالد"])
        check("أبناء ناصر: راشد، راشد", "ناصر(راشد)", open: 1)          // twice under one heading stays a question
    }
    /// A grandson with the name of his grandfather has sons called like his uncles: that is no second copy of the list.
    func testNamesakesAreNoSecondCopy() {
        check("أبناء ناصر: راشد، خالد\nأبناء راشد: ناصر، علي\nأبناء ناصر بن راشد: راشد، خالد", "ناصر(راشد(ناصر(راشد,خالد),علي),خالد)")
        check("Ali: Can, Umut\nCan: Ali\nUmut: Deniz", "Ali(Can(Ali),Umut(Deniz))")
        let p = ImportProposal(text: "أبناء ناصر: تركي", into: family("ناصر(راشد(ناصر),خالد(ناصر))")); XCTAssertEqual(p.questions.only?.choices.count, 3)          // still open: nothing tells which of them
    }
    /// The same man is never offered twice, as somebody of the tree and as somebody of the list.
    func testNobodyIsOfferedTwice() {
        for t in ["Mustafa: Hüseyin\nHüseyin: Can", "Mustafa: Hüseyin, Umut\nHüseyin: Can\nHüseyin: Barış", "Hüseyin: Can\nMustafa: Hüseyin, Ali"] {
            for q in ImportProposal(text: t, into: family("Mustafa(Hüseyin(Kemal,Mustafa),Ali(Mustafa))")).questions { for l in Language.allCases { let n = q.choices.map { $0.title[l] }.map { $0.components(separatedBy: " · ")[0] }; XCTAssertEqual(Set(n).count, n.count, "\(t) \(n)") } }
        }
    }

    // MARK: fathers without a father
    func testOneQuestionForAllFathers() throws {
        let m = plate("Karaduman", "Mustafa Karaduman"), t = "HUSEYIN: KEMAL, OMER\nALI: YUSUF\nHASAN: CEM\nOSMAN: NURI", all = "Mustafa†(Hüseyin(Kemal,Ömer),Ali(Yusuf),Hasan(Cem),Osman(Nuri))"
        let q = try XCTUnwrap(ImportProposal(text: t, into: m).questions.only); XCTAssertEqual(q.choices.map(\.answer), [.childOf(1), .separate]); XCTAssertEqual(q.names.count, 4); XCTAssertTrue(q.allowsNewFather)
        check(t, all, into: m, [.childOf(1)]); check(t, all, into: m, page: 1)                          // from the page of a person no question at all
        check(t, "Mustafa†(Hüseyin(Kemal,Ömer))", into: m, [.separate, .childOf(1)], open: 3)
        check(t, "Mustafa†(Hüseyin(Kemal,Ömer),Ali(Yusuf),Hasan(Cem),Osman(Nuri))", into: m, [.separate, .childOf(1), .childOf(1), .childOf(1), .childOf(1)])
        check("Can'ın çocukları: Umut\nDeniz'in çocukları: Barış", "Mustafa†(Can(Umut),Deniz(Barış))", into: m, [.childOf(1)])
        check("عيال سالم: محمد وعلي\nعيال فهد: يوسف\nعيال وليد: هادي", "راشد†(سالم(محمد,علي),فهد(يوسف),وليد(هادي))", into: plate("المطوع", "راشد"), page: 1)
        // plain names share theirs as well, and can be taken apart
        check("Hüseyin\nAli\nZeliha", "Mustafa†(Hüseyin)", into: m, [.separate, .childOf(1)], open: 2)
        // one father more than the tree knows is still one question
        check("ناصر: راشد، خالد\nسعد: فهد", "ناصر(راشد(علي),خالد)", into: family("ناصر(راشد(علي),خالد)"), open: 1)
    }
    func testFathersWithoutAFatherInAnEmptyTree() throws {
        let t = "عيال سالم: محمد وعلي\nعيال فهد: يوسف واحمد\nعيال ناصر: جاسم", q = try XCTUnwrap(ImportProposal(text: t, into: empty()).questions.only)
        XCTAssertEqual(q.names, ["سالم", "فهد", "ناصر"]); XCTAssertTrue(q.allowsNewFather)
        check(t, "راشد(سالم(محمد,علي),فهد(يوسف,احمد),ناصر(جاسم))", [.childOfNew("راشد")]); check(t, "مبارك(راشد(سالم(محمد,علي),فهد(يوسف,احمد),ناصر(جاسم)))", [.childOfNew("راشد بن مبارك")])
        check("Hüseyin'in çocukları: Kemal\nAli'nin çocukları: Can, Umut", "Mustafa(Hüseyin(Kemal),Ali(Can,Umut))", [.childOfNew("Mustafa")])
        // «the oldest ancestor» is there once, and does not go round in a circle
        var p = ImportProposal(text: t, into: empty()), n = 0; while let q = p.questions.first(where: { $0.choices.contains { $0.answer == .oldest } }), n < 9 { p.answer(q.id, .oldest); n += 1 }
        XCTAssertEqual(n, 1); XCTAssertTrue(p.questions.allSatisfy { $0.allowsNewFather && $0.choices.contains { if case .childOfEntry = $0.answer { return true }; return false } })
        // a list that says who the oldest is needs no question
        check("ناصر: راشد، خالد\nراشد: علي", "ناصر(راشد(علي),خالد)"); check("Ahmet: Ali, Veli\nAli: Umut", "Ahmet(Ali(Umut),Veli)"); check("سالم: محمد، علي", "سالم(محمد,علي)")
    }

    // MARK: «this is not a name»
    func testEveryQuestionCanLeaveTheNamesOut() throws {
        let f = family("ناصر(راشد(علي),خالد(علي))")
        for (t, g) in [("Mustafa'nın çocukları Hüseyin, Ali\nkapı\npencere", empty(.tr)), ("أبناء علي: فهد", f), ("أبناء جابر: فهد", f), ("خلف\nهادي", f), ("ناصر: راشد، راشد", f), ("أحفاد خالد: فهد", f), ("سعد راشد ناصر", f), ("أبناء جابر: فهد\nأبناء مبارك: بدر", f), ("ناصر\nسعد\nراشد بن سعد", f)] {
            var p = ImportProposal(text: t, into: g), n = 0; XCTAssertFalse(p.questions.isEmpty, t)
            while let q = p.questions.first, n < 9 { XCTAssertTrue(q.allowsLeaveOut); p.answer(q.id, .leaveOut); n += 1 }
            XCTAssertTrue(p.questions.isEmpty, t); XCTAssertFalse(p.thrownOut.isEmpty, t); var e = FamilyEditor(g); try p.apply(to: &e); XCTAssertTrue(e.family.pending.isEmpty, t); if g.count > 0 { XCTAssertEqual(shape(e.family), shape(g), t) }
        }
        // also when the names have been waiting with the family; names that were not in the question stay
        let r = read("أبناء جابر: فهد\nأبناء علي: بدر", into: f); var p = ImportProposal(pendingOf: r.family); XCTAssertEqual(p.questions.count, 2); let q = try XCTUnwrap(p.questions.first { $0.names == ["فهد"] })
        p.answer(q.id, .leaveOut); XCTAssertTrue(p.canApply); var e = FamilyEditor(r.family); try p.apply(to: &e); XCTAssertEqual(e.family.pending.filter { !$0.isReference }.map(\.name), ["بدر"]); XCTAssertEqual(shape(e.family), shape(f))
    }

    /// Whatever is added or changed can be read on the page before.
    func testNewsShowsEverything() {
        XCTAssertEqual(ImportProposal(text: "ناصر", into: empty()).news(.ar), ["ناصر"]); XCTAssertEqual(ImportProposal(text: "ناصر: راشد", into: empty()).news(.ar), ["ناصر: ابنه راشد"])
        let p = ImportProposal(text: "ناصر: راشد (متوفى)، وليد", into: family("ناصر(راشد,خالد)")); XCTAssertEqual(p.news(.ar), ["ناصر: ابنه وليد", "راشد بن ناصر: صار: رحمه الله"])
        for t in ["Mustafa: Hüseyin, Ali\nHüseyin: Kemal\nCan: Umut", "Mustafa\nHüseyin\nAli", "Mustafa'nın çocukları: Hüseyin (ö. 1990)"] {
            let q = ImportProposal(text: t, into: family("Mustafa(Hüseyin)")), lines = q.news(.tr).joined(separator: "\n"); XCTAssertEqual(q.additions.filter { !lines.contains($0.name) }.map(\.name), []); XCTAssertEqual(q.canApply, !lines.isEmpty, t)
        }
    }

    // MARK: a name above his children
    func testNameAloneAboveHisChildren() {
        for t in ["عيال راشد: سالم، فهد\nسالم\nالاولاد: محمد، علي\nفهد\nالاولاد: يوسف", "راشد\nالاولاد: سالم، فهد\nسالم\nالاولاد: محمد، علي\nفهد\nالاولاد: يوسف", "راشد: سالم، فهد\nسالم\nعياله: محمد، علي\nفهد\nعياله: يوسف"] { check(t, "راشد(سالم(محمد,علي),فهد(يوسف))"); check(t, "راشد†(سالم(محمد,علي),فهد(يوسف))", into: plate("المطوع", "راشد")) }
        check("Mustafa\nÇocukları\n- Hüseyin\n- Ali\nHüseyin\nÇocukları\n- Kemal\n- Can", "Mustafa(Hüseyin(Kemal,Can),Ali)"); check("Mustafa: Hüseyin, Ali\nHüseyin\nÇocukları: Umut, Deniz", "Mustafa(Hüseyin(Umut,Deniz),Ali)")
        // not listed before: his father is asked for, and tapping one never makes a second child of the same name
        check("سالم\nالابناء: محمد، علي\nالبنات: نورة", "راشد†(سالم(محمد,علي,نورة♀))", into: plate("المطوع", "راشد"), [.childOf(1)])
        check("سالم\nالابناء: محمد، علي", "راشد(سالم(محمد,علي),فهد)", into: family("راشد(سالم,فهد)"))
        check("- سالم\n- فهد\nأبناء خالد: بدر", "راشد†(سالم,فهد)", into: plate("المطوع", "راشد"), [.childOf(1)], open: 1)
    }
    func testTheFatherJustAboveComesFirst() throws {
        let f = plate("المطوع", "راشد")
        for (t, son) in [("عيال راشد: سالم\nعيال سالم: محمد، بدر\nعلي", "سالم بن راشد"), ("Mustafa: Hüseyin\nHüseyin: Kemal\nCan", "Mustafa oğlu Hüseyin"), ("أبناء ناصر: خالد\nأبناء خالد: سعد، فهد\nهادي", "خالد بن ناصر")] {
            let p = ImportProposal(text: t, into: Letters.hasArabic(t) && t.contains("راشد") ? f : empty(Letters.hasArabic(t) ? .ar : .tr)); guard let q = p.questions.only else { XCTFail("\(t) \(p.questions.map(\.names))"); continue }
            XCTAssertEqual(q.choices.first?.title[Letters.hasArabic(t) ? .ar : .tr], son)
            // the names that wait keep this guess
            var e = FamilyEditor(p.family); try p.apply(to: &e); XCTAssertEqual(ImportProposal(pendingOf: e.family).questions.only?.choices.first?.title[Letters.hasArabic(t) ? .ar : .tr], son)
        }
    }
}
