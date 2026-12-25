import AroumaCore
import XCTest
@testable import AppModel

/// Nobody gets a good picture of an artwork without buying it.
@MainActor final class ProtectionTests: XCTestCase {
    private func demo(_ s: ShopBackend = PracticeShop(), _ folder: URL) -> AppModel { let a = newApp(.ar, shop: s, folder: folder); a.adopt(Demo.family(.ar)); return a }
    private func place() -> URL { bench.appendingPathComponent(UUID().uuidString, isDirectory: true) }
    private func files(_ u: URL) -> [String] { ((FileManager.default.enumerator(atPath: u.path)?.allObjects as? [String]) ?? []).filter { $0.hasSuffix(".jpg") || $0.hasSuffix(".pdf") || $0.hasSuffix(".png") } }

    func testBeforeTheFirstPurchaseEverythingIsMarked() async throws {
        let d = place(), a = demo(PracticeShop(), d)
        for l in Language.allCases { for id in ArtID.allCases { XCTAssertNotEqual(a.shop.look(id, l), .clean) }; XCTAssertNotEqual(a.shop.treeLook(l), .clean) }
        a.tree.refresh(after: 0); await a.tree.waitUntilDrawn()
        let s = try XCTUnwrap(a.tree.shown); XCTAssertEqual(s.look, a.shop.treeLook(.ar))
        _ = try await a.studio.picture(a.order.job(.layl)!, longest: 760, look: a.shop.look(.layl, .ar))
        // the files for the print shop, for WhatsApp and for the wallpaper are not made at all
        for id in ArtID.allCases { a.files.art = id; for k in [FilesModel.Kind.page(.a4), .page(.majlis), .chat, .wallpaper] { let u = await a.files.make(k); XCTAssertNil(u); XCTAssertNil(a.files.ready(k)) } }
        // nothing without the mark lies on the phone, and nothing at all where the Files app can see it
        XCTAssertEqual(files(d.appendingPathComponent("documents")), [])
        let kept = files(d); XCTAssertGreaterThanOrEqual(kept.count, 2); for f in kept { XCTAssertTrue(f.contains("-m"), f) }
    }

    func testTheMarkIsInThePieceAndPiecesFitTogether() async throws {
        let a = demo(PracticeShop(), place()), j = a.order.job(.layl)!, look = a.shop.look(.layl, .ar)
        let clean = try await a.studio.region(j, x: 200, y: 300, width: 160, height: 160, scale: 3, look: .clean), marked = try await a.studio.region(j, x: 200, y: 300, width: 160, height: 160, scale: 3, look: look)
        XCTAssertEqual(clean.width, marked.width)
        // it reaches every quarter of the piece
        let w = clean.width, h = clean.height; var hit = [Int](repeating: 0, count: 4)
        for y in 0..<h { for x in 0..<w { let i = (y * w + x) * 4; if abs(Int(clean.pixels[i]) - Int(marked.pixels[i])) + abs(Int(clean.pixels[i + 1]) - Int(marked.pixels[i + 1])) + abs(Int(clean.pixels[i + 2]) - Int(marked.pixels[i + 2])) > 24 { hit[(y * 2 / h) * 2 + x * 2 / w] += 1 } } }
        for n in hit { XCTAssertGreaterThan(Double(n) / Double(w * h / 4), 0.02) }
        // two tiles side by side show one mark, not two halves of different ones
        let t = Tile(scale: 3, x: 1, y: 2), u = Tile(scale: 3, x: 2, y: 2), one = try await a.studio.tile(j, t, look: look), two = try await a.studio.tile(j, u, look: look)
        let both = try await a.studio.region(j, x: t.frame.x, y: t.frame.y, width: t.frame.size * 2, height: t.frame.size, scale: 3, look: look); var far = 0
        for y in 0..<Tile.side { for x in 0..<Tile.side * 2 { let p = x < Tile.side ? one : two, i = (y * Tile.side + x % Tile.side) * 4, k = (y * both.width + x) * 4; for c in 0..<3 where abs(Int(p.pixels[i + c]) - Int(both.pixels[k + c])) > 12 { far += 1 } } }
        XCTAssertLessThan(far, 200)
    }

    func testWhatIsNotBoughtIsNeverAsFineAsPrint() async throws {
        let a = demo(PracticeShop(), place()), j = a.order.job(.najd)!, look = a.shop.look(.najd, .ar)
        let r = try await a.studio.region(j, x: 300, y: 300, width: 400, height: 260, scale: 12, look: look); XCTAssertEqual(r.width, 1300); XCTAssertEqual(r.height, 845)
        let c = try await a.studio.region(j, x: 300, y: 300, width: 50, height: 40, scale: 12, look: .clean); XCTAssertEqual(c.width, 600)
        XCTAssertEqual(Tile.scale(for: 40, base: 2, look: look), 4.5); XCTAssertEqual(Tile.scale(for: 3, base: 2, look: look), 3); XCTAssertEqual(Tile.scale(for: 40, base: 2, look: .clean), 12)
    }

    func testAPurchaseClearsItsOwnArtworkAndARefundMarksItAgain() async throws {
        let shop = PracticeShop(), a = demo(shop, place())
        let bought = await a.shop.buy(Shop.product(.layl)); XCTAssertTrue(bought)
        XCTAssertEqual(a.shop.look(.layl, .ar), .clean); XCTAssertEqual(a.shop.treeLook(.ar), .clean); XCTAssertNotEqual(a.shop.look(.najd, .ar), .clean)
        a.tree.refresh(after: 0); await a.tree.waitUntilDrawn(); XCTAssertEqual(a.tree.shown?.look, .clean)
        await shop.refund(Shop.product(.layl)); await a.shop.refresh()
        XCTAssertNotEqual(a.shop.look(.layl, .ar), .clean)
        a.tree.refresh(after: 0); await a.tree.waitUntilDrawn(); XCTAssertNotEqual(a.tree.shown?.look, .clean)
    }

    /// The clean look may be written out only where a file that was paid for is made, and for the plate with the family's name at the start.
    func testNoPageAsksForTheCleanLookByItself() throws {
        let root = sources.appendingPathComponent("Sources"), all = (FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []).filter { $0.hasSuffix(".swift") }
        XCTAssertGreaterThan(all.count, 20)
        for f in all.sorted() {
            let n = try String(contentsOf: root.appendingPathComponent(f), encoding: .utf8).components(separatedBy: "look: .clean").count - 1
            XCTAssertEqual(n, ["Model/ArtStudio.swift": 2, "Views/StartViews.swift": 1][f] ?? 0, f)
        }
    }
}
