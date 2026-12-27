import AroumaCore
import XCTest
@testable import AppModel
#if canImport(ArtEngine)

/// With the real engine. AROUMA_LOOK=<folder> keeps the pictures.
@MainActor final class StudioTests: XCTestCase {
    static let look = ProcessInfo.processInfo.environment["AROUMA_LOOK"].map { URL(fileURLWithPath: $0) }
    func keep(_ r: Raster, _ n: String) { if let d = StudioTests.look { var o = Data("P6 \(r.width) \(r.height) 255\n".utf8); for i in 0..<r.width * r.height { o += r.pixels[i * 4..<i * 4 + 3] }; try? o.write(to: d.appendingPathComponent(n + ".ppm")) } }
    func keep(_ u: URL, _ n: String) { if let d = StudioTests.look { try? FileManager.default.removeItem(at: d.appendingPathComponent(n)); try? FileManager.default.copyItem(at: u, to: d.appendingPathComponent(n)) } }

    func testTreeAndThread() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); a.tree.refresh(); XCTAssertNotNil(a.tree.progress); await a.tree.waitUntilDrawn()
        let s = try XCTUnwrap(a.tree.shown); XCTAssertNil(a.tree.progress); XCTAssertEqual(s.spots.count, 53); keep(s.picture, "tree.jpg")
        for p in a.family!.allPeople { let q = try XCTUnwrap(s.spot(p.id)); XCTAssertEqual(s.person(at: q.x, q.y, reach: 4), p.id, p.name) }
        XCTAssertNil(s.person(at: 2, 2, reach: 4))
        let f = a.family!, me = f.me!, other = f.allPeople.first { $0.name == "بندر" }!, k = Kinship(me, other.id, in: f)!
        let t = try XCTUnwrap(ThreadScene(k, shown: s, aspect: 390.0 / 330)); XCTAssertEqual(t.stops.count, k.path.count); XCTAssertEqual(t.width / t.height, 390.0 / 330, accuracy: 0.001)
        for q in t.stops { XCTAssertTrue(q.x > t.x && q.x < t.x + t.width && q.y > t.y && q.y < t.y + t.height) }
        // the names stay clear of the clock and of the card, on narrow pictures and on wide ones
        for (aspect, head, foot) in [(390.0 / 520, 0.22, 0.07), (375.0 / 300, 0.26, 0.11)] {
            let v = try XCTUnwrap(ThreadScene(k, shown: s, aspect: aspect, head: head, foot: foot)); XCTAssertEqual(v.width / v.height, aspect, accuracy: 0.001)
            for q in v.stops { XCTAssertTrue(q.y - q.h / 2 > v.y + v.height * head && q.y + q.h / 2 < v.y + v.height * (1 - foot) && q.x - q.w / 2 > v.x && q.x + q.w / 2 < v.x + v.width) }
        }
        // the same state again is not drawn again; a new name is
        a.tree.refresh(); XCTAssertNil(a.tree.progress)
        a.edit { try $0.add("ضاري", to: other.id) }; a.tree.refresh(after: 0); await a.tree.waitUntilDrawn(); XCTAssertEqual(a.tree.shown?.spots.count, 54)
        // an ornament of the bought sheet does not touch the tree
        a.edit { $0.setOrnament("frame", of: .mahtut, on: false) }; a.tree.refresh(); XCTAssertNil(a.tree.progress)
    }
    func testTilesMatchTheWhole() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); let j = try ArtJob(treeOf: a.family!), s = try await a.studio.sheet(j)
        let t = Tile.covering(x: 300, y: 300, width: 100, height: 160, scale: 3, sheet: s.width, s.height); XCTAssertFalse(t.isEmpty)
        let one = try await a.studio.tile(j, t[0], look: .clean), f = t[0].frame
        let same = try await a.studio.region(j, x: f.x, y: f.y, width: f.size, height: f.size, scale: 3, look: .clean); XCTAssertEqual(one, same)
        XCTAssertNil(Tile.scale(for: 2, base: 2.048, look: .clean)); XCTAssertEqual(Tile.scale(for: 3.2, base: 2.048, look: .clean), 3); XCTAssertEqual(Tile.scale(for: 40, base: 2.048, look: .clean), 12)
    }
    func testStopAndShare() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); let j = try ArtJob(a.family!, art: .nakhla, app: .ar, copy: .home), studio = a.studio
        let one = Task { try await studio.sheet(j) }, two = Task { try await studio.sheet(j) }
        try await Task.sleep(nanoseconds: 50_000_000); one.cancel()
        let s = try await two.value; XCTAssertEqual(s.spots.count, 53)
        if case .success = await one.result { XCTFail("a cancelled caller gets nothing") }
        let k = try ArtJob(a.family!, art: .shamsa, app: .ar, copy: .home), three = Task { try await studio.sheet(k) }
        try await Task.sleep(nanoseconds: 50_000_000); three.cancel(); _ = await three.result
        let again = try await studio.sheet(k); XCTAssertEqual(again.spots.count, 53)      // asked for again right after it was stopped
    }
    /// The name shown at its true size stands whole in the window, with room at both ends.
    func testTheTrueSizeNameFitsItsWindow() async throws {
        for l in Language.allCases {
            let a = newApp(shop: PracticeShop(owned: [])); a.adopt(Demo.family(l))
            for id in ArtID.allCases {
                a.order.choose(id); await a.order.measure(); let s = try await a.studio.sheet(a.order.previewJob!), p = try XCTUnwrap(a.order.closest(in: s))
                let c = abs(cos(p.ang)), d = abs(sin(p.ang)); XCTAssertLessThan(p.w * c + p.h * d, 72, "\(l) \(id)"); XCTAssertLessThan(p.w * d + p.h * c, 46, "\(l) \(id)")
            }
        }
    }
    func testAllSixAndTheirChecks() async throws {
        let a = newApp(shop: PracticeShop(owned: [Shop.allProduct])); a.adopt(Demo.family(.ar)); a.edit { $0.setDaughters(.names) }
        for id in ArtID.allCases {
            a.order.choose(id); await a.order.measure(); let c = try XCTUnwrap(a.order.check, id.rawValue); XCTAssertGreaterThan(c.smallest, 1)
            let look = Look.marked(T.watermark[.ar], strength: 0.8), u = try await a.studio.picture(a.order.previewJob!, longest: 700, look: look); XCTAssertEqual(a.studio.known(a.order.previewJob!, longest: 700, look: look), u); XCTAssertNil(a.studio.known(a.order.previewJob!, longest: 700, look: .clean)); keep(u, "p_\(id).jpg")
            let s = try await a.studio.sheet(a.order.previewJob!); XCTAssertEqual(s.faults, [:], id.rawValue); XCTAssertNotNil(a.order.closest(in: s)); let near = try XCTUnwrap(s.piece(tall: 0.42), id.rawValue); XCTAssertLessThan(near.spot.w * abs(sin(near.spot.ang)) + near.spot.h * abs(cos(near.spot.ang)), near.height, id.rawValue); XCTAssertLessThan(near.width, 140, id.rawValue)
        }
        // another state of the ornaments uses the same placement
        a.order.choose(.layl); let before = a.order.previewJob!; a.edit { $0.setOrnament("arch", of: .layl, on: false) }; let after = a.order.previewJob!
        XCTAssertNotEqual(before.key, after.key); XCTAssertEqual(before.layoutKey, after.layoutKey); XCTAssertNotNil(a.store.layout(key: after.layoutKey, of: a.family!.id))
        let start = Date(); _ = try await a.studio.sheet(after); XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }
    func testFiles() async throws {
        let a = newApp(shop: PracticeShop(owned: [Shop.product(.mahtut)])); await a.shop.refresh(); a.adopt(Demo.family(.ar)); a.edit { $0.setDaughters(.hidden) }; let m = a.files
        XCTAssertEqual(m.shownArt, .mahtut); XCTAssertTrue(m.hasTwoCopies)
        let a4 = await m.make(.page(.a4)), u = try XCTUnwrap(a4); XCTAssertEqual(u.pathExtension, "pdf"); XCTAssertNil(m.making); XCTAssertNotNil(m.ready(.page(.a4))); keep(u, "a4.pdf")
        let w = await m.make(.page(.wall)), wall = try XCTUnwrap(w); keep(wall, "wall.pdf")
        let c = await m.make(.chat); keep(try XCTUnwrap(c), "chat.jpg")
        m.copy = .home; XCTAssertNil(m.ready(.page(.a4))); m.copy = .majlis
        a.edit { e in try e.add("ضاري", to: e.family.rootID!) }; XCTAssertNil(m.ready(.page(.a4)), "a new name makes the file old")
        let b4 = await m.make(.page(.a4)); XCTAssertNotNil(b4)
        XCTAssertTrue(m.message(m.order(.majlis)).contains("70")); XCTAssertTrue(m.message(m.order(.wall)).contains("300"))
        // nothing without a purchase
        m.art = .layl; XCTAssertEqual(m.shownArt, .mahtut)
        let poor = newApp(); poor.adopt(Demo.family(.ar)); let no = await poor.files.make(.chat); XCTAssertNil(no)
    }
    /// The piece on the page of the words shows them on every artwork.
    /// The drawn verses on the page of words carry exactly the text that is printed.
    func testDrawnVerses() throws {
        for v in Phrase.choices(.verse) { let s = try String(contentsOf: sources.appendingPathComponent("Resources/Assets.xcassets/verse_\(v.id).imageset/verse.svg"), encoding: .utf8); XCTAssertTrue(s.contains("<desc>\(v.arabic)</desc>"), "run scripts/verses.py: \(v.id)") }
    }
    func testWordsPicture() async throws {
        for l in [Language.ar, .tr] {
            let a = newApp(); a.setLanguage(l); a.adopt(Demo.family(l)); if l == .ar { a.edit { $0.setDaughters(.names) } }
            let words: [(String, Phrase)] = [("dua", .standard), ("hadith", Phrase(kind: .hadith, id: Phrase.choices(.hadith)[1].id)), ("verse", Phrase(kind: .verse, id: Phrase.choices(.verse)[1].id))]
            let own = Phrase(kind: .poem, first: "Kökümüz bir, dallarımız ayrı", second: "Hepimiz aynı çınarın yaprağıyız")
            for art in ArtID.allCases { a.order.choose(art); for (n, p) in l == .ar ? words : [("own", own)] {
                a.order.write(p); let j = try XCTUnwrap(a.order.previewJob), s = try await a.studio.sheet(j), r = OrderModel.words(art, verse: p.kind == .verse, sheet: s.width, s.height)
                XCTAssertGreaterThanOrEqual(r.x, 0); XCTAssertGreaterThanOrEqual(r.y, 0); XCTAssertLessThanOrEqual(r.y + r.height, s.height)
                if StudioTests.look != nil { keep(try await a.studio.region(j, x: r.x, y: r.y, width: r.width, height: r.height, scale: 700 / r.width, look: a.shop.wordsLook(art, l)), "words_\(l.rawValue)_\(art.rawValue)_\(n)") }
                // the signs of the Mushaf, seen from close by
                if StudioTests.look != nil, p.kind == .verse, art == .mahtut || art == .nakhla { keep(try await a.studio.region(j, x: r.x, y: r.y, width: r.width, height: r.height, scale: 6, look: .clean), "verse_close_\(art.rawValue)") }
            } }
        }
    }
    func testRoomsAndWallpaper() async throws {
        let a = newApp(); a.adopt(Demo.family(.ar)); a.edit { $0.setDaughters(.names) }
        let rooms = try Room.all(Data(contentsOf: sources.appendingPathComponent("Resources/Rooms/rooms.json"))); XCTAssertEqual(Set(rooms.keys), ["desk", "hall", "majlis", "large", "huge", "wall"])
        guard let d = StudioTests.look else { return }
        func ppm(_ n: String) throws -> Raster { let b = try [UInt8](Data(contentsOf: d.appendingPathComponent(n + ".ppm"))); let h = String(decoding: b.prefix(20), as: UTF8.self).split(separator: "\n"), wh = h[1].split(separator: " ").compactMap { Int($0) }; let off = h[0].count + h[1].count + h[2].count + 3; var r = Raster(width: wh[0], height: wh[1]); for i in 0..<wh[0] * wh[1] { for c in 0..<3 { r.pixels[i * 4 + c] = b[off + i * 3 + c] } }; return r }
        for (n, r) in rooms {
            let art: ArtID = n == "hall" ? .najd : n == "large" || n == "huge" ? .layl : n == "desk" ? .sadu : .mahtut
            let j = a.order.job(art, paper: n == "wall" ? .wall : .majlis)!
            let whole = try await a.studio.whole(j, width: 1200, look: .clean), start = Date()
            keep(r.hang(whole, in: try ppm("in_" + n), light: try ppm("in_" + n + "_light")), "room_" + n); print("NOTE room", n, Date().timeIntervalSince(start))
        }
        let p = Wallpaper.place(screen: 1179, 2556, art: 700, 1000), art = try await a.studio.whole(a.order.job(.layl)!, width: p.width, look: .clean); keep(Wallpaper.compose(screen: 1179, 2556, art: art), "wallpaper")
    }
    func testThreeHundredNames() async throws {
        let a = newApp(); var e = FamilyEditor(Family(title: "آل وارف", founder: "حمد بن راشد", language: .ar)); var open = [e.family.rootID!], i = 0; let names = ["ناصر", "علي", "عمر", "سليمان", "يوسف", "خالد", "راشد", "سعد", "عبدالله", "محمد", "فهد"]
        while e.family.count < 300 { let f = open.removeFirst(); for _ in 0..<(i % 3 + 2) where e.family.count < 300 { open.append(try e.add(names[i % 11] , to: f)); i += 1 } }
        a.adopt(e.family); let start = Date(); a.tree.refresh(); await a.tree.waitUntilDrawn(); XCTAssertEqual(a.tree.shown?.spots.count, 300); print("NOTE 300 names", Date().timeIntervalSince(start))
        let s = a.tree.shown!, t0 = Date(); _ = try await a.studio.tile(s.job, Tile(scale: 6, x: 4, y: 5), look: s.look); print("NOTE tile", Date().timeIntervalSince(t0))
    }
}
#endif
