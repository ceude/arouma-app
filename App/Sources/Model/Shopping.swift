import AroumaCore
import Foundation
import Observation

/// What the store says about a product. The text is shown as it comes from the store.
struct Price: Sendable, Equatable { let text: String, amount: Decimal }
enum Purchase: Sendable, Equatable { case done, pending, cancelled }

/// The store itself: StoreKit in the app, a stand-in for tests and previews.
protocol ShopBackend: Sendable {
    func prices(_ ids: [String]) async throws -> [String: Price]
    func buy(_ id: String) async throws -> Purchase
    /// Everything that was bought and not given back.
    func owned() async -> Set<String>
    /// Asks the store again, for a new phone.
    func restore() async throws
    /// Speaks up whenever a purchase arrives or is taken back.
    func changes() -> AsyncStream<Void>
}

@MainActor @Observable final class Shopping {
    @ObservationIgnored private let backend: ShopBackend
    private(set) var prices: [String: Price] = [:]
    private(set) var purchased: Set<String> = []
    private(set) var busy = false
    private(set) var missing = false
    /// The last answer that the user should read.
    var message: Text3?
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(_ b: ShopBackend) { backend = b }
    func start() {
        guard listening == nil else { return }
        listening = Task { [weak self, backend] in
            await self?.refresh(); await self?.loadPrices()
            for await _ in backend.changes() { await self?.refresh() }
        }
    }
    func refresh() async { purchased = await backend.owned() }
    func loadPrices() async {
        guard prices.count < Shop.products.count else { return }
        do { prices = try await backend.prices(Shop.products); missing = prices.isEmpty } catch { missing = true }
    }

    func owns(_ a: ArtID) -> Bool { Shop.owns(a, purchased: purchased) }
    var owned: [ArtID] { Shop.owned(purchased: purchased) }
    func price(_ a: ArtID) -> String? { prices[Shop.product(a)]?.text }
    var allPrice: String? { Shop.offersAll(purchased: purchased) ? prices[Shop.allProduct]?.text : nil }
    /// One price for the line «كل لوحة …»: only when all six cost the same.
    var onePrice: String? { let p = Set(ArtID.allCases.map { price($0) }); return p.count == 1 ? p.first! : nil }

    /// True when the product is now owned.
    @discardableResult func buy(_ id: String) async -> Bool {
        guard !busy else { return false }
        busy = true; message = nil; defer { busy = false }
        do {
            switch try await backend.buy(id) {
            case .done: await refresh(); purchased.insert(id); return true
            case .pending: message = T.buyPending; return false
            case .cancelled: return false
            }
        } catch { message = T.buyFailed; return false }
    }
    func restore() async {
        guard !busy else { return }
        busy = true; message = nil; defer { busy = false }
        do { try await backend.restore(); await refresh(); message = purchased.isEmpty ? T.restoredNone : T.restoredSome } catch { message = T.pricesMissing }
    }
}

/// A store in memory, for tests and for the pictures of the pages.
actor PracticeShop: ShopBackend {
    private var mine: Set<String>; private let answer: Purchase, fails: Bool
    init(owned: Set<String> = [], answer: Purchase = .done, fails: Bool = false) { mine = owned; self.answer = answer; self.fails = fails }
    func prices(_ ids: [String]) async throws -> [String: Price] { if fails { throw URLError(.notConnectedToInternet) }; return Dictionary(uniqueKeysWithValues: ids.map { ($0, $0 == Shop.allProduct ? Price(text: "\(Shop.launchPrices[0].all) ر.س", amount: Shop.launchPrices[0].all) : Price(text: "\(Shop.launchPrices[0].one) ر.س", amount: Shop.launchPrices[0].one)) }) }
    func buy(_ id: String) async throws -> Purchase { if fails { throw URLError(.notConnectedToInternet) }; if answer == .done { mine.insert(id) }; return answer }
    func owned() async -> Set<String> { mine }
    func restore() async throws { if fails { throw URLError(.notConnectedToInternet) } }
    nonisolated func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}
