import XCTest

/// Walks through the app with a finger, once in Arabic and once in Turkish: from the first name to the finished file.
final class WalkTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ language: String, _ more: [String] = []) -> XCUIApplication {
        let a = XCUIApplication(); a.launchArguments = ["-test-language", language] + more; a.launch(); return a
    }
    private func at(_ a: XCUIApplication, _ id: String, _ wait: Double = 20, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e = a.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: wait), "\(id) is not on the page", file: file, line: line); return e
    }
    private func begin(_ l: String, _ family: String, _ founder: String, _ sons: [String]) {
        let a = launch(l)
        at(a, "start").tap()
        let f = at(a, "family"); f.tap(); f.typeText(family)
        let g = at(a, "founder"); g.tap(); g.typeText(founder)
        if a.keyboards.count > 0 { a.swipeDown() }
        at(a, "begin").tap()
        for s in sons { let n = at(a, "name"); n.tap(); n.typeText(s); at(a, "add").tap() }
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
        XCTAssertTrue(a.otherElements["ActivityListView"].waitForExistence(timeout: 240) || a.collectionViews.firstMatch.waitForExistence(timeout: 5), "the share sheet did not open")
    }
}
