#if DEBUG
import AroumaCore
import Foundation

/// What the pictures of the pages and the tests begin with, for example:
/// `-test-language ar -test-page relation -test-shop all`. Nothing of a real user is touched. Not part of the app in the store.
@MainActor enum TestStart {
    static func app(_ caches: URL, _ fonts: URL?) -> AppModel? {
        let a = ProcessInfo.processInfo.arguments; func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        guard let l = value("-test-language").flatMap(Language.init(rawValue:)) else { return nil }
        let d = caches.appendingPathComponent("Test-" + UUID().uuidString, isDirectory: true), page = value("-test-page")
        let shop = Shopping(PracticeShop(owned: value("-test-shop") == "all" ? [Shop.allProduct] : value("-test-shop") == "one" ? [Shop.product(.mahtut)] : [], pause: page?.hasPrefix("buying") == true ? 600 : 0))
        let m = AppModel(folder: d.appendingPathComponent("support"), documents: d.appendingPathComponent("documents"), cache: caches, fonts: fonts, prefs: MemoryPrefs(), shop: shop, preferred: [l.rawValue], region: "")
        if let f = value("-test-family") { if let g = f == "demo" ? Demo.family(l) : large(f, l) { m.adopt(g) } }
        if page != nil || m.family != nil { m.neverOffer() }                // pictures of a page show that page; walks from the welcome meet the offer
        if let page { open(page, m, l) }
        return m
    }

    /// The invented family of 300 names for the pictures in the store (Store/pictures/family-ar.json).
    private struct Kin: Decodable { let name: String, sex: Sex, late: Bool, kids: [Kin] }
    static func large(_ path: String, _ l: Language) -> Family? {
        guard let d = FileManager.default.contents(atPath: path), let k = try? JSONDecoder().decode(Kin.self, from: d) else { return nil }
        var e = FamilyEditor(Family(title: T.familyNameSample[l], founder: T.founderSample[l], language: l, script: l == .ar ? nil : .latn, founderPassedAway: true, now: Date(timeIntervalSince1970: 1_790_000_000)))
        guard let root = e.family.rootID else { return nil }
        func put(_ kids: [Kin], _ f: Person.ID) { for c in kids { if let id = try? e.add(c.name, sex: c.sex, to: f, passedAway: c.late) { put(c.kids, id) } } }
        put(k.kids, root)
        var me = root; for i in [1, 0, 0] { let c = e.family.children(of: me).filter { $0.sex == .male }; if let n = c.indices.contains(i) ? c[i] : c.first { me = n.id } }
        e.setMe(me); return e.family
    }
    /// Name of the room picture that stands for a photo of the user's own wall.
    static var photo: String?
    /// The menu below the family's name is open.
    static var menu = false
    /// What the page for pasting begins with.
    static var typed: String?
    /// Branches in every state: one's own, taken over, come back, sent.
    private static func share(_ m: AppModel, _ sons: [Person], _ l: Language) {
        let who = l == .ar ? ["جابر بن علي", "عثمان بن عمر", "عبدالعزيز بن سليمان"] : l == .tr ? ["Cabir", "Osman", "Aziz"] : ["Jabir", "Uthman", "Abdulaziz"], new = l == .ar ? ["وائل", "غازي"] : l == .tr ? ["Vahit", "Gazi"] : ["Adam", "Ghazi"]
        for (i, s) in sons.prefix(4).enumerated() {
            if i == 0 { m.edit { $0.markOwnBranch(s.id) }; continue }
            guard let p = m.edit({ try $0.sendBranch(s.id, to: who[i - 1]) }), i < 3 else { continue }
            var e = FamilyEditor(p.family()); if let r = e.family.rootID, let c = e.family.childIDs(of: r).last { for n in new { _ = try? e.add(n, sex: .male, to: c) } }
            guard let back = try? e.family.returnBranch(by: who[i - 1]), let x = m.edit({ try $0.receive(back) }) else { continue }
            if i == 1, let f = m.family { _ = Reviewing(x.id, in: f)?.approve(in: m) }
        }
    }

