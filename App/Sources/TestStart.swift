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
        let shop = Shopping(PracticeShop(owned: value("-test-shop") == "all" ? [Shop.allProduct] : []))
        let m = AppModel(folder: d.appendingPathComponent("support"), documents: d.appendingPathComponent("documents"), cache: caches, fonts: fonts, prefs: MemoryPrefs(), shop: shop, preferred: [l.rawValue], region: "")
        if value("-test-family") == "demo" { m.adopt(Demo.family(l)) }
        if let page { open(page, m, l) }
        return m
    }

    /// Opens one page straight away, with the invented family in it.
    private static func open(_ page: String, _ m: AppModel, _ l: Language) {
        switch page {
        case "welcome": return
        case "start": m.go(.start); return
        case "first":
            m.begin(title: l == .ar ? "آل وارف" : l == .tr ? "Çınar" : "Harb", founder: l == .ar ? "حمد بن راشد" : l == .tr ? "Hamdi Çınar" : "Hamad Harb", script: l == .ar ? nil : .latn)
            m.path = [.addNames(m.family!.rootID!)]; return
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
        case "import":
            let list = l == .ar ? "هزاع بن سليمان بن حمد\nزياد بن خالد بن ناصر\nنايف بن راشد\nقصي بن فلان" : l == .tr ? "Selman oğlu Hamza\nHalit oğlu Ziya\nRaşit oğlu Nail\nAhmet oğlu Kasım" : f.childIDs(of: root).prefix(3).compactMap { f[$0]?.name }.map { "Adam, son of " + $0 }.joined(separator: "\n") + "\nSam, son of Oliver"
            if m.startImport(Data(list.utf8), name: "list.txt") { m.path = [.importFile] }
        case "names": m.path = [.names(nil)]
        case "search": m.path = [.search(.browse)]
        case "relation": m.path = [.relation(one)]
        case "person": m.path = [.person(one)]
        case "person-edit": m.path = [.person(one), .editPerson(one)]
        case "branches": if let s = sons.last { _ = m.edit { try $0.sendBranch(s.id, to: l == .ar ? "أحمد" : l == .tr ? "Ahmet" : "Ahmad") } }; m.path = [.branches]
        case "branch-in", "branch-review":
            guard let s = sons.last, let p = m.edit({ try $0.sendBranch(s.id, to: l == .ar ? "أحمد" : l == .tr ? "Ahmet" : "Ahmad") }) else { return }
            if page == "branch-in" { if let d = try? p.data() { m.receive(d, name: "branch.arouma") }; return }
            var e = FamilyEditor(p.family()); let names = l == .ar ? ["وائل", "غازي"] : l == .tr ? ["Vahit", "Gazi"] : ["Adam", "Ghazi"]
            if let r = e.family.rootID, let c = e.family.childIDs(of: r).last { for n in names { _ = try? e.add(n, sex: .male, to: c) } }
            if let back = try? e.family.returnBranch(by: l == .ar ? "أحمد" : l == .tr ? "Ahmet" : "Ahmad"), let d = try? back.data() { m.receive(d, name: "back.arouma") }
        case "collection": m.tab = .collection
        case "files": m.tab = .files
        case "daughters": m.path = [.artwork(.mahtut), .daughters]
        case "phrase": m.path = [.artwork(.mahtut), .phrase]
        case "ornaments": m.path = [.artwork(.mahtut), .ornaments]
        case "wall": m.path = [.artwork(.mahtut), .wall]
        case "check": m.path = [.artwork(.mahtut), .check]
        case "buy": m.path = [.artwork(.mahtut), .buy]
        case "settings": m.path = [.settings]
        default:
            // "artwork-layl": the page of one artwork
            if page.hasPrefix("artwork-"), let a = ArtID(rawValue: String(page.dropFirst(8))) { m.order.choose(a); m.tab = .collection; m.path = [.artwork(a)] }
        }
    }
}
#endif
