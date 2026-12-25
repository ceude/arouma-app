import AroumaCore
import Foundation
import XCTest
@testable import AppModel

let bench = FileManager.default.temporaryDirectory.appendingPathComponent("arouma-tests", isDirectory: true)
let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let engineFonts = sources.deletingLastPathComponent().appendingPathComponent("Engine/fonts")

@MainActor func newApp(_ l: Language = .ar, shop: ShopBackend = PracticeShop(), prefs: Prefs = MemoryPrefs(), folder: URL? = nil) -> AppModel {
    let d = folder ?? bench.appendingPathComponent(UUID().uuidString, isDirectory: true)
    return AppModel(folder: d.appendingPathComponent("support"), documents: d.appendingPathComponent("documents"), cache: d.appendingPathComponent("cache"), fonts: engineFonts, prefs: prefs, shop: Shopping(shop), preferred: [l.rawValue], region: "")
}
func fails<T>(_ e: @autoclosure () throws -> T, _ m: String = "", line: UInt = #line) { XCTAssertThrowsError(try e(), m, line: line) }
