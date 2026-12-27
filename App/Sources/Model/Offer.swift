import AroumaCore
import Foundation

/// The two moments at which the artworks are offered without being asked for, each of them once on a phone:
/// when the family's name has just been typed, and when the tree has filled for the first time. `shop` is the same page, opened from the settings whenever it is wanted.
enum Offer: String, CaseIterable, Identifiable, Sendable {
    case name, grown, shop
    var id: String { rawValue }
    fileprivate var key: String { "offer-" + rawValue }
    /// From this many names on the pictures show the family's own.
    static let enough = 12
}

extension AppModel {
    /// Not for a relative who fills in a branch, not for a buyer, and not while the store has no prices: a page on which nothing can be bought is only in the way.
    func mayOffer(_ o: Offer) -> Bool {
        guard o != .shop, let f = family, !isBranch, !Letters.clean(f.title).isEmpty else { return false }
        return shop.owned.isEmpty && !shop.prices.isEmpty && prefs.text(o.key) == nil && (o == .name || f.count >= Offer.enough)
    }
    /// The finished tree is in sight and nothing else is going on.
    var isTimeToOffer: Bool { offer == nil && alert == nil && path.isEmpty && tab == .tree && tree.selected == nil && mayOffer(.grown) }

    /// Goes to these pages; before them, once, come the artworks with the family's name.
    func proceed(to next: [Route]) { if mayOffer(.name) { show(.name, before: next) } else { path = next } }
    func show(_ o: Offer, before next: [Route]? = nil) { if o != .shop { prefs.set("1", o.key) }; offerNext = next; offer = o }
    /// `bought`: the artwork whose files are wanted first. Somebody with one name only goes on with the names.
    func closeOffer(bought: ArtID? = nil) {
        guard offer != nil else { return }
        let next = offerNext; offer = nil; offerNext = nil
        if let bought { files.art = bought; say(T.offerBought[language]); if next == nil { home(.files) } }
        if let next { path = next }
    }
    /// From the shop straight to an artwork that was bought before.
    func leaveShop(to a: ArtID) { offer = nil; offerNext = nil; files.art = a; home(.files) }
    func neverOffer() { for o in Offer.allCases { prefs.set("1", o.key) } }

    /// What the page shows: the family's own tree, or, while it has hardly any names, the sample tree under the family's name and its oldest ancestor.
    func offerJob(_ a: ArtID) -> ArtJob? {
        guard let f = family else { return nil }
        return f.count >= Offer.enough ? order.job(a, copy: nil) : sampleJob(a, title: f.title, founder: f.founder, script: f.script, late: f.root?.passedAway ?? true)
    }
    func sampleJob(_ a: ArtID, title: String, founder: String, script: Script, late: Bool) -> ArtJob? {
        var e = FamilyEditor(Demo.family(language, script: language == .ar ? nil : script))
        if !Letters.clean(title).isEmpty { e.setTitle(title) }; if !Letters.clean(founder).isEmpty { e.setFounder(founder, passedAway: late) }
        return try? ArtJob(e.family, art: a, app: language, copy: .home, date: Date(timeIntervalSince1970: 1_790_000_000))
    }
}
