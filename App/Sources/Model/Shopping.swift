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
    /// Those of these products that the store took back (refunds). What it knows nothing about, for example without a network, is not named.
    func givenBack(_ ids: Set<String>) async -> Set<String>
    /// Asks the store again, for a new phone. Throws `CancellationError` when the user broke off.
    func restore() async throws
    /// Speaks up whenever a purchase arrives or is taken back.
    func changes() -> AsyncStream<Void>
}

@MainActor @Observable final class Shopping {
    @ObservationIgnored private let backend: ShopBackend
    private(set) var prices: [String: Price] = [:]
    private(set) var purchased: Set<String> = []
    private(set) var busy = false
    /// The product that is being bought: its button shows it, and no other.
    private(set) var buying: String?
    private(set) var missing = false
    private var askedOnce = false
    /// The last answer that the user should read.
    var message: Text3?
    @ObservationIgnored private var listening: Task<Void, Never>?
    @ObservationIgnored private let prefs: Prefs?

    /// `prefs` remembers what was bought, so that a buyer has his artworks from the first moment and without a network.
    init(_ b: ShopBackend, prefs: Prefs? = nil) { backend = b; self.prefs = prefs; purchased = Set((prefs?.text("bought") ?? "").split(separator: " ").map(String.init)) }
    func start() {
        guard listening == nil else { return }
        // first of all: a purchase that was approved while the app was closed is reported right after the start
        let news = backend.changes()
        listening = Task { [weak self] in
            await self?.refresh()
            for await _ in news { await self?.refresh() }
        }
        Task { [weak self] in await self?.loadPrices() }
    }
    func refresh() async {
        let now = await backend.owned(), gone = purchased.subtracting(now), back = gone.isEmpty ? [] : await backend.givenBack(gone)
        if message == T.buyPending, !now.subtracting(purchased).isEmpty { message = nil }
        keep(purchased.union(now).subtracting(back))
    }
    private func keep(_ ids: Set<String>) { purchased = ids; prefs?.set(ids.isEmpty ? nil : ids.sorted().joined(separator: " "), "bought") }
    func loadPrices() async {
        guard prices.count < Shop.products.count else { return }
        do { let p = try await backend.prices(Shop.products); if p.count >= prices.count { prices = p } } catch {}
        missing = prices.isEmpty; askedOnce = true
    }
    /// The store answered, or could not be reached, and this artwork has no price: it cannot be bought at the moment.
    func lacksPrice(_ a: ArtID) -> Bool { missing || (askedOnce && price(a) == nil) }

    func owns(_ a: ArtID) -> Bool { Shop.owns(a, purchased: purchased) }
    var owned: [ArtID] { Shop.owned(purchased: purchased) }
    /// Until an artwork is bought, every picture of it with the family's own names carries the mark.
    func look(_ a: ArtID, _ l: Language) -> Look { owns(a) ? .clean : .marked(T.watermark[l], strength: 0.8) }
    /// The tree of the first page belongs to no artwork, yet it is drawn with the same hand: it is marked, more softly, until the first purchase.
    func treeLook(_ l: Language) -> Look { owned.isEmpty ? .marked(T.brand[l], strength: 0.5) : .clean }
    /// The narrow piece on which the words are read: marked too, but softly enough to read them.
    func wordsLook(_ a: ArtID, _ l: Language) -> Look { owns(a) ? .clean : .marked(T.watermark[l], strength: 0.25) }
    func price(_ a: ArtID) -> String? { prices[Shop.product(a)]?.text }
    var allPrice: String? { Shop.offersAll(purchased: purchased) ? prices[Shop.allProduct]?.text : nil }
    /// One price for the line «كل لوحة …»: only when all six cost the same.
    var onePrice: String? { let p = Set(ArtID.allCases.map { price($0) }); return p.count == 1 ? p.first! : nil }

    /// True when the product is now owned.
    @discardableResult func buy(_ id: String) async -> Bool {
        guard !busy else { return false }
        busy = true; buying = id; message = nil; defer { busy = false; buying = nil }
        do {
            switch try await backend.buy(id) {
            case .done: await refresh(); keep(purchased.union([id])); return true
            case .pending: message = T.buyPending; return false
            case .cancelled: return false
            }
        } catch { message = T.buyFailed; return false }
    }
    func restore() async {
        guard !busy else { return }
        busy = true; message = nil; defer { busy = false }
        do { try await backend.restore(); await refresh(); message = purchased.isEmpty ? T.restoredNone : T.restoredSome } catch is CancellationError {} catch { message = T.pricesMissing }
    }
}

#if DEBUG
/// A store in memory, for tests and for the pictures of the pages. Not part of the app in the store.
actor PracticeShop: ShopBackend {
    private var mine: Set<String>, back: Set<String> = [], silent = false, broken = false; private let answer: Purchase, fails: Bool, pause: Double
    /// `pause`: seconds until the store answers a purchase.
    init(owned: Set<String> = [], answer: Purchase = .done, fails: Bool = false, pause: Double = 0) { mine = owned; self.answer = answer; self.fails = fails; self.pause = pause }
    func prices(_ ids: [String]) async throws -> [String: Price] { if fails { throw URLError(.notConnectedToInternet) }; return Dictionary(uniqueKeysWithValues: ids.map { ($0, $0 == Shop.allProduct ? Price(text: "\(Shop.launchPrices[0].all) ر.س", amount: Shop.launchPrices[0].all) : Price(text: "\(Shop.launchPrices[0].one) ر.س", amount: Shop.launchPrices[0].one)) }) }
    func buy(_ id: String) async throws -> Purchase { if pause > 0 { try? await Task.sleep(nanoseconds: UInt64(pause * 1e9)) }; if fails { throw URLError(.notConnectedToInternet) }; if answer == .done { mine.insert(id) }; return answer }
    func owned() async -> Set<String> { silent ? [] : mine }
    func givenBack(_ ids: Set<String>) async -> Set<String> { silent ? [] : back.intersection(ids) }
    /// What happens in the store itself: a refund, an approval by the parents, no answer, the user who breaks off.
    func refund(_ id: String) { mine.remove(id); back.insert(id) }
    func approve(_ id: String) { mine.insert(id) }
    func fallSilent() { silent = true }
    func breakOff() { broken = true }
    func restore() async throws { if broken { throw CancellationError() }; if fails { throw URLError(.notConnectedToInternet) } }
    nonisolated func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}
#endif
