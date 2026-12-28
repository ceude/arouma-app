import XCTest

/// Walks through the app with a finger, once in Arabic and once in Turkish: from the first name to the finished file.
final class WalkTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    /// What is on the screen at the end of a walk, kept beside the results.
    override func tearDown() {
        let d = URL(fileURLWithPath: "/tmp/arouma-walk"); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let n = name.split(separator: " ").last.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "]")) } ?? "walk"
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: d.appendingPathComponent("walk-\(n).png"))
        if testRun?.hasSucceeded == false { try? XCUIApplication().debugDescription.write(to: d.appendingPathComponent("walk-\(n).txt"), atomically: true, encoding: .utf8) }
    }

    private func launch(_ language: String, _ more: [String] = []) -> XCUIApplication {
        let a = XCUIApplication(); a.launchArguments = ["-test-language", language] + more; a.launch(); return a
    }
    private func at(_ a: XCUIApplication, _ id: String, _ kind: XCUIElement.ElementType = .any, _ wait: Double = 20, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e = a.descendants(matching: kind).matching(identifier: id).firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: wait), "\(id) is not on the page", file: file, line: line); return e
    }
    private func write(_ a: XCUIApplication, _ id: String, _ t: String) { let f = at(a, id, .textField); f.tap(); f.typeText(t) }
    private func begin(_ l: String, _ family: String, _ founder: String, _ sons: [String]) {
        let a = launch(l)
        at(a, "start").tap()
        write(a, "family", family); write(a, "founder", founder + "\n")      // the return key puts the keyboard away
        at(a, "begin").tap(); at(a, "offer-later").tap()
        for s in sons { write(a, "name", s); at(a, "add").tap() }
        at(a, "back").tap()
        XCTAssertTrue(at(a, "tab0").exists)
        at(a, "tab1").tap(); at(a, "art-layl").tap(); at(a, "choose-art").tap()
        XCTAssertTrue(at(a, "next").exists)
    }
    func testArabic() { begin("ar", "آل وارف", "حمد بن راشد", ["ناصر", "علي", "عمر"]) }
    func testTurkish() { begin("tr", "Çınar", "Hamdi Çınar", ["Nasuh", "Ali", "Ömer"]) }

    /// Keeps a picture of the page as it is now.
    private func look(_ n: String) { Thread.sleep(forTimeInterval: 0.9); try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/arouma-walk/first-\(n).png")) }
    /// The swipe from the edge that goes back, on the side where the language begins.
    private func swipeBack(_ a: XCUIApplication, _ l: String) {
        let r = l == "ar", from = a.coordinate(withNormalizedOffset: CGVector(dx: r ? 0.995 : 0.005, dy: 0.55)), to = a.coordinate(withNormalizedOffset: CGVector(dx: r ? 0.1 : 0.9, dy: 0.55)); from.press(forDuration: 0.05, thenDragTo: to)
    }
    /// Somebody who sees the app for the first time: enters a family, makes mistakes, looks around, and goes as far as the price.
    private func firstTime(_ l: String, _ w: [String]) {
        try? FileManager.default.createDirectory(at: URL(fileURLWithPath: "/tmp/arouma-walk"), withIntermediateDirectories: true)
        let a = launch(l); look(l + "-00-welcome")
        at(a, "start").tap(); write(a, "family", w[0]); write(a, "founder", w[1]); look(l + "-01-start-typing"); a.typeText("\n"); look(l + "-02-start")
        // left and opened again: what was typed is still there
        at(a, "back").tap(); at(a, "start").tap(); XCTAssertEqual(at(a, "founder", .textField).value as? String, w[1])
        at(a, "begin").tap(); XCTAssertTrue(at(a, "offer-later").exists); Thread.sleep(forTimeInterval: 12); look(l + "-02b-offer"); at(a, "offer-later").tap()
        write(a, "name", w[2]); look(l + "-03-first-name"); at(a, "add").tap(); write(a, "name", w[3]); at(a, "add").tap(); look(l + "-04-two-names")
        at(a, "next-father").tap(); look(l + "-05-next-father"); write(a, "name", w[4]); at(a, "add").tap(); at(a, "next-father").tap()
        at(a, "no-children").tap(); look(l + "-06-after-no-children")
        // a name in the field, then back with a swipe: it is kept and the page says so
        if a.textFields["name"].waitForExistence(timeout: 4) { write(a, "name", w[5]); swipeBack(a, l); if !a.buttons["tab0"].waitForExistence(timeout: 5), a.textFields["name"].exists { swipeBack(a, l) } }      // a busy Mac now and then misses the first swipe
        XCTAssertTrue(at(a, "tab0").exists); look(l + "-07-tree")
        if a.buttons["who-later"].waitForExistence(timeout: 4) { a.buttons["who-later"].tap(); look(l + "-08-tree-later") }
        at(a, "search").tap(); write(a, "search-field", w[4]); look(l + "-09-search"); at(a, "hit").tap(); look(l + "-10-card")
        at(a, "page").tap(); look(l + "-11-person"); at(a, "edit").tap(); look(l + "-12-edit"); at(a, "back").tap(); at(a, "back").tap()
        at(a, "names").tap(); look(l + "-13-names"); at(a, "back").tap()
        at(a, "tab1").tap(); look(l + "-14-artworks"); at(a, "art-layl").tap(); look(l + "-15-artwork"); at(a, "choose-art").tap(); Thread.sleep(forTimeInterval: 12); look(l + "-16-words")
        // words of one's own: two lines, seen on the family's own artwork
        at(a, "phrase-poem").tap(); XCTAssertFalse(a.textFields["poet"].exists); write(a, "own-first", l == "ar" ? "نحن عائلة واحدة" : "Biz bir aileyiz"); a.typeText("\n"); Thread.sleep(forTimeInterval: 14); look(l + "-16b-own-words")
        at(a, "next").tap(); Thread.sleep(forTimeInterval: 25); look(l + "-17-ornaments"); at(a, "next").tap(); Thread.sleep(forTimeInterval: 8); look(l + "-18-wall"); at(a, "next").tap(); Thread.sleep(forTimeInterval: 8); look(l + "-19-check"); at(a, "next").tap(); look(l + "-20-price")
        XCTAssertTrue(at(a, "buy").exists)
    }
    func testFirstTimeArabic() { firstTime("ar", ["آل وارف", "حمد بن راشد", "ناصر", "علي", "فيصل", "ماجد"]) }
    func testFirstTimeTurkish() { firstTime("tr", ["Çınar", "Hamdi Çınar", "Nasuh", "Ali", "Fatih", "Mert"]) }

    /// All six are bought on the page that comes after the family's name; the names go on afterwards.
    /// The menu below the family's name: a second family, back to the first one, and its name changed.
    func testFamilies() {
        try? FileManager.default.createDirectory(at: URL(fileURLWithPath: "/tmp/arouma-walk"), withIntermediateDirectories: true)
        let a = launch("tr", ["-test-family", "demo"]); let first = at(a, "family-menu").label
        at(a, "family-menu").tap(); XCTAssertFalse(at(a, "menu-switch").isEnabled); look("tr-40-menu-one")
        at(a, "menu-new").tap(); write(a, "family", "Yıldız"); write(a, "founder", "Murat Yıldız\n"); at(a, "begin").tap()
        if a.buttons["offer-later"].waitForExistence(timeout: 6) { a.buttons["offer-later"].tap() }
        write(a, "name", "Kerem"); at(a, "add").tap(); at(a, "back").tap()
        XCTAssertTrue(at(a, "family-menu").label.contains("Yıldız")); at(a, "family-menu").tap(); at(a, "menu-switch").tap(); look("tr-41-menu-two")
        at(a, "menu-tree").tap(); XCTAssertEqual(at(a, "family-menu").label, first)
        at(a, "family-menu").tap(); at(a, "menu-close").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap(); XCTAssertFalse(a.buttons["menu-edit"].exists)
        at(a, "family-menu").tap(); at(a, "menu-edit").tap(); XCTAssertTrue(at(a, "save").exists); look("tr-42-edit"); at(a, "back").tap()
        XCTAssertTrue(at(a, "tab0").exists)
    }
    func testOffer() {
        let a = launch("ar"); at(a, "start").tap(); write(a, "family", "آل وارف"); write(a, "founder", "حمد بن راشد\n"); at(a, "begin").tap()
        at(a, "offer-layl").tap(); at(a, "offer-all").tap(); write(a, "name", "ناصر"); at(a, "add").tap(); at(a, "back").tap()
        at(a, "tab1").tap(); at(a, "art-layl").tap(); XCTAssertTrue(at(a, "choose-art").exists)
    }

    /// What can be bought is two taps away from the tree, in the settings.
    func testShopInSettings() {
        let a = launch("en", ["-test-family", "demo"]); at(a, "settings").tap(); at(a, "shop").tap()
        XCTAssertTrue(at(a, "offer-all").exists); XCTAssertTrue(at(a, "offer-one").exists); at(a, "offer-later").tap()
        at(a, "shop").tap(); at(a, "offer-najd").tap(); at(a, "offer-one").tap(); XCTAssertTrue(at(a, "file-print").exists)
        at(a, "settings").tap(); at(a, "shop").tap(); at(a, "offer-najd").tap(); at(a, "open-files").tap(); XCTAssertTrue(at(a, "file-print").exists)
    }
    /// The privacy page opens in Safari from the end of the settings. Whether the page itself answers is not the matter here.
    func testPrivacy() {
        for l in ["ar", "tr"] {
            let a = launch(l, ["-test-family", "demo"]); at(a, "settings").tap(); let p = at(a, "privacy"); for _ in 1...5 where !p.isHittable { a.swipeUp() }
            look("\(l)-60-privacy-row"); p.tap(); XCTAssertTrue(XCUIApplication(bundleIdentifier: "com.apple.mobilesafari").wait(for: .runningForeground, timeout: 20)); look("\(l)-61-privacy-page")
        }
    }

    /// A bought artwork becomes a picture for messages, made on the phone.
    func testFile() {
        let a = launch("ar", ["-test-page", "files", "-test-shop", "all"])
        at(a, "file-chat").tap()
        // the family has daughters and the app speaks Arabic: their question comes first, once
        at(a, "daughters-names").tap(); let next = at(a, "next")
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: next); waitForExpectations(timeout: 10)
        next.tap(); at(a, "file-chat").tap()
        // the sheet has other names from one iOS to the next
        let sheet = a.descendants(matching: .any).matching(NSPredicate(format: "identifier IN {'ActivityListView', 'UIActivityContentView', 'shareSheet', 'ShareSheet.RemoteContainerView', 'header.closeButton'}")).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 200), "the share sheet did not open")
    }
}
