import AroumaCore
import XCTest
@testable import AppModel

/// The page that offers the artworks: when it comes, when it must not, and where it leads.
@MainActor final class OfferTests: XCTestCase {
    private func named(_ a: AppModel) { a.begin(title: "آل وارف", founder: "حمد بن راشد", script: nil, late: true) }

    func testAfterTheNameOnce() async {
        let a = newApp(); await a.shop.loadPrices(); named(a); let next: [Route] = [.addNames(a.family!.rootID!)]
        a.proceed(to: next); XCTAssertEqual(a.offer, .name); XCTAssertEqual(a.path, []); XCTAssertTrue(a.isOnDark)
        a.closeOffer(); XCTAssertNil(a.offer); XCTAssertEqual(a.path, next); XCTAssertNil(a.notice)
        a.closeOffer(); XCTAssertEqual(a.path, next)
        // another tree on the same phone: not again
        named(a); a.path = []; a.proceed(to: next); XCTAssertNil(a.offer); XCTAssertEqual(a.path, next)
    }
    func testNotWithoutPricesOrTitle() async {
        // no network at the start: the way is free, and the page may still come later
        let a = newApp(shop: PracticeShop(fails: true)); await a.shop.loadPrices(); named(a); a.proceed(to: [.paste(nil)]); XCTAssertNil(a.offer); XCTAssertEqual(a.path, [.paste(nil)])
        let b = newApp(); await b.shop.loadPrices(); b.begin(title: "", founder: "", script: nil); b.proceed(to: [.paste(nil)]); XCTAssertNil(b.offer); XCTAssertEqual(b.path, [.paste(nil)])
    }
    func testNotForABuyerNorForABranch() async throws {
        let a = newApp(shop: PracticeShop(owned: [Shop.product(.layl)])); await a.shop.refresh(); await a.shop.loadPrices(); named(a); XCTAssertFalse(a.mayOffer(.name)); a.adopt(Demo.family(.ar)); XCTAssertFalse(a.isTimeToOffer)
        let b = newApp(); await b.shop.loadPrices(); b.adopt(Demo.family(.ar)); XCTAssertTrue(b.isTimeToOffer)
        let f = b.family!, s = f.children(of: f.rootID!)[0], p = try XCTUnwrap(b.edit { try $0.sendBranch(s.id, to: "أحمد") }), c = newApp(); await c.shop.loadPrices()
        c.receive(try p.data(), name: "x.arouma"); XCTAssertTrue(c.isBranch); XCTAssertGreaterThanOrEqual(c.family!.count, Offer.enough); XCTAssertFalse(c.isTimeToOffer); XCTAssertFalse(c.mayOffer(.name))
    }
    func testWhenTheTreeHasFilled() async throws {
        let a = newApp(); await a.shop.loadPrices(); named(a); let r = a.family!.rootID!
        for i in 1...10 { a.edit { _ = try $0.add("محمد \(i)", to: r) } }
        XCTAssertEqual(a.family?.count, 11); XCTAssertFalse(a.isTimeToOffer); a.edit { _ = try $0.add("ناصر", to: r) }; XCTAssertTrue(a.isTimeToOffer)
        // only while the tree is in sight and nothing else is going on
        a.path = [.settings]; XCTAssertFalse(a.isTimeToOffer); a.path = []; a.tab = .files; XCTAssertFalse(a.isTimeToOffer); a.tab = .tree; a.tree.selected = r; XCTAssertFalse(a.isTimeToOffer); a.tree.selected = nil
        a.show(.grown); XCTAssertFalse(a.isTimeToOffer); a.closeOffer(); XCTAssertEqual(a.path, []); XCTAssertEqual(a.tab, .tree); XCTAssertFalse(a.isTimeToOffer)
    }
    func testBoughtOnThePage() async {
        let a = newApp(); await a.shop.loadPrices(); named(a); let next: [Route] = [.addNames(a.family!.rootID!)]; a.proceed(to: next)
        let done = await a.shop.buy(Shop.allProduct); XCTAssertTrue(done); a.closeOffer(bought: .layl)
        XCTAssertEqual(a.path, next); XCTAssertEqual(a.files.art, .layl); XCTAssertEqual(a.notice?.text, T.offerBought.ar); XCTAssertFalse(a.mayOffer(.grown))
        let b = newApp(); await b.shop.loadPrices(); b.adopt(Demo.family(.ar)); b.show(.grown); await b.shop.buy(Shop.product(.najd)); b.closeOffer(bought: .najd); XCTAssertEqual(b.tab, .files); XCTAssertEqual(b.files.shownArt, .najd)
    }
    /// From the settings the page may be opened again and again; it takes nothing away from the two offers.
    func testFromTheSettings() async {
        let a = newApp(); await a.shop.loadPrices(); named(a); a.path = [.settings]; XCTAssertFalse(a.mayOffer(.shop))
        for _ in 1...2 { a.show(.shop); XCTAssertEqual(a.offer, .shop); a.closeOffer(); XCTAssertNil(a.offer); XCTAssertEqual(a.path, [.settings]) }
        XCTAssertTrue(a.mayOffer(.name)); a.show(.shop); let done = await a.shop.buy(Shop.product(.sadu)); XCTAssertTrue(done); a.closeOffer(bought: .sadu)
        XCTAssertEqual(a.path, []); XCTAssertEqual(a.tab, .files); XCTAssertEqual(a.files.shownArt, .sadu)
        a.path = [.settings]; a.show(.shop); a.leaveShop(to: .sadu); XCTAssertNil(a.offer); XCTAssertEqual(a.tab, .files); XCTAssertEqual(a.path, [])
        // a tree without a name yet: the sample keeps its own
        let b = newApp(); b.begin(title: "", founder: "حمد", script: nil); XCTAssertNotNil(b.offerJob(.mahtut))
    }
    func testAFileComesFirst() async throws {
        let a = newApp(); await a.shop.loadPrices(); named(a); a.proceed(to: [.addNames(a.family!.rootID!)]); XCTAssertNotNil(a.offer)
        a.receive(try FamilyFile.backup(Demo.family(.ar)), name: "x.arouma"); XCTAssertNil(a.offer); XCTAssertEqual(a.path, [])
    }
    func testWords() {
        XCTAssertEqual(T.offerTitle("شجرة آل وارف", .ar), "آل وارف، لوحةٌ تليق بمجلسكم"); XCTAssertEqual(T.offerTitle("Çınar Ailesi", .tr), "Çınar Ailesi, duvarınızda bir tablo")
        XCTAssertEqual(T.offerGrown(14, .ar), "في شجرتكم الآن 14 اسمًا"); XCTAssertEqual(T.offerGrown(14, .tr), "Ağacınızda artık 14 isim var"); XCTAssertEqual(T.offerGrown(14, .en), "Your tree now has 14 names")
    }
    #if canImport(ArtEngine)
    /// The family's name and its oldest ancestor stand on every sample, and the picture carries the mark.
    func testSamples() async throws {
        for (l, t, r, s) in [(Language.ar, "عائلة العتيبي", "سعود بن محمد", Script.arab), (.tr, "Karamanoğlu Ailesi", "Hacı Mustafa", .latn), (.tr, "Karamanoğlu Ailesi", "Hacı Mustafa", .arab), (.en, "The Al Mansouri Family", "Khalifa bin Zayed", .latn)] {
            let a = newApp(l); a.begin(title: t, founder: r, script: l == .ar ? nil : s, late: true)
            for id in l == .ar ? ArtID.allCases : [.mahtut, .layl] {
                let j = try XCTUnwrap(a.offerJob(id)), look = a.shop.look(id, l); XCTAssertNotEqual(look, .clean); XCTAssertEqual(j.count, 53)
                let sheet = try await a.studio.sheet(j); XCTAssertEqual(sheet.faults.filter { $0.key != "order" }, [:], "\(l) \(id)")          // in a sample two brothers may stand the other way round
                let began = Date(), u = try await a.studio.picture(j, longest: 760, look: look); if id == .mahtut { print("NOTE offer \(l) \(Date().timeIntervalSince(began))") }
                if let d = StudioTests.look { let to = d.appendingPathComponent("offer-\(l.rawValue)-\(s.rawValue)-\(id.rawValue).jpg"); try? FileManager.default.removeItem(at: to); try? FileManager.default.copyItem(at: u, to: to) }
            }
        }
    }
    #endif
}