    /// Opens one page straight away, with the invented family in it.
    private static func open(_ page: String, _ m: AppModel, _ l: Language) {
        switch page {
        case "welcome": return
        case "start": m.go(.start); return
        case "first":
            m.begin(title: l == .ar ? "آل وارف" : l == .tr ? "Çınar" : "Al Warif", founder: l == .ar ? "حمد بن راشد" : l == .tr ? "Hamdi Çınar" : "Hamad bin Rashid", script: l == .ar ? nil : .latn)
            m.path = [.addNames(m.family!.rootID!)]; return
        case "offer":
            m.begin(title: T.familyNameSample[l], founder: T.founderSample[l], script: l == .ar ? nil : .latn, late: true)
            m.show(.name, before: [.addNames(m.family!.rootID!)]); return
        case "script": m.adopt(Demo.family(l, script: .arab)); m.path = [.script]; return
        default: break
        }
        if m.family == nil { m.adopt(Demo.family(l)) }
        guard let f = m.family, let root = f.rootID else { return }
        let sons = f.children(of: root), one = sons.first.flatMap { f.children(of: $0.id).dropFirst().first }?.id ?? root
        switch page {
        case "person-card": m.tree.selected = one
        case "add": m.path = [.addNames(sons.first?.id ?? root)]
        case "paste": m.path = [.paste(nil)]
        case "paste-full":
            // names that stand once in the family of 300, so that everything is understood
            typed = l == .ar ? "ريان بن هشام بن خالد\nيزيد بن حاتم بن إبراهيم\nغازي وفواز ابنا متعب" : l == .tr ? "Kemal oğlu Yiğit\nTarık: Yunus, Vedat, Çınar\nOrhan oğlu Vahit" : "Rayan son of Hisham\nHatim: Yazid, Zayn, Adam\nMutaib: Ghazi"
            m.path = [.paste(nil)]
        case "import":
            let list = l == .ar ? "هزاع بن سليمان بن حمد\nزياد بن خالد بن ناصر\nنايف بن راشد\nقصي بن فلان" : l == .tr ? "Selman oğlu Hamza\nHalit oğlu Ziya\nRaşit oğlu Nail\nAhmet oğlu Kasım" : "Hazza, son of Sulayman\nZiyad, son of Khalid\nMishal, son of Rashid\nQusay, son of Fulan"
            if m.startImport(Data(list.utf8), name: "list.txt") { m.path = [.importFile] }
        case "names": m.path = [.names(nil)]
        case "search": m.path = [.search(.browse)]
        case "relation": m.path = [.relation(one)]
        case "person": m.path = [.person(one)]
        case "person-edit": m.path = [.person(one), .editPerson(one)]
        case "branches": share(m, sons, l); m.path = [.branches]
        case "branch-in", "branch-review":
            guard let s = sons.last, let p = m.edit({ try $0.sendBranch(s.id, to: l == .ar ? "أحمد" : l == .tr ? "Ahmet" : "Ahmad") }) else { return }
            if page == "branch-in" { if let d = try? p.data() { m.receive(d, name: "branch.arouma") }; return }
            var e = FamilyEditor(p.family()); let names = l == .ar ? ["وائل", "غازي"] : l == .tr ? ["Vahit", "Gazi"] : ["Adam", "Ghazi"]
            if let r = e.family.rootID, let c = e.family.childIDs(of: r).last { for n in names { _ = try? e.add(n, sex: .male, to: c) } }
            if let back = try? e.family.returnBranch(by: l == .ar ? "أحمد" : l == .tr ? "Ahmet" : "Ahmad"), let d = try? back.data() { m.receive(d, name: "back.arouma") }
        case "family-menu", "family-menu-one":
            menu = true; guard page == "family-menu" else { return }
            for n in l == .ar ? ["آل ساري", "آل نجم"] : l == .tr ? ["Yıldız", "Aksoy"] : ["Al Sari", "Al Najm"] { var g = FamilyEditor(Demo.family(l)); g.setTitle(n); m.restoreBeside(g.family) }
            m.open(f.id)
        case "offer-grown": m.show(.grown)
        case "collection": m.tab = .collection
        case "files": m.tab = .files
        case "daughters": m.path = [.artwork(.mahtut), .daughters]
        case "phrase": m.path = [.artwork(.mahtut), .phrase]
        case "ornaments": m.path = [.artwork(.mahtut), .ornaments]
        case "phrase-verse": m.order.choose(.najd); m.order.write(Phrase(kind: .verse)); m.path = [.artwork(.najd), .phrase]
        case "phrase-own": m.order.write(Phrase(kind: .poem, first: l == .ar ? "نحن عائلة واحدة" : l == .tr ? "Kökümüz bir, dallarımız ayrı" : "One root, many branches", second: l == .ar ? "وجذورنا في هذه الأرض" : "")); m.path = [.artwork(.mahtut), .phrase]
        case "wall-desk": m.order.setPaper(.a4); m.path = [.artwork(.mahtut), .wall]
        case "wall-huge": m.order.choose(.layl); m.order.setPaper(.wall); m.path = [.artwork(.layl), .wall]
        case "wall-own": photo = "hall"; m.path = [.artwork(.mahtut), .wall]
        case "check-mural": m.order.setPaper(.wall); m.path = [.artwork(.mahtut), .check]
        // the store does not answer: what was pressed shows it
        case "buying-one", "buying-all": m.path = [.artwork(.mahtut), .buy]; Task { _ = await m.shop.buy(page == "buying-all" ? Shop.allProduct : Shop.product(.mahtut)) }
        case "wall": m.path = [.artwork(.mahtut), .wall]
        case "check": m.path = [.artwork(.mahtut), .check]
        case "buy": m.path = [.artwork(.mahtut), .buy]
        case "settings": m.path = [.settings]
        case "shop": m.path = [.settings]; m.show(.shop)
        default:
            // "artwork-layl": the page of one artwork
            if page.hasPrefix("artwork-"), let a = ArtID(rawValue: String(page.dropFirst(8))) { m.order.choose(a); m.tab = .collection; m.path = [.artwork(a)] }
        }
    }
}
#endif
