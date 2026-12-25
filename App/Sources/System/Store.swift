import AroumaCore
import Foundation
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
    func restore() async throws { try await AppStore.sync() }
    func changes() -> AsyncStream<Void> {
        AsyncStream { c in
            let t = Task { for await r in Transaction.updates { if case .verified(let x) = r { await x.finish() }; c.yield() }; c.finish() }
            c.onTermination = { _ in t.cancel() }
        }
    }
}
