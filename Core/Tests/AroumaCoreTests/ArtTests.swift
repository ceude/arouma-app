import XCTest
@testable import AroumaCore

final class ArtTests: XCTestCase {
    let f = family("ناصر†(راشد†(علي,نورة♀(هند♀)),مها♀)", title: "آل ناصر"), t = family("Nasuh†(Raşit(Zeynep♀,Ali),Elif♀)", title: "Çınar")
    func json(_ r: ArtRequest) throws -> (family: [String: Any], wishes: [String: Any]) { let o = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(r.json.utf8)) as? [String: Any]); return (o["family"] as! [String: Any], o["wishes"] as! [String: Any]) }
    func names(_ o: [String: Any]) -> [String] { [o["name"] as! String] + (o["kids"] as! [[String: Any]]).flatMap(names) }
    // MARK: daughters
    func testOnlyArabicAsks() { XCTAssertTrue(DaughterRule.asks(.ar)); XCTAssertFalse(DaughterRule.asks(.tr)); XCTAssertFalse(DaughterRule.asks(.en)); XCTAssertTrue(DaughterRule.mustAsk(f, app: .ar)); XCTAssertFalse(DaughterRule.mustAsk(f, app: .tr)); XCTAssertFalse(DaughterRule.mustAsk(family("ناصر(راشد)"), app: .ar)) }
    func testArabicNeedsAnAnswer() { XCTAssertThrowsError(try ArtRequest(f, art: .najd, app: .ar)) { XCTAssertEqual($0 as? ArtRequest.Problem, .daughtersNotAnswered) } }
    func testTurkishAndEnglishShowDaughters() throws { for l in [Language.tr, .en] { for c in [DaughterChoice?.none, .count, .hidden, .names] { var e = FamilyEditor(t); e.setDaughters(c); let r = try ArtRequest(e.family, art: .mahtut, app: l); XCTAssertEqual(r.count, 5); XCTAssertTrue(r.notShown.isEmpty); XCTAssertFalse(r.json.contains("note\":\"2")); XCTAssertFalse(DaughterRule.hasTwoCopies(e.family, app: l)) } } }
    func testNames() throws { var e = FamilyEditor(f); e.setDaughters(.names); let r = try ArtRequest(e.family, art: .najd, app: .ar); XCTAssertEqual(r.count, 6); XCTAssertEqual(names(try json(r).family), ["ناصر", "راشد", "علي", "نورة", "هند", "مها"]) }
    func testOnlyNumber() throws { var e = FamilyEditor(f); e.setDaughters(.count); let r = try ArtRequest(e.family, art: .najd, app: .ar), j = try json(r); XCTAssertEqual(names(j.family), ["ناصر", "راشد", "علي"]); XCTAssertEqual(r.notShown.count, 3); XCTAssertTrue((j.family["note"] as! String).contains("ابنة")); XCTAssertTrue((j.wishes["count"] as! String).contains("٣ أسماء")) }
    func testHidden() throws { var e = FamilyEditor(f); e.setDaughters(.hidden); let r = try ArtRequest(e.family, art: .najd, app: .ar); XCTAssertEqual(r.count, 3); XCTAssertNil(try json(r).family["note"]) }
    func testHomeCopyShowsAll() throws { var e = FamilyEditor(f); e.setDaughters(.hidden); XCTAssertTrue(DaughterRule.hasTwoCopies(e.family, app: .ar)); XCTAssertEqual(try ArtRequest(e.family, art: .najd, app: .ar, copy: .home).count, 6) }
    // MARK: lines
    func testCountLine() {
        XCTAssertEqual(ArtRequest.countLine(founder: "حمد بن راشد", names: 300, date: at(2026, 12, 15), zone: utc, .ar), "شجرة حمد بن راشد وذريته، فيها ٣٠٠ اسم، حُرِّرت في رجب ١٤٤٨هـ")
        XCTAssertEqual(ArtRequest.countLine(founder: "Hamdi Çınar", names: 300, date: at(2026, 12, 15), zone: utc, .tr), "Hamdi Çınar ve soyu, 300 isim. Recep 1448, Aralık 2026")
        XCTAssertTrue(ArtRequest.countLine(founder: "حمد", names: 2, date: at(2026, 12, 15), .ar).contains("فيها اسمان")); XCTAssertTrue(ArtRequest.countLine(founder: "حمد", names: 12, date: at(2026, 12, 15), .ar).contains("١٢ اسمًا"))
    }
    /// The guide of the palm names the mother only where a daughter's children are fathers or mothers themselves.
    func testPalmGuide() throws {
        XCTAssertEqual(try json(ArtRequest(family("Nasuh(Elif♀(Ali(Veli)),Can)", title: "Çınar"), art: .nakhla, app: .tr)).wishes["guide_line"] as? String, Artwork.palmGuideMothers.tr)
        XCTAssertEqual(try json(ArtRequest(family("Nasuh(Elif♀(Ali),Can(Cem(Ege)))", title: "Çınar"), art: .nakhla, app: .tr)).wishes["guide_line"] as? String, Artwork.palmGuide.tr)
    }
    func testWishes() throws {
        let r = try json(ArtRequest(t, art: .nakhla, app: .tr, date: at(2026, 12, 15), zone: utc)); XCTAssertEqual(r.wishes["art"] as? String, "nakhla"); XCTAssertEqual(r.wishes["script"] as? String, "latn"); XCTAssertEqual(r.wishes["title"] as? String, "Çınar"); XCTAssertEqual(r.wishes["founder_note"] as? String, "رحمه الله"); XCTAssertEqual(r.wishes["guide_line"] as? String, Artwork.palmGuide.tr); XCTAssertEqual(r.wishes["late_line"] as? String, "")
        XCTAssertEqual(try json(ArtRequest(f.with(.names), art: .najd, app: .ar)).wishes["late_line"] as? String, Artwork.of(.najd).lateLine.ar); XCTAssertEqual(try json(ArtRequest(t, art: .najd, app: .tr)).wishes["guide_line"] as? String, "")
    }
    func testOrnamentsOff() throws { var e = FamilyEditor(t); e.setOrnament("dua", of: .shamsa, on: false); e.setOrnament("count", of: .shamsa, on: false); let w = try json(ArtRequest(e.family, art: .shamsa, app: .tr)).wishes; XCTAssertEqual(w["dua"] as? String, ""); XCTAssertEqual(w["count"] as? String, ""); XCTAssertNotEqual(try json(ArtRequest(e.family, art: .najd, app: .tr)).wishes["dua"] as? String, "") }
    /// Dua, hadith and poem stand at the foot, always with their source; a Quran verse is handed over apart from them, so that it is never changed.
    func testPhrasePlaces() throws {
        func wishes(_ p: Phrase, _ art: ArtID = .mahtut) throws -> (dua: String, verse: String, source: String) { var e = FamilyEditor(t); e.setPhrase(p); let w = try json(ArtRequest(e.family, art: art, app: .tr)).wishes; return (w["dua"] as! String, w["verse"] as! String, w["verse_source"] as! String) }
        let h = PhraseTexts.hadiths[0], v = PhraseTexts.verses[0]; func eastern(_ s: String) -> String { var o = s; for (i, d) in "٠١٢٣٤٥٦٧٨٩".enumerated() { o = o.replacingOccurrences(of: String(i), with: String(d)) }; return o }
        var w = try wishes(Phrase(kind: .hadith, id: h.id)); XCTAssertEqual(w.dua, eastern("\(h.arabic) (\(h.source))")); XCTAssertFalse(h.source.isEmpty); XCTAssertEqual(w.verse, "")
        w = try wishes(Phrase(kind: .poem, first: "أول", second: "ثان")); XCTAssertEqual(w.dua, "أول * ثان")
        w = try wishes(Phrase(kind: .poem, first: "أول")); XCTAssertEqual(w.dua, "أول"); w = try wishes(Phrase(kind: .poem)); XCTAssertEqual(w.dua, "")
        w = try wishes(Phrase(kind: .verse, id: v.id)); XCTAssertEqual(w.dua, ""); XCTAssertEqual(w.verse, v.arabic); XCTAssertEqual(w.source, eastern(v.source)); XCTAssertTrue(w.source.contains("٧٤"))
        w = try wishes(Phrase(kind: .none)); XCTAssertEqual(w.dua + w.verse + w.source, "")
        // the palm keeps its own line of poetry at the top until a Quran verse takes the place
        w = try wishes(Phrase(kind: .hadith, id: h.id), .nakhla); XCTAssertEqual(w.verse, PhraseTexts.palm.first + "\n" + PhraseTexts.palm.second); XCTAssertEqual(w.source, PhraseTexts.palm.poet); XCTAssertTrue(w.dua.hasPrefix(h.arabic))
        w = try wishes(Phrase(kind: .verse, id: v.id), .nakhla); XCTAssertEqual(w.verse, v.arabic); XCTAssertEqual(w.source, eastern(v.source))
        // switched off: neither prayer nor verse
        do { var e = FamilyEditor(t); e.setPhrase(Phrase(kind: .verse, id: v.id)); e.setOrnament("dua", of: .layl, on: false); let q = try json(ArtRequest(e.family, art: .layl, app: .tr)).wishes; XCTAssertEqual(q["verse"] as? String, ""); XCTAssertEqual(q["verse_source"] as? String, "") }
    }
    func testPresets() { for a in Artwork.all { XCTAssertFalse(a.presets.isEmpty); let all = Set(a.ornaments.map(\.id)); XCTAssertEqual(all.count, a.ornaments.count); for p in a.presets { XCTAssertTrue(p.on.isSubset(of: all), a.id.rawValue + p.id) } } }
    func testArabicLettersForTurkishNames() throws { var e = FamilyEditor(t); e.setScript(.arab); let r = try ArtRequest(e.family, art: .mahtut, app: .tr), j = try json(r); XCTAssertTrue(names(j.family).allSatisfy(Letters.hasArabic)); XCTAssertEqual(r.unconfirmed.count, 5); XCTAssertTrue(Letters.hasArabic(j.wishes["title"] as! String)); XCTAssertEqual(j.wishes["script"] as? String, "arab") }
    func testOtherAlphabets() throws {
        for (n, latin) in [("Αλέξανδρος", "Alexandros"), ("Иван", "Ivan"), ("राम", "Rama"), ("Şükrü", "Şükrü"), ("ʿAlī", "ʿAlī"), ("راشد", "راشد"), ("😀", "😀")] { XCTAssertEqual(Letters.inKnownLetters(n), latin) }
        XCTAssertFalse(Letters.inKnownLetters("李明").unicodeScalars.contains { $0.value > 0x250 })
        var e = FamilyEditor(t); try e.rename(1, to: "Αλέξανδρος"); XCTAssertTrue(try ArtRequest(e.family, art: .najd, app: .tr).json.contains("\"Alexandros\""))
        e.setScript(.arab); XCTAssertFalse(try ArtRequest(e.family, art: .najd, app: .tr).json.contains("Alexandros"))
    }
    func testTurkishCapitals() throws { XCTAssertEqual(try json(ArtRequest(t, art: .sadu, app: .tr)).wishes["turkish"] as? Bool, true); XCTAssertEqual(try json(ArtRequest(f.with(.names), art: .sadu, app: .ar)).wishes["turkish"] as? Bool, false) }
    func testNumbersInOrder() throws { let r = try ArtRequest(f.with(.names), art: .sadu, app: .ar); XCTAssertEqual(r.people, [0, 1, 5, 2, 3, 4]); XCTAssertEqual(r.person(engineID: 1), 1); XCTAssertNil(r.person(engineID: 99)) }
    func testBranchOnly() throws { let r = try ArtRequest(f.with(.names), art: .najd, app: .ar, top: 1), j = try json(r); XCTAssertEqual(r.count, 4); XCTAssertEqual(j.wishes["founder"] as? String, "راشد بن ناصر") }
    func testStrangeLetters() throws { var e = FamilyEditor(t); try e.rename(1, to: "a\"b\\c"); e.setTitle("x\u{1}y\n\"z"); XCTAssertNoThrow(try json(ArtRequest(e.family, art: .najd, app: .tr))) }
    func testPlacementKey() throws { let a = try ArtRequest(t, art: .najd, app: .tr, date: at(2026, 1, 1)), b = try ArtRequest(t, art: .najd, app: .tr, date: at(2026, 5, 1)); XCTAssertEqual(a.placementKey, b.placementKey); var e = FamilyEditor(t); try e.rename(1, to: "Raşid"); let c = try ArtRequest(e.family, art: .najd, app: .tr); XCTAssertNotEqual(a.placementKey, c.placementKey); XCTAssertTrue(Shop.isOutdated(fileOf: a.placementKey, now: c)) }
    func testEmptyFamily() { XCTAssertThrowsError(try ArtRequest(empty(), art: .najd, app: .ar)) { XCTAssertEqual($0 as? ArtRequest.Problem, .empty) } }
    func testMural() throws { XCTAssertEqual(try json(ArtRequest(t, art: .mahtut, app: .tr, wall: true)).wishes["art"] as? String, "mural") }
    // MARK: print
    func testPrintCheck() throws {
        let l = "{\"people\":[{\"id\":0,\"kind\":\"none\"},{\"id\":1,\"kind\":\"med\",\"em\":16},{\"id\":2,\"kind\":\"leaf\",\"em\":8.77}]}", c = try PrintCheck(layout: l, art: .mahtut, script: .arab)
        XCTAssertEqual(c.smallestID, 2); XCTAssertEqual(c.line(.majlis, .ar), "أصغر اسم نحو 5 ملم، ويُقرأ من متر ونصف."); XCTAssertEqual(c.line(.majlis, .tr), "En küçük isim yaklaşık 5 mm, bir buçuk metreden okunur."); XCTAssertEqual(c.distance(.salon), 1); XCTAssertEqual(c.distance(.a3), 0); XCTAssertEqual(c.verdict(.majlis), .good); XCTAssertNil(c.largerAdvice(.ar))
        XCTAssertThrowsError(try PrintCheck(layout: "{}", art: .najd, script: .arab)); XCTAssertThrowsError(try PrintCheck(layout: "x", names: "y", art: .sadu, script: .arab)); XCTAssertNoThrow(try PrintCheck(layout: "{}", names: "[{\"id\":3,\"x\":1,\"y\":1,\"w\":30,\"h\":9,\"ang\":0}]", art: .sadu, script: .arab))
    }
    func testManyNamesNeedLargerPaper() { let c = PrintCheck(smallest: 2.2, usual: 3); XCTAssertEqual(c.verdict(.majlis), .near); XCTAssertNotNil(c.largerAdvice(.tr)); XCTAssertEqual(c.verdict(.a3), .tooSmall); XCTAssertEqual(c.best, .large); XCTAssertTrue(c.advice(.a3, .ar).contains("100 × 140")); for p in Paper.all { for l in Language.allCases { XCTAssertFalse(c.advice(p, l).isEmpty); XCTAssertTrue(p.measure(l).contains(p.title)) } } }
    /// Every size is named by its measures, the wall too.
    func testSizesAreMeasures() {
        XCTAssertEqual(Paper.wall.measure(.tr), "\u{2066}140 × 200\u{2069} cm"); XCTAssertEqual(Paper.mural.title, "300 × 200"); XCTAssertEqual(Paper.a4.measure(.ar), "A4"); XCTAssertEqual(Paper.salon.measure(.ar), "\u{2066}50 × 70\u{2069} سم")
        // the wide form is measured on a sheet of its own
        let l = "{\"people\":[{\"id\":1,\"kind\":\"med\",\"em\":10}]}", c = try! PrintCheck(layout: l, art: .mahtut, script: .arab, sheet: (1500, 1000)); XCTAssertEqual(c.letter(.mural), 11.4, accuracy: 0.01)
    }
    func testDistanceWords() { XCTAssertEqual(PrintCheck.distanceText(1, .ar), "من مترٍ واحد"); XCTAssertEqual(PrintCheck.distanceText(2, .ar), "من مترين"); XCTAssertEqual(PrintCheck.distanceText(3, .ar), "من ثلاثة أمتار"); XCTAssertEqual(PrintCheck.distanceText(3, .tr), "üç metreden"); XCTAssertEqual(PrintCheck.distanceText(1, .en), "from one metre") }
    func testPrintShopMessage() { let o = PrintOrder(); XCTAssertTrue(o.message(.ar).contains("عرض 70 سم وارتفاع 100 سم")); XCTAssertTrue(o.message(.tr).contains("eni 70 cm, boyu 100 cm")); XCTAssertTrue(o.message(.en).contains("70 cm wide")); XCTAssertTrue(PrintOrder(paper: .mural).message(.ar).contains("عرض 300")); XCTAssertTrue(PrintOrder(paper: .a3, copies: 3).message(.ar).contains("3 نسخ")) }
    // MARK: shop
    func testShop() {
        XCTAssertEqual(Shop.products.count, 7); XCTAssertEqual(Set(Shop.products).count, 7); XCTAssertEqual(Shop.art(of: Shop.product(.layl)), .layl); XCTAssertNil(Shop.art(of: Shop.allProduct))
        let one: Set<String> = [Shop.product(.najd)]; XCTAssertTrue(Shop.owns(.najd, purchased: one)); XCTAssertFalse(Shop.owns(.sadu, purchased: one)); XCTAssertEqual(Shop.export(.najd, purchased: one), .full); XCTAssertEqual(Shop.export(.sadu, purchased: one), .preview); XCTAssertTrue(Shop.offersAll(purchased: one))
        let all: Set<String> = [Shop.allProduct]; XCTAssertEqual(Shop.owned(purchased: all).count, 6); XCTAssertFalse(Shop.offersAll(purchased: all)); XCTAssertFalse(Shop.offersAll(purchased: Set(ArtID.allCases.map(Shop.product)))); XCTAssertTrue(Shop.owned(purchased: ["other"]).isEmpty)
        for p in Shop.products { for l in Language.allCases { let t = Shop.storeText(p, l); XCTAssertNotNil(t); XCTAssertLessThanOrEqual(t!.name.count, 30, t!.name); XCTAssertLessThanOrEqual(t!.about.count, 55, t!.about) } }
    }
    func testLargeRequest() throws { let b = bigFamily(2000); XCTAssertLessThan(try seconds { _ = try ArtRequest(b, art: .mahtut, app: .ar) }, 3) }
}
extension Family { func with(_ d: DaughterChoice) -> Family { var e = FamilyEditor(self); e.setDaughters(d); return e.family } }
