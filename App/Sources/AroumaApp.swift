import AroumaCore
import SwiftUI

@main struct AroumaApp: App {
    @State private var app = AroumaApp.start()
    var body: some Scene { WindowGroup { RootView(app: app) } }

    /// The families lie in "Application Support", finished files in "Documents", where the Files app shows them.
    @MainActor private static func start() -> AppModel {
        let fm = FileManager.default, support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0], caches = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0], documents = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fonts = Bundle.main.resourceURL?.appendingPathComponent("fonts")
        #if DEBUG
        if let a = TestStart.app(caches, fonts) { return a }
        #endif
        return AppModel(folder: support, documents: documents, cache: caches, fonts: fonts, prefs: UserDefaults.standard, shop: Shopping(AppStoreShop()))
    }
}

#if DEBUG
/// What the tests of the pages begin with: `-test-language ar -test-family demo -test-shop all`. Nothing of a real user is touched.
@MainActor enum TestStart {
    static func app(_ caches: URL, _ fonts: URL?) -> AppModel? {
        let a = ProcessInfo.processInfo.arguments; func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        guard let l = value("-test-language").flatMap(Language.init(rawValue:)) else { return nil }
        let d = caches.appendingPathComponent("Test-" + UUID().uuidString, isDirectory: true)
        let all = value("-test-shop") == "all", m = AppModel(folder: d.appendingPathComponent("support"), documents: d.appendingPathComponent("documents"), cache: caches, fonts: fonts, prefs: MemoryPrefs(), shop: Shopping(PracticeShop(owned: all ? [Shop.allProduct] : [])), preferred: [l.rawValue], region: "")
        if value("-test-family") == "demo" { m.adopt(Demo.family(l)) }
        return m
    }
}
#endif
