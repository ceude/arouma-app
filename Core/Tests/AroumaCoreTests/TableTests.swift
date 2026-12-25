import XCTest
@testable import AroumaCore

final class TableTests: XCTestCase {
    func check(_ rows: [[String]], _ wanted: String, into f: Family? = nil, questions: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let r = table(rows, into: f, file: file, line: line)
        XCTAssertEqual(shape(r.family), wanted, file: file, line: line)
        XCTAssertEqual(r.proposal.questions.count, questions, "\(r.proposal.questions.map { $0.text(.ar) + $0.names.joined() })", file: file, line: line)
    }
    // MARK: layouts
    func testNameAndFather() { check([["الاسم", "الأب"], ["راشد", "ناصر"], ["خالد", "ناصر"], ["علي", "راشد"]], "ناصر(راشد(علي),خالد)") }
    func testFatherFirst() { check([["اسم الأب", "الاسم"], ["ناصر", "راشد"], ["ناصر", "خالد"], ["راشد", "علي"]], "ناصر(راشد(علي),خالد)") }
    func testNameFatherGrandfather() { check([["الاسم", "اسم الأب", "اسم الجد"], ["علي", "راشد", "ناصر"], ["علي", "خالد", "ناصر"], ["فهد", "علي", "خالد"], ["سعد", "علي", "راشد"]], "ناصر(راشد(علي(سعد)),خالد(علي(فهد)))") }
    func testNumbers() { check([["الرقم", "الاسم", "رقم الأب"], ["1", "ناصر", ""], ["2", "راشد", "1"], ["3", "خالد", "1"], ["4", "علي", "2"], ["5", "علي", "3"]], "ناصر(راشد(علي),خالد(علي))") }
    func testNumbersInAnyOrder() { check([["id", "name", "father id"], ["4", "Ali", "2"], ["2", "Omar", "1"], ["1", "Nasir", ""]], "Nasir(Omar(Ali))") }
    func testArabicDigitNumbers() { check([["الرقم", "الاسم", "رقم الأب"], ["١", "ناصر", ""], ["٢", "راشد", "١"], ["٣", "علي", "٢"]], "ناصر(راشد(علي))") }
    func testRingInNumbers() { let r = table([["id", "name", "father id"], ["1", "Ali", "2"], ["2", "Omar", "1"], ["3", "Can", "3"]]); XCTAssertEqual(r.family.allPeople.count, r.family.count) }
    func testGenerations() { check([["الجيل الأول", "الجيل الثاني", "الجيل الثالث"], ["ناصر", "راشد", "علي"], ["", "", "سعد"], ["", "خالد", "علي"], ["", "فهد", ""]], "ناصر(راشد(علي,سعد),خالد(علي),فهد)") }
    func testGenerationsWithoutHeading() { check([["ناصر", "", ""], ["", "راشد", ""], ["", "", "علي"], ["", "", "سعد"], ["", "خالد", ""]], "ناصر(راشد(علي,سعد),خالد)") }
    func testGenerationsRepeated() { check([["1. kuşak", "2. kuşak", "3. kuşak"], ["Nasuh", "Raşit", "Ali"], ["Nasuh", "Raşit", "Veli"], ["Nasuh", "Halit", "Ali"]], "Nasuh(Raşit(Ali,Veli),Halit(Ali))") }
    func testGrandfatherFatherSon() { check([["الجد", "الأب", "الابن"], ["ناصر", "راشد", "علي"], ["ناصر", "خالد", "سعد"]], "ناصر(راشد(علي),خالد(سعد))") }
    func testWithoutHeadingNameFather() { check([["راشد", "ناصر"], ["خالد", "ناصر"], ["علي", "راشد"], ["سعد", "راشد"]], "ناصر(راشد(علي,سعد),خالد)") }
    func testWithoutHeadingNumbers() { check([["1", "Nasuh", ""], ["2", "Raşit", "1"], ["3", "Halit", "1"], ["4", "Ali", "2"]], "Nasuh(Raşit(Ali),Halit)") }
    func testOneColumnOfLineages() { check([["الاسم"], ["سعد بن راشد بن ناصر"], ["علي بن راشد بن ناصر"], ["فهد بن خالد بن ناصر"]], "ناصر(راشد(سعد,علي),خالد(فهد))") }
    func testTurkishHeadings() { check([["Sıra", "Adı", "Baba adı", "Durum"], ["1", "Raşit", "Nasuh", "rahmetli"], ["2", "Halit", "Nasuh", "sağ"], ["3", "Ali", "Raşit", ""]], "Nasuh(Raşit†(Ali),Halit)") }
    func testEnglishHeadings() { check([["Name", "Father's name", "Sex"], ["Ali", "Omar", "M"], ["Maryam", "Omar", "F"]], "Omar(Ali,Maryam♀)") }
    func testTitleAboveHeading() { let r = table([["شجرة العائلة", ""], ["", ""], ["الاسم", "الأب"], ["راشد", "ناصر"]]); XCTAssertEqual(shape(r.family), "ناصر(راشد)"); XCTAssertEqual(r.proposal.skipped.first?.line, 1) }
    func testRepeatedHeading() { check([["الاسم", "الأب"], ["راشد", "ناصر"], ["الاسم", "الأب"], ["خالد", "ناصر"]], "ناصر(راشد,خالد)") }
    func testTotalLine() { check([["الاسم", "الأب"], ["راشد", "ناصر"], ["المجموع", "1"]], "ناصر(راشد)") }
    func testUnknownColumnsAreLeftOut() { check([["الاسم", "الأب", "الجوال", "المدينة"], ["راشد", "ناصر", "0501234567", "الرياض"]], "ناصر(راشد)") }
    // MARK: what else a row says
    func testAllColumns() throws {
        let r = table([["الاسم", "الأب", "الجنس", "الحالة", "الميلاد", "الوفاة", "الأم", "ملاحظات"], ["راشد", "ناصر", "ذكر", "متوفى", "1350", "1410/3/12", "منيرة", "طبيب"], ["نورة", "ناصر", "أنثى", "حية", "1355", "", "", ""]])
        XCTAssertEqual(shape(r.family), "ناصر(راشد†,نورة♀)"); let p = r.family.children(of: r.family.rootID!)[0]
        XCTAssertEqual(p.birth, LifeDate(.hijri, 1350)); XCTAssertEqual(p.death, LifeDate(.hijri, 1410, 3, 12)); XCTAssertEqual(p.mother, "منيرة"); XCTAssertEqual(p.note, "طبيب")
    }
    func testLateInsideTheName() { check([["الاسم", "الأب"], ["راشد رحمه الله", "ناصر رحمه الله"], ["خالد", "ناصر"]], "ناصر†(راشد†,خالد)") }
    func testNameHoldsTheLineage() { check([["الاسم", "الأب"], ["علي بن راشد", "راشد"], ["راشد بن ناصر", "ناصر"]], "ناصر(راشد(علي))") }
    func testSameNamesAreAsked() throws {
        let r = table([["الاسم", "الأب"], ["راشد", "ناصر"], ["خالد", "ناصر"], ["علي", "راشد"], ["علي", "خالد"], ["فهد", "علي"]])
        XCTAssertEqual(shape(r.family), "ناصر(راشد(علي),خالد(علي))"); let q = try XCTUnwrap(r.proposal.questions.first); XCTAssertEqual(q.kind, .whichPerson); XCTAssertTrue(q.names.contains("فهد"))
    }
    func testIntoFamily() { check([["الاسم", "الأب"], ["راشد", "ناصر"], ["علي", "راشد"]], "ناصر(راشد(علي),خالد)", into: family("ناصر(راشد,خالد)")) }
    func testColumnsAreNamed() { let p = ImportProposal(table: Table(rows: [["الاسم", "الأب"], ["راشد", "ناصر"]]), into: empty()); XCTAssertEqual(p.reading.columns.map(\.ar), ["الاسم", "الأب"]) }
    // MARK: files of text
    func file(_ d: Data, _ name: String = "list.csv") throws -> String { var e = FamilyEditor(empty()); let p = try ImportProposal(file: d, name: name, into: e.family); try p.apply(to: &e); return shape(e.family) }
    func testComma() throws { XCTAssertEqual(try file(Data("الاسم,الأب\nراشد,ناصر\n".utf8)), "ناصر(راشد)") }
    func testSemicolon() throws { XCTAssertEqual(try file(Data("İsim;Baba\nRaşit;Nasuh\nHalit;Nasuh\n".utf8)), "Nasuh(Raşit,Halit)") }
    func testTab() throws { XCTAssertEqual(try file(Data("الاسم\tالأب\nراشد\tناصر\n".utf8), "list.tsv"), "ناصر(راشد)") }
    func testArabicComma() throws { XCTAssertEqual(try file(Data("الاسم؛الأب\nراشد؛ناصر\nخالد؛ناصر\n".utf8)), "ناصر(راشد,خالد)") }
    func testQuotes() throws { XCTAssertEqual(try file(Data("\u{FEFF}\"الاسم\",\"الأب\"\r\n\"راشد\",\"ناصر\"\r\n\"خالد\",\"ناصر\"".utf8)), "ناصر(راشد,خالد)") }
    func testSeparatorLine() throws { XCTAssertEqual(try file(Data("sep=;\nName;Father\nAli;Omar".utf8)), "Omar(Ali)") }
    func testUTF16() throws {
        let t = "الاسم\tالأب\nراشد\tناصر\n", little = t.data(using: .utf16LittleEndian)!, big = t.data(using: .utf16BigEndian)!
        var a = Data([0xFF, 0xFE]); a.append(little); var b = Data([0xFE, 0xFF]); b.append(big)
        for d in [a, b, little] { XCTAssertEqual(try file(d), "ناصر(راشد)") }
    }
    func testWindows1256() throws { XCTAssertEqual(try file(Data([0xC7, 0xE1, 0xC7, 0xD3, 0xE3, 0x2C, 0xC7, 0xE1, 0xC3, 0xC8, 0x0A, 0xD1, 0xC7, 0xD4, 0xCF, 0x2C, 0xE4, 0xC7, 0xD5, 0xD1, 0x0A])), "ناصر(راشد)") }
    func testWindows1254() throws {
        // İsim;Baba  Raşit;Nasuh  Işık;Nasuh
        let head: [UInt8] = [0xDD, 0x73, 0x69, 0x6D, 0x3B, 0x42, 0x61, 0x62, 0x61, 0x0A], one: [UInt8] = [0x52, 0x61, 0xFE, 0x69, 0x74], two: [UInt8] = [0x49, 0xFE, 0xFD, 0x6B], father: [UInt8] = Array(";Nasuh\n".utf8)
        var bytes = Data(head); bytes.append(contentsOf: one); bytes.append(contentsOf: father); bytes.append(contentsOf: two); bytes.append(contentsOf: father)
        XCTAssertEqual(try file(bytes), "Nasuh(Raşit,Işık)")
    }
    func testTextFileIsReadAsText() throws { XCTAssertEqual(try file(Data("أبناء ناصر: راشد، خالد\nأبناء راشد: علي".utf8), "names.txt"), "ناصر(راشد(علي),خالد)") }
    // MARK: Excel
    func testWorkbookRoundTrip() throws {
        for l in Language.allCases {
            var f = family("ناصر†(راشد†(علي,سعد,نورة♀),خالد(علي(فهد)),محمد علي)"); var e = FamilyEditor(f)
            try e.change(1) { $0.birth = LifeDate(.hijri, 1350, 2, 3); $0.death = LifeDate(.hijri, 1410); $0.mother = "منيرة"; $0.note = "a < b & \"c\"" }; f = e.family
            let r = try ImportProposal(file: NameList.workbook(f, l), name: "x.xlsx", into: empty(l)); XCTAssertTrue(r.questions.isEmpty)
            var g = FamilyEditor(empty(l)); try r.apply(to: &g); XCTAssertEqual(shape(g.family), shape(f), l.rawValue)
            let p = g.family.children(of: g.family.rootID!)[0]; XCTAssertEqual(p.birth, LifeDate(.hijri, 1350, 2, 3)); XCTAssertEqual(p.mother, "منيرة"); XCTAssertEqual(p.note, "a < b & \"c\"")
        }
    }
    func book(_ sheet: String, shared: String? = nil) -> Data {
        var z = ZipWriter()
        z.add("xl/workbook.xml", "<workbook xmlns:r=\"r\"><sheets><sheet name=\"One\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>")
        z.add("xl/_rels/workbook.xml.rels", "<Relationships><Relationship Id=\"rId1\" Type=\"x/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>")
        if let s = shared { z.add("xl/sharedStrings.xml", s) }
        z.add("xl/worksheets/sheet1.xml", sheet); return z.data()
    }
    func testSharedStringsAndGaps() throws {
        let d = book("<x:worksheet xmlns:x=\"m\"><x:sheetData><x:row r=\"2\"><x:c r=\"B2\" t=\"s\"><x:v>0</x:v></x:c><x:c r=\"D2\" t=\"s\"><x:v>1</x:v></x:c></x:row><x:row r=\"3\"><x:c r=\"B3\" t=\"s\"><x:v>2</x:v></x:c><x:c r=\"D3\" t=\"s\"><x:v>3</x:v></x:c></x:row></x:sheetData></x:worksheet>",
                     shared: "<sst><si><t>الاسم</t></si><si><t>الأب</t></si><si><r><t>را</t></r><r><t>شد</t></r></si><si><t xml:space=\"preserve\"> ناصر </t></si></sst>")
        let t = try Table(data: d, name: "a.xlsx"); XCTAssertEqual(t.rows.first?.line, 2); XCTAssertEqual(try file(d, "a.xlsx"), "ناصر(راشد)")
    }
    func testDamagedReferences() throws {
        let d = book("<worksheet><sheetData><row><c t=\"s\"><v>99</v></c><c t=\"s\"><v>-3</v></c><c r=\"ZZZZZ99999999999\" t=\"inlineStr\"><is><t>علي</t></is></c></row><row r=\"999999999\"><c t=\"inlineStr\"><is><t>سعد</t></is></c></row></sheetData>")
        _ = try? Table(data: d, name: "a.xlsx")
    }
    func testCompressedWorkbook() throws {
        // written by a usual program: compressed parts, names in shared strings
        guard let u = Bundle.module.url(forResource: "names", withExtension: "xlsx", subdirectory: "Files") else { return XCTFail("missing file") }
        XCTAssertEqual(try file(Data(contentsOf: u), "names.xlsx"), "ناصر†(راشد(علي,سعد),خالد(علي))")
    }
    // MARK: hostile files
    func testNotATable() {
        func fails(_ d: Data, _ n: String, _ e: FileProblem) { XCTAssertThrowsError(try Table(data: d, name: n), n) { XCTAssertEqual($0 as? FileProblem, e, n) } }
        var old = Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]); old.append(Data(count: 600))
        fails(Data(), "a.csv", .empty); fails(old, "a.xls", .oldExcel); fails(Data([0x50, 0x4B, 3, 4, 1, 2, 3]), "a.xlsx", .damaged); fails(Data("%PDF-1.4 abc".utf8), "a.pdf", .unknownKind)
    }
    func testBrokenWorkbooks() throws {
        let good = [UInt8](NameList.workbook(family("ناصر(راشد(علي),خالد)"), .ar)); var s: UInt64 = 5; func n(_ k: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(k)) }
        for i in 0..<400 { var b = good; if i % 3 == 0 { b = Array(b.prefix(n(b.count))) } else { for _ in 0..<(1 + n(12)) { b[n(b.count)] = UInt8(n(256)) } }; _ = try? Table(data: Data(b), name: "a.xlsx") }
        guard let u = Bundle.module.url(forResource: "names", withExtension: "xlsx", subdirectory: "Files") else { return XCTFail("missing file") }
        let c = [UInt8](try Data(contentsOf: u)); for _ in 0..<400 { var b = c; for _ in 0..<(1 + n(6)) { b[n(b.count)] = UInt8(n(256)) }; _ = try? Table(data: Data(b), name: "a.xlsx") }
    }
    func testZipBomb() throws {
        guard let u = Bundle.module.url(forResource: "bomb", withExtension: "xlsx", subdirectory: "Files") else { return XCTFail("missing file") }
        let d = try Data(contentsOf: u); var problem: FileProblem?; let t = seconds { do { _ = try Table(data: d, name: "bomb.xlsx") } catch { problem = error as? FileProblem } }; XCTAssertEqual(problem, .tooBig); XCTAssertLessThan(t, 20)
    }
    func testEntityBomb() throws { let d = book("<!DOCTYPE x [<!ENTITY a \"aaaaaaaaaa\"><!ENTITY b \"&a;&a;&a;&a;&a;\">]><worksheet><sheetData><row><c t=\"inlineStr\"><is><t>&b;&b;</t></is></c></row></sheetData></worksheet>"); let t = try? Table(data: d, name: "a.xlsx"); XCTAssertFalse(t?.rows.first?.cells.first?.contains("aaaa") ?? false) }
    func testVeryWideAndLongText() throws {
        let wide = (0..<5000).map { "n\($0)" }.joined(separator: ","); let t = try Table(data: Data((wide + "\n" + wide).utf8), name: "a.csv"); XCTAssertLessThanOrEqual(t.rows[0].cells.count, Table.maxColumns)
        let open = Data(("\"" + String(repeating: "a", count: 3_000_000)).utf8); XCTAssertLessThan(seconds { _ = try? Table(data: open, name: "a.csv") }, 10)
        XCTAssertThrowsError(try Table(data: Data(count: Table.maxBytes + 1), name: "a.csv")) { XCTAssertEqual($0 as? FileProblem, .tooBig) }
    }
    func testRandomBytes() { var s: UInt64 = 3; for i in 0..<200 { var b = [UInt8](); for _ in 0..<(i * 7) { s = s &* 6364136223846793005 &+ 1442695040888963407; b.append(UInt8(truncatingIfNeeded: s >> 40)) }; _ = try? ImportProposal(file: Data(b), name: i % 2 == 0 ? "a.csv" : "a.xlsx", into: empty()) } }
}
