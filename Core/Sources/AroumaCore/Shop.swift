import Foundation

/// What can be bought, and what a purchase allows. The store itself (prices, receipts) is asked by the app; this part only knows the rules.
///
/// One purchase belongs to an artwork, not to a file: every later export of the same artwork, after corrections or with new names, is free.
public enum Shop {
    static let prefix = "arouma.art."
    /// One non-consumable product per artwork.
    public static func product(_ a: ArtID) -> String { prefix + a.rawValue }
    /// All six together.
    public static let allProduct = prefix + "all"
    public static let products = ArtID.allCases.map(product) + [allProduct]
    public static func art(of product: String) -> ArtID? { product.hasPrefix(prefix) ? ArtID(rawValue: String(product.dropFirst(prefix.count))) : nil }

    /// May this artwork be exported without a watermark? `purchased`: product ids the store reports as owned.
    public static func owns(_ a: ArtID, purchased: Set<String>) -> Bool { purchased.contains(allProduct) || purchased.contains(product(a)) }
    public static func owned(purchased: Set<String>) -> [ArtID] { Artwork.all.map(\.id).filter { owns($0, purchased: purchased) } }
    /// The bundle is offered as long as it still brings something new.
    public static func offersAll(purchased: Set<String>) -> Bool { !purchased.contains(allProduct) && ArtID.allCases.contains { !owns($0, purchased: purchased) } }

    public enum Export: Hashable, Sendable {
        /// Print file, small sizes, picture for messages, wallpaper; for both copies.
        case full
        /// A small picture with a watermark for the elders of the family. Always free.
        case preview
    }
    public static func export(_ a: ArtID, purchased: Set<String>) -> Export { owns(a, purchased: purchased) ? .full : .preview }

    /// Prices at launch for the settings of the store. The app shows what the store reports, never these numbers.
    public static let launchPrices: [(market: String, currency: String, one: Decimal, all: Decimal)] = [
        ("SA", "SAR", Decimal(string: "74.99")!, Decimal(string: "149.99")!), ("AE", "AED", Decimal(string: "74.99")!, Decimal(string: "149.99")!),
        ("TR", "TRY", Decimal(string: "799.99")!, Decimal(string: "1599.99")!), ("US", "USD", Decimal(string: "19.99")!, Decimal(string: "39.99")!)]

    /// Name and description of a product for the store.
    public static func storeText(_ product: String, _ l: Language) -> (name: String, about: String)? {
        if product == allProduct { return (Text3(ar: "اللوحات الست كلها", tr: "Altı tablonun hepsi", en: "All six artworks")[l], Text3(ar: "الملفات الرقمية للوحات الست، باسم عائلتك.", tr: "Altı tablonun dijital baskı dosyaları.", en: "The digital print files of all six artworks.")[l]) }
        return art(of: product).map { a in let w = Artwork.of(a).name; return (Text3(ar: "لوحة \(w.ar)", tr: a == .mahtut ? "Tezhipli tablo" : "\(w.tr) tablosu", en: "\(w.en) artwork")[l], Text3(ar: "ملف رقمي للطباعة، مهما كثرت الأسماء.", tr: "Baskı için dijital dosya, isim sınırı yok.", en: "A digital print file, any number of names.")[l]) }
    }
    /// «دفعة واحدة، مهما كثرت الأسماء»
    public static let promise = Text3(ar: "دفعة واحدة، مهما كثرت الأسماء", tr: "Tek ödeme, isim sınırı yok", en: "One payment, any number of names")
    public static let freeAgain = Text3(ar: "صحّح اسمًا وأصدر الملف من جديد: مجانًا، في أي وقت", tr: "İsim düzelt, dosyayı yenile: ücretsiz, istediğiniz zaman", en: "Correct a name and make the file again: free, at any time")
    public static let digitalOnly = Text3(ar: "هذا ملف رقمي، ولا نرسل لوحةً مطبوعة. يمكنكم طباعة الملف لدى أي مطبعة.", tr: "Bu dijital dosyadır, basılı tablo gönderilmez. Dosyayı baskı yapılan yerlerde bastırabilirsiniz.", en: "This is a digital file; no printed picture is sent. Any print shop can print it.")

    /// Has the family changed since the file was made? Then the page offers to make it again.
    public static func isOutdated(fileOf request: String, now: ArtRequest) -> Bool { request != now.placementKey }
}
