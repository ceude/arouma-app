import AroumaCore
import Foundation
#if canImport(Security)
import Security
#endif
import StoreKit

/// The App Store. Purchases are bought once and belong to the Apple account for good.
struct AppStoreShop: ShopBackend {
    enum Problem: Error { case unknownProduct, notVerified }
    func prices(_ ids: [String]) async throws -> [String: Price] {
        let all = try await Product.products(for: ids)
        return Dictionary(all.map { ($0.id, Price(text: $0.displayPrice, amount: $0.price)) }, uniquingKeysWith: { a, _ in a })
    }
    func buy(_ id: String) async throws -> Purchase {
        guard let p = try await Product.products(for: [id]).first else { throw Problem.unknownProduct }
        switch try await p.purchase() {
        case .success(let r):
            guard case .verified(let t) = r else { throw Problem.notVerified }
            await t.finish(); return .done
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }
    func owned() async -> Set<String> {
        var ids: Set<String> = []
        for await r in Transaction.currentEntitlements { if case .verified(let t) = r, t.revocationDate == nil { ids.insert(t.productID) } }
        return ids
    }
    func givenBack(_ ids: Set<String>) async -> Set<String> {
        var back: Set<String> = []
        for id in ids { if case .verified(let t)? = await Transaction.latest(for: id), t.revocationDate != nil { back.insert(id) } }
        return back
    }
    func restore() async throws { do { try await AppStore.sync() } catch StoreKitError.userCancelled { throw CancellationError() } }
    func changes() -> AsyncStream<Void> {
        AsyncStream { c in
            let t = Task { for await r in Transaction.updates { if case .verified(let x) = r { await x.finish() }; c.yield() }; c.finish() }
            c.onTermination = { _ in t.cancel() }
        }
    }
}

/// Remembers what was bought. Not kept among the settings: their file lies in every backup, where it can be changed by hand.
final class Keychain: Prefs {
    #if canImport(Security)
    private func item(_ k: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "purchases", kSecAttrAccount: k] }
    func text(_ k: String) -> String? {
        var q = item(k), found: CFTypeRef?; q[kSecReturnData] = true; q[kSecMatchLimit] = kSecMatchLimitOne
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let d = found as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    func set(_ v: String?, _ k: String) {
        guard v != text(k) else { return }
        SecItemDelete(item(k) as CFDictionary); guard let v else { return }
        var q = item(k); q[kSecValueData] = Data(v.utf8); q[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
    #else
    func text(_ k: String) -> String? { nil }
    func set(_ v: String?, _ k: String) {}
    #endif
}
