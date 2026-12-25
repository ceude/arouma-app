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
        at(a, "begin").tap()
        for s in sons { write(a, "name", s); at(a, "add").tap() }
        at(a, "back").tap()
        XCTAssertTrue(at(a, "tab0").exists)
        at(a, "tab1").tap(); at(a, "art-layl").tap(); at(a, "choose-art").tap()
        XCTAssertTrue(at(a, "next").exists)
    }
    func testArabic() { begin("ar", "آل وارف", "حمد بن راشد", ["ناصر", "علي", "عمر"]) }
    func testTurkish() { begin("tr", "Çınar", "Hamdi Çınar", ["Nasuh", "Ali", "Ömer"]) }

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
