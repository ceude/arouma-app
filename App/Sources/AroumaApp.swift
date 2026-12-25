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
        return AppModel(folder: support, documents: documents, cache: caches, fonts: fonts, prefs: UserDefaults.standard, shop: Shopping(AppStoreShop(), prefs: Keychain()))
    }
}
