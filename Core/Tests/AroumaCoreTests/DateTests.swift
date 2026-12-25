import XCTest
@testable import AroumaCore

/// Dates as they stand on identity cards, gravestones and in the memory of the grandmother.
final class DateTests: XCTestCase {
    /// 1405-3-14h, ~1350h, 1954g
    private func show(_ d: LifeDate?) -> String { guard let d else { return "nil" }; return (d.about ? "~" : "") + ([d.year, d.month, d.day].compactMap { $0.map(String.init) }.joined(separator: "-")) + (d.calendar == .hijri ? "h" : "g") }
    private func check(_ l: Language, _ rows: [(String, String)], line: UInt = #line) { for (s, o) in rows { XCTAssertEqual(show(LifeDate.typed(s, l)), o, "\(l) \(s)", line: line) } }

    func testBothCalendars() {
        check(.ar, [("١٣٧٢هـ - ١٩٥٣م", "1372h"), ("1953 (1372هـ)", "1953g"), ("1372هـ الموافق 1953م", "1372h"), ("1953م الموافق 1372هـ", "1953g"), ("1420هـ/2000م", "1420h"), ("14/3/1405هـ الموافق 7/12/1984م", "1405-3-14h"), ("1405/3/14 هـ - 1984/12/7 م", "1405-3-14h"),
                    ("1372/1953", "1372h"), ("1372 = 1953", "1372h"), ("هجري 1372 ميلادي 1953", "1372h"), ("1405هـ الموافق 7/12/1984م", "1984-12-7g"), ("12 رجب 1375هـ (24 فبراير 1956م)", "1375-7-12h"), ("نحو 1372هـ - 1953م", "~1372h"),
                    ("1372هـ - 1990م", "nil"), ("1372هـ م", "nil")])
        check(.tr, [("1372 h. / 1953 m.", "1372h"), ("hicri 1372, miladi 1953", "1372h"), ("1953 (H. 1372)", "1953g")])
    }
    func testDoubtIsKept() {
        check(.ar, [("بين ١٣٥٠ و ١٣٥٥", "~1352h"), ("بين 1350 و1355هـ", "~1352h"), ("1350 او 1351", "~1350h"), ("قبل 1350", "~1350h"), ("بعد 1350هـ", "~1350h"), ("1350؟", "~1350h"), ("1350-1351", "~1350h"), ("نحو 1340هـ", "~1340h"), ("في حدود 1340", "~1340h"),
                    ("1340-1420", "nil"), ("1350", "1350h"), ("سنة 1350هـ", "1350h"), ("عام 1953م", "1953g")])
        check(.tr, [("1954 ya da 1955", "~1954g"), ("1950'ler", "~1950g"), ("1950’li yıllar", "~1950g"), ("tahmini 1930", "~1930g"), ("1954?", "~1954g"), ("1954-1955", "~1954g"), ("1950-55", "~1952g"), ("1930 civarı", "~1930g"), ("1930'dan önce", "~1930g"), ("1954", "1954g"), ("1954 yılında", "1954g")])
        check(.en, [("1950s", "~1950g"), ("before 1930", "~1930g"), ("between 1930 and 1934", "~1932g"), ("born 1930", "1930g")])
    }
    func testShortYearsAndMonths() {
        check(.ar, [("٧٢هـ", "1372h"), ("95 هـ", "1395h"), ("14/3/95هـ", "1395-3-14h"), ("72م", "1972g"), ("72", "nil"), ("5هـ", "nil"), ("14/3/72", "nil"), ("14031405", "1405-3-14h"), ("19560224", "1956-2-24g"), ("3/1405", "1405-3h"), ("1405/3", "1405-3h"), ("شهر 3 سنة 1405", "1405-3h"), ("14/3/1405", "1405-3-14h"), ("40/3/1405", "nil"), ("31 رجب 1405 5", "nil"), ("0501234567", "nil")])
        check(.tr, [("3.1954", "1954-3g"), ("1954-03", "1954-3g"), ("24.02.56", "1956-2-24g"), ("12 Mart 56", "1956-3-12g"), ("24.02.05", "nil"), ("31.02.1954", "1954-2-31g"), ("13.13.1954", "nil"), ("18 Ekim 2023", "2023-10-18g"), ("Mart 1954", "1954-3g"), ("56", "nil")])
    }
    func testRumi() {
        check(.tr, [("1340 rumi", "1924g"), ("R. 1340", "1924g"), ("1340", "1924g"), ("12 Mart 1340", "1924-3-12g"), ("15 Kânunusani 1330", "1915-1-28g"), ("Kânun-ı Sâni 1330", "1915-1g"), ("1 Mart 1315", "1899-3-13g"), ("31 Mart 1325", "1909-4-13g"), ("29 Teşrinievvel 1339", "1923-10-29g"), ("1325 civarı", "~1909g"),
                    // not Rumi
                    ("hicri 1340", "1340h"), ("1340 h.", "1340h"), ("12 Recep 1340", "1340-7-12h"), ("1390", "1390h"), ("1924", "1924g"), ("1 Teşrinisani 1928", "1928-11-1g")])
        check(.ar, [("1340", "1340h"), ("1340 رومي", "1924g"), ("12 مارس 1340", "1340-3-12g")]); check(.en, [("12 Mart 1340", "1924-3-12g"), ("1340", "1340h")])
        let r = read("Osman (1320-1390)\n- Hüseyin (d. 1340)\n- Ali (1328-1980)", into: empty(.tr)).family, k = r.children(of: r.rootID!); XCTAssertEqual([r.root!.birth, r.root!.death, k[0].birth, k[1].birth, k[1].death].map(show), ["1320h", "1390h", "1924g", "1912g", "1980g"])
    }
    /// What the app writes it also reads, on every page.
    func testReadAgain() { for d in [LifeDate(.hijri, 1340), LifeDate(.hijri, 1340, 3), LifeDate(.hijri, 1340, 7, 12), LifeDate(.gregorian, 1924, 3, 12), LifeDate(.hijri, 1330, about: true), LifeDate(.gregorian, 1954, 3), LifeDate(.gregorian, 1909, about: true)] { for l in Language.allCases { XCTAssertEqual(LifeDate.typed(d.text(l), l), d, d.text(l)); XCTAssertEqual(LifeDate.parse(d.text(l)), d) } } }
    /// Tables and lists keep what they could read before.
    func testListsAreNotStricter() { for (s, o) in [("1340-1420", "1340h"), ("13.13.1954", "1954g"), ("1954 Ankara", "1954g"), ("1372هـ - 1990م", "1372h")] { XCTAssertEqual(show(LifeDate.parse(s)), o, s) } }

    func testDoubts() throws {
        let now = at(2026, 12, 15); var f = family("محمد(خالد(سعد),نورة♀(علي))"); var e = FamilyEditor(f); try e.change(0) { $0.birth = LifeDate(.hijri, 1350); $0.death = LifeDate(.hijri, 1400) }; f = e.family
        func ask(_ i: Int, _ b: LifeDate?, _ d: LifeDate?, _ l: Language = .ar) -> String { var p = f[i]!; p.birth = b; p.death = d; return f.dateDoubt(p, now: now, l) ?? "-" }
        for (i, b, d, o) in [(1, "1400هـ", "1390هـ", "تاريخ الوفاة قبل تاريخ الميلاد."), (1, "2090", "", "تاريخ الميلاد 2090م لم يأتِ بعد."), (1, "", "1550", "تاريخ الوفاة 1550هـ لم يأتِ بعد."), (1, "31/12/1405", "", "لا يوجد يوم 31 في ذي الحجة."), (1, "2001-02-30", "", "لا يوجد يوم 30 في فبراير 2001."), (1, "12 مارس 1340", "", "سنة 1340م بعيدة جدًا. هل المقصود 1340هـ؟"),
                             (1, "1310", "1450", "تاريخ الوفاة 1450هـ لم يأتِ بعد."), (1, "1310هـ", "1440هـ", "بين الميلاد والوفاة أكثر من 120 سنة."), (1, "1340", "", "خالد مولود قبل أبيه محمد أو معه في السنة نفسها."), (1, "1350", "", "خالد مولود قبل أبيه محمد أو معه في السنة نفسها."), (1, "1355", "", "بين ميلاد خالد وميلاد أبيه محمد أقل من عشر سنوات."), (1, "1410", "", "خالد مولود بعد وفاة أبيه محمد.")] {
            XCTAssertEqual(ask(i, LifeDate.typed(b, .ar), LifeDate.typed(d, .ar)), o, "\(b) \(d)")
        }
        for (b, d) in [("1375", ""), ("1375", "1440"), ("1401", ""), ("", "1448"), ("29/2/1956", ""), ("1375", "1375"), ("نحو 1365", ""), ("نحو 1358", "")] { XCTAssertEqual(ask(1, LifeDate.typed(b, .ar), LifeDate.typed(d, .ar)), "-", "\(b) \(d)") }
        XCTAssertEqual(ask(0, LifeDate(.hijri, 1350), nil), "-"); try e.change(1) { $0.birth = LifeDate(.hijri, 1375) }; f = e.family; XCTAssertEqual(ask(0, LifeDate(.hijri, 1380), nil), "خالد مولود قبل أبيه محمد أو معه في السنة نفسها."); XCTAssertEqual(ask(0, LifeDate(.hijri, 1380), nil, .tr), "خالد, babası محمد ile aynı yaşta ya da ondan büyük görünüyor.")
        XCTAssertEqual(ask(2, LifeDate(.gregorian, 1954, 2, 31), nil, .tr), "1954 yılının Şubat ayında 31. gün yok."); XCTAssertEqual(ask(2, LifeDate(.gregorian, 1954), LifeDate(.gregorian, 1940), .tr), "Vefat tarihi doğum tarihinden önce."); XCTAssertEqual(ask(2, LifeDate(.gregorian, 2054), nil, .en), "The date of birth, 2054, is in the future.")
    }
}
