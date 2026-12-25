import XCTest
@testable import AroumaCore

/// Lists the way people in the Gulf write them. " / " parts the lines, `ask` is the number of questions that stay open.
final class ArabicLineTests: XCTestCase {
    func check(_ text: String, _ wanted: String, ask: Int = 0, title: String = "", into tree: String? = nil, below: Person.ID? = nil, file: StaticString = #filePath, line: UInt = #line) {
        var f = tree.map { family($0) } ?? empty(.ar); f.title = title
        let r = read(text.replacingOccurrences(of: " / ", with: "\n"), into: f, childrenOf: below, file: file, line: line)
        XCTAssertEqual(shape(r.family), wanted, text, file: file, line: line)
        XCTAssertEqual(r.proposal.questions.count, ask, "\(text)\n\(r.proposal.questions.map { $0.text(.ar) + " " + $0.names.joined(separator: ",") })", file: file, line: line)
    }

    // MARK: marks in front of the names
    func testMarksAreDecoration() {
        for (t, n) in [("👦 سالم / 👧 نورة", "سالم,نورة♀"), ("❤️ سالم / 💙 فهد / 💚 ناصر / 💛 مبارك", "سالم,فهد,ناصر,مبارك"), ("- سالم / – فهد / — ناصر", "سالم,فهد,ناصر"), ("- سالم / • فهد", "سالم,فهد"), ("🔹 سالم / 🔸 فهد / 🔹 ناصر / 🔸 مبارك", "سالم,فهد,ناصر,مبارك"),
                       ("1️⃣ سالم / 2️⃣ فهد / 🔟 مبارك", "سالم,فهد,مبارك"), ("✅ سالم / ☑️ فهد / ✔️ ناصر", "سالم,فهد,ناصر"), ("🌹 سالم / ⭐ فهد / 🌴 ناصر / 🌹 مبارك / 🌴 بدر", "سالم,فهد,ناصر,مبارك,بدر"), ("• سالم / - فهد / - ناصر / ▪ علي", "سالم,فهد,ناصر,علي"),
                       ("👦🏻 سالم / 👶 فهد / 👧🏽 غلا", "سالم,فهد,غلا♀"), ("ـ سالم / - فهد / * ناصر", "سالم,فهد,ناصر"), ("🔴 سالم / 🟢 فهد / 🔵 ناصر", "سالم,فهد,ناصر")] { check("عيال راشد: / " + t, "راشد(\(n))") }
        check("راشد / 👨‍🦳 سالم / 👨🏻 فهد / 👨🏽 ناصر / 👩 منيرة", "راشد(سالم,فهد,ناصر,منيرة♀)")
        // a line of his own between two of them changes nothing
        check("عيال راشد: / 🔹 سالم / عياله: محمد / 🔸 فهد / عياله: علي", "راشد(سالم(محمد),فهد(علي))")
        check("- Ali\n– Veli".replacingOccurrences(of: "-", with: "Osman:\n-"), "Osman(Ali,Veli)")
    }
    func testMarksOfGenerations() {
        check("👴 راشد / 👨 سالم / 👦 محمد / 👦 علي / 👧 نورة / 👨 فهد / 👦 يوسف / 👧 حصة", "راشد(سالم(محمد,علي,نورة♀),فهد(يوسف,حصة♀))")
        check("عيال ناصر: / • راشد / - علي / - سعد / • خالد / - فهد", "ناصر(راشد(علي,سعد),خالد(فهد))"); check("ناصر / 1- راشد / - علي / – سعد / 2- خالد / - فهد", "ناصر(راشد(علي,سعد),خالد(فهد))")
        check("⭐ ناصر / 🌹 راشد / 🌹 خالد", "ناصر(راشد,خالد)"); check("🔹 راشد / 🔸 علي / 🔸 سعد / 🔹 خالد / 🔸 فهد".replacingOccurrences(of: "🔹 راشد", with: "عيال ناصر / 🔹 راشد"), "ناصر(راشد(علي,سعد),خالد(فهد))")
        // one by one: sons or brothers, only the family knows
        let t = "عيال ناصر:\n• راشد\n- علي\n• خالد\n- فهد", r = read(t); XCTAssertEqual(shape(r.family), "ناصر(راشد,خالد)"); XCTAssertEqual(r.proposal.questions.map { $0.choices.map(\.title.ar) }, [["راشد بن ناصر", "ناصر"], ["خالد بن ناصر", "ناصر"]])
        XCTAssertEqual(shape(read(t, answer: r.proposal.questions.map { ($0.id, $0.choices[0].answer) }).family), "ناصر(راشد(علي),خالد(فهد))")
    }
    func testDoctorIsNoLetterOfAList() {
        for (t, n) in [("خالد / د. احمد / سعود", "خالد,احمد,سعود"), ("خالد / الشيخ عبدالإله / د. احمد", "خالد,الشيخ عبدالإله,احمد"), ("خالد / م. تركي / د. سعد / فهد", "خالد,تركي,سعد,فهد"), ("خالد / أ. احمد / أ. سعد", "خالد,احمد,سعد"),
                       ("أ. احمد / ب. سعد / ج. فهد / د. خالد", "احمد,سعد,فهد,خالد"), ("أ- احمد / ب- سعد / ج- فهد / د- خالد / هـ- بدر", "احمد,سعد,فهد,خالد,بدر")] { check(t, "محمد(\(n))", into: "محمد", below: 0) }
        check("عيال محمد: / 1- خالد / أ. احمد / ب. سعد / 2- فهد", "محمد(خالد(احمد,سعد),فهد)")
    }
}
