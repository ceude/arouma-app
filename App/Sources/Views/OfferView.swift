import AroumaCore
import SwiftUI

/// The six artworks with the family's name, once after the name was typed, once when the tree has filled, and from the settings at any time. Always free to be left.
struct OfferPage: View {
    static let pixels = 760
    let offer: Offer
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var type
    @State private var art = ArtID.mahtut
    /// Artworks that cannot hold a family of this size; they are not sold alone.
    @State private var failed: Set<ArtID> = []
    /// What the words above and the buttons below take; the picture gets the rest.
    @State private var head: CGFloat = 100
    @State private var foot: CGFloat = 285
    private let pale = Color(hex: 0xE9E6DA)
    var body: some View {
        let l = app.language, f = app.present, shop = app.shop, a = Artwork.of(art), own = f.count >= Offer.enough
        GeometryReader { s in
            // the picture gives way to long names and small phones, so that all six and the prices are seen without scrolling
            let tall = room(s.size), size: CGFloat = l == .ar ? 30 : s.size.width < 380 ? 22 : 24
            Page(ground: .forest, spacing: 12, side: 22, bottom: 6) { EmptyView() } content: {
                VStack(spacing: 2) {
                    Heading(offer == .shop ? T.shopTitle[l] : offer == .name ? T.offerTitle(f.title, l) : T.offerGrown(f.count, l), size, color: .gold, side: .middle)
                    Para((own ? T.offerGrownText : T.offerText)[l], 15, color: pale, side: .middle)
                }
                .background { height($head) }.padding(.top, 14)
                ArtPicture(app.offerJob(art), longest: OfferPage.pixels, label: T.artworkLabel(a.name, l)) { if $0 { failed.insert(art) } else { failed.remove(art) } }.id(art)
                    .frame(width: tall * 0.7, height: tall).padding(7).background(Color.wood).shadow(color: .black.opacity(0.55), radius: 16, y: 14).frame(maxWidth: .infinity).padding(.vertical, 4)
                HStack(spacing: 8) { ForEach(Artwork.all) { small($0, l) } }.frame(maxWidth: 380).frame(maxWidth: .infinity)
            } foot: {
                VStack(spacing: 8) {
                    Para(Shop.digitalOnly[l], 13.5, color: .light, side: .middle)
                    if let m = shop.message { Para(m[l], 15, color: .gold, weight: .bold, side: .middle) }
                    if let p = shop.allPrice { BigButton(T.allSix(p, l), .gold, size: 18, busy: shop.buying == Shop.allProduct) { buy(Shop.allProduct) }.waiting(shop, Shop.allProduct).accessibilityIdentifier("offer-all") }
                    if shop.owns(art) { BigButton(T.buyToFiles[l], .outline, size: 16, height: 48, color: .gold) { app.leaveShop(to: art) }.accessibilityIdentifier("open-files") } else if shop.lacksPrice(art) {
                        Para(T.pricesMissing[l], 14.5, color: .gold, side: .middle); BigButton(T.retry[l], .gold, size: 16, height: 48) { Task { await shop.loadPrices() } }
                    } else if let p = shop.price(art) { BigButton(T.offerOne(p, l), .outline, size: 16, height: 48, color: .gold, enabled: !failed.contains(art), busy: shop.buying == Shop.product(art)) { buy(Shop.product(art)) }.waiting(shop, Shop.product(art)).accessibilityIdentifier("offer-one") }
                    BigButton((offer == .shop ? T.close : offer == .name ? T.offerLater : T.offerNotNow)[l], .plain, size: 16.5, height: 46, color: .light) { app.closeOffer() }.accessibilityIdentifier("offer-later")
                    Beside {
                        Text(T.buyOnce[l]).plex(13.5).foregroundStyle(Color(hex: 0xC9D2CA)); Spacer(minLength: 4)
                        Button { Task { await shop.restore(); if offer != .shop, let b = shop.owned.first { app.closeOffer(bought: b) } } } label: { Text(T.restoreShort[l]).plex(13.5).underline().foregroundStyle(Color(hex: 0xC9D2CA)).frame(minHeight: 44) }.disabled(shop.busy).accessibilityIdentifier("restore")
                    }
                }
                .background { height($foot) }
            }
        }
        .background(Color.forest.ignoresSafeArea()).task { await app.shop.loadPrices() }.onDisappear { app.shop.message = nil }
        // whoever owns some of them already sees one that is still to be had
        .onAppear { if offer == .shop, app.shop.owns(art), let a = ArtID.allCases.first(where: { !app.shop.owns($0) }) { art = a } }
        // a purchase that was approved elsewhere arrives while the page is open
        .onChange(of: app.shop.owned) { was, now in if !app.shop.busy, let b = now.contains(art) ? art : now.first(where: { !was.contains($0) }) ?? now.first { app.closeOffer(bought: b) } }
    }
    private func room(_ page: CGSize) -> CGFloat {
        let thumb: CGFloat = (min(380, page.width - 44) - 40) / 6
        let row: CGFloat = (thumb - 6) / 0.7 + 6
        let left: CGFloat = page.height - head - foot - row - 90
        return min(330, max(type.isAccessibilitySize ? 150 : 110, left))
    }
    private func height(_ value: Binding<CGFloat>) -> some View {
        GeometryReader { g in Color.clear.onAppear { value.wrappedValue = g.size.height }.onChange(of: g.size.height) { _, h in value.wrappedValue = h } }
    }
    private func buy(_ product: String) { let b = art; Task { if await app.shop.buy(product) { app.closeOffer(bought: b) } } }
    private func small(_ a: Artwork, _ l: Language) -> some View {
        Button { art = a.id } label: {
            // the family's own here too; its drawing is ready when the small picture is tapped
            ArtPicture(app.offerJob(a.id), sample: app.sample(a.id), longest: OfferPage.pixels, lane: .back, showsProgress: false, label: T.artworkLabel(a.name, l)) { if $0 { failed.insert(a.id) } else { failed.remove(a.id) } }.aspectRatio(0.7, contentMode: .fit).padding(3).overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(art == a.id ? Color.gold : .clear, lineWidth: 2) }.contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).disabled(app.shop.busy).accessibilityLabel(Text(T.artworkLabel(a.name, l))).accessibilityAddTraits(art == a.id ? .isSelected : []).accessibilityIdentifier("offer-\(a.id.rawValue)")
    }
}
