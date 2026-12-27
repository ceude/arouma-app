import AroumaCore
import SwiftUI

/// The six artworks with the family's name, once after the name was typed and once when the tree has filled. Always free to be left.
struct OfferPage: View {
    static let pixels = 760
    let offer: Offer
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var type
    @State private var art = ArtID.mahtut
    /// Artworks that cannot hold a family of this size; they are not sold alone.
    @State private var failed: Set<ArtID> = []
    private let pale = Color(hex: 0xE9E6DA)
    var body: some View {
        let l = app.language, f = app.present, shop = app.shop, a = Artwork.of(art), own = f.count >= Offer.enough
        GeometryReader { s in
            // the picture gives way on a small phone, so that the prices are seen without scrolling
            let tall = min(330, max(150, s.size.height - (l == .ar ? 490 : 500)))
            Page(ground: .forest, spacing: 12, side: 22, bottom: 6) { EmptyView() } content: {
                VStack(spacing: 2) {
                    Heading(offer == .name ? T.offerTitle(f.title, l) : T.offerGrown(f.count, l), l == .ar ? 30 : 27, color: .gold, side: .middle)
                    Para((own ? T.offerGrownText : T.offerText)[l], 15, color: pale, side: .middle)
                }
                .padding(.top, 14)
                ArtPicture(app.offerJob(art), longest: OfferPage.pixels, label: T.artworkLabel(a.name, l)) { if $0 { failed.insert(art) } else { failed.remove(art) } }.id(art)
                    .frame(width: tall * 0.7, height: tall).padding(7).background(Color.wood).shadow(color: .black.opacity(0.55), radius: 16, y: 14).frame(maxWidth: .infinity).padding(.vertical, 4)
                HStack(spacing: 8) { ForEach(Artwork.all) { small($0, l) } }.frame(maxWidth: 380).frame(maxWidth: .infinity)
            } foot: {
                VStack(spacing: 8) {
                    Para(Shop.digitalOnly[l], 13.5, color: .light, side: .middle)
                    if let m = shop.message { Para(m[l], 15, color: .gold, weight: .bold, side: .middle) }
                    if let p = shop.allPrice { BigButton(T.allSix(p, l), .gold, size: 18, busy: shop.busy) { buy(Shop.allProduct) }.accessibilityIdentifier("offer-all") }
                    if let p = shop.price(art) { BigButton(T.offerOne(p, l), .outline, size: 16, height: 48, color: .gold, enabled: !failed.contains(art) && !shop.busy) { buy(Shop.product(art)) }.accessibilityIdentifier("offer-one") }
                    BigButton((offer == .name ? T.offerLater : T.offerNotNow)[l], .plain, size: 16.5, height: 46, color: .light) { app.closeOffer() }.accessibilityIdentifier("offer-later")
                    Beside {
                        Text(T.buyOnce[l]).plex(13.5).foregroundStyle(Color(hex: 0xC9D2CA)); Spacer(minLength: 4)
                        Button { Task { await shop.restore(); if let b = shop.owned.first { app.closeOffer(bought: b) } } } label: { Text(T.restoreShort[l]).plex(13.5).underline().foregroundStyle(Color(hex: 0xC9D2CA)).frame(minHeight: 44) }.disabled(shop.busy).accessibilityIdentifier("restore")
                    }
                }
            }
        }
        .background(Color.forest.ignoresSafeArea()).onDisappear { shop.message = nil }
        // a purchase that was approved elsewhere arrives while the page is open
        .onChange(of: shop.owned) { _, now in if !shop.busy, let b = now.contains(art) ? art : now.first { app.closeOffer(bought: b) } }
    }
    private func buy(_ product: String) { let b = art; Task { if await app.shop.buy(product) { app.closeOffer(bought: b) } } }
    private func small(_ a: Artwork, _ l: Language) -> some View {
        Button { art = a.id } label: {
            Image(app.sample(a.id)).resizable().aspectRatio(0.7, contentMode: .fit).padding(3).overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(art == a.id ? Color.gold : .clear, lineWidth: 2) }.contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).disabled(app.shop.busy).accessibilityLabel(Text(T.artworkLabel(a.name, l))).accessibilityAddTraits(art == a.id ? .isSelected : []).accessibilityIdentifier("offer-\(a.id.rawValue)")
    }
}
