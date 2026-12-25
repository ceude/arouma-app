import Foundation

/// A size the picture can be printed in.
public struct Paper: Identifiable, Hashable, Sendable {
    public let id: String
    /// Millimetres.
    public let width: Double, height: Double
    /// «للمجلس»
    public let place: Text3
    public static let a4 = Paper(id: "a4", width: 210, height: 297, place: Text3(ar: "للتجربة", tr: "Deneme", en: "To try"))
    public static let a3 = Paper(id: "a3", width: 297, height: 420, place: Text3(ar: "للمكتب", tr: "Masaya", en: "For a desk"))
    public static let salon = Paper(id: "50x70", width: 500, height: 700, place: Text3(ar: "للصالة", tr: "Salon", en: "Living room"))
    public static let majlis = Paper(id: "70x100", width: 700, height: 1000, place: Text3(ar: "للمجلس", tr: "Baş köşe", en: "For the majlis"))
    public static let large = Paper(id: "100x140", width: 1000, height: 1400, place: Text3(ar: "لمجلسٍ كبير", tr: "Büyük salon", en: "For a large majlis"))
    /// «جدارية»: at least twice the size of the sheet; the real size is measured on the wall.
    public static let wall = Paper(id: "wall", width: 1400, height: 2000, place: Text3(ar: "بعرض الجدار", tr: "Boydan boya", en: "Across the wall"))
    public static let all = [a4, a3, salon, majlis, large, wall]
    public static func of(_ id: String?) -> Paper { all.first { $0.id == id } ?? majlis }

    /// «A3», «50 × 70», «جدارية»
    public func title(_ l: Language) -> String { id == "wall" ? Text3(ar: "جدارية", tr: "Duvar", en: "Wall")[l] : id.count == 2 ? id.uppercased() : "\(Int(width / 10)) × \(Int(height / 10))" }
}

/// Can the names be read on paper? Measured on the placement the engine made for this family.
public struct PrintCheck: Sendable {
    public enum Verdict: Sendable { case good, near, tooSmall }
    /// Height of the smallest and of a usual name on the original sheet of 70 × 100 cm, in millimetres, as the eye sees it (without the space above and below the letters).
    public let smallest: Double, usual: Double
    /// Person with the smallest name (number of the engine).
    public let smallestID: Int?

    /// Part of the type size that is filled by the body of the letters.
    static func body(_ art: ArtID, _ s: Script) -> Double { art == .sadu ? 1 : s == .arab ? 0.57 : 0.62 }

    /// - Parameters:
    ///   - layout: result of `ar_layout_json`
    ///   - names: result of `ar_names_json`; needed for the woven artwork, which has no type size
    public init(layout: String, names: String? = nil, art: ArtID, script: Script) throws {
        var sizes: [(Double, Int)] = []; let b = PrintCheck.body(art, script)
        if let o = try? JSONSerialization.jsonObject(with: Data(layout.utf8)) as? [String: Any], let p = o["people"] as? [[String: Any]] {
            for x in p where (x["kind"] as? String) != "none" { if let e = PrintCheck.number(x["em"]) ?? PrintCheck.number(x["mem"]), e > 0 { sizes.append((e * b, (x["id"] as? NSNumber)?.intValue ?? -1)) } }
        }
        if sizes.isEmpty, let n = names, let a = try? JSONSerialization.jsonObject(with: Data(n.utf8)) as? [[String: Any]] {
            // boxes around the names: the shorter side holds the letters with some room above and below
            for x in a { if let w = PrintCheck.number(x["w"]), let h = PrintCheck.number(x["h"]), min(w, h) > 0 { sizes.append((min(w, h) * (art == .sadu ? 0.72 : 0.42), (x["id"] as? NSNumber)?.intValue ?? -1)) } }
        }
        guard !sizes.isEmpty else { throw FileProblem.damaged }
        sizes.sort { $0.0 < $1.0 }
        smallest = sizes[0].0; smallestID = sizes[0].1; usual = sizes[sizes.count / 2].0
    }
    /// From known sizes (previews, tests).
    public init(smallest: Double, usual: Double) { self.smallest = smallest; self.usual = usual; smallestID = nil }
    private static func number(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }

    /// How much larger than the original sheet the picture gets on this paper (nothing is cut off).
    public static func scale(_ p: Paper) -> Double { min(p.width / 700, p.height / 1000) }
    /// Smallest name on this paper in millimetres.
    public func letter(_ p: Paper) -> Double { smallest * PrintCheck.scale(p) }
    /// Metres from which the smallest name can still be read: three hundred times its height, in half metres.
    public func distance(_ p: Paper) -> Double { let d = letter(p) * 0.3; return d < 0.75 ? 0 : max(1, (d * 2).rounded() / 2) }
    public func verdict(_ p: Paper) -> Verdict { let h = letter(p); return h >= 2.8 ? .good : h >= 1.4 ? .near : .tooSmall }
    /// The smallest paper on which every name can be read from a metre.
    public var best: Paper { Paper.all.first { verdict($0) == .good && $0.width >= 500 } ?? .wall }

    /// «من متر ونصف», "bir buçuk metreden", "from one and a half metres"
    public static func distanceText(_ m: Double, _ l: Language) -> String {
        if m < 0.75 { return Text3(ar: "من قرب", tr: "yakından", en: "from close by")[l] }
        let whole = Int(m), half = m - Double(whole) >= 0.5
        switch l {
        case .ar:
            let w = whole == 1 ? (half ? "متر" : "مترٍ واحد") : whole == 2 ? "مترين" : whole <= 10 ? "\(["ثلاثة", "أربعة", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة", "عشرة"][whole - 3]) أمتار" : "\(whole) مترًا"
            return "من \(w)" + (half ? " ونصف" : "")
        case .tr: return Grammar.numberWord(whole, .tr) + (half ? " buçuk" : "") + " metreden"
        case .en: return "from \(Grammar.numberWord(whole, .en))" + (half ? " and a half" : "") + (whole == 1 && !half ? " metre" : " metres")
        }
    }
    /// «5», «3.5»
    static func millimetres(_ h: Double, _ l: Language) -> String { let v = h >= 4 ? h.rounded() : (h * 2).rounded() / 2; let s = v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v); return l == .tr ? s.replacingOccurrences(of: ".", with: ",") : s }

    /// «أصغر اسم نحو 5 ملم، ويُقرأ من متر ونصف.»
    public func line(_ p: Paper, _ l: Language) -> String {
        let h = PrintCheck.millimetres(letter(p), l), d = PrintCheck.distanceText(distance(p), l)
        return Text3(ar: "أصغر اسم نحو \(h) ملم، ويُقرأ \(d).", tr: "En küçük isim yaklaşık \(h) mm, \(d) okunur.", en: "The smallest name is about \(h) mm and can be read \(d).")[l]
    }
    /// Line below the choice of sizes on the page "Try it on your wall".
    public func advice(_ p: Paper, _ l: Language) -> String {
        let d = PrintCheck.distanceText(distance(p), l)
        if verdict(p) == .tooSmall {
            let b = best.id == "wall" ? best.title(l) : "\u{2066}" + best.title(l) + "\u{2069}"
            return Text3(ar: "الأسماء صغيرة على هذا المقاس. الأنسب \(b)\(best.id == "wall" ? "" : " سم") أو أكبر.", tr: "Bu ölçüde isimler küçük kalır. \(b)\(best.id == "wall" ? "" : " cm") ya da daha büyüğü daha iyi.", en: "The names get small at this size. \(b)\(best.id == "wall" ? "" : " cm") or larger is better.")[l]
        }
        let read = Text3(ar: "تُقرأ الأسماء \(d).", tr: "İsimler \(d) okunur.", en: "The names can be read \(d).")[l]
        if p == best, p.id != "wall" { return Text3(ar: "الأنسب لشجرتكم. ", tr: "Ağacınız için en uygunu. ", en: "The best size for your tree. ")[l] + read }
        let s: Text3
        switch p.id {
        case "a4": s = Text3(ar: "لتجربةٍ في البيت. ", tr: "Evde denemek için. ", en: "To try at home. ")
        case "a3": s = Text3(ar: "لمكتبٍ أو رفّ. ", tr: "Masa ya da raf için. ", en: "For a desk or a shelf. ")
        case "50x70": s = Text3(ar: "لغرفةٍ صغيرة. ", tr: "Küçük oda için. ", en: "For a small room. ")
        case "70x100": s = Text3(ar: "لصدر المجلس. ", tr: "Salonun baş köşesi için. ", en: "For the best wall of the room. ")
        case "100x140": s = Text3(ar: "لمجلسٍ واسع. ", tr: "Geniş bir salon için. ", en: "For a wide room. ")
        default: s = Text3(ar: "لجدارٍ كامل. ", tr: "Bütün duvar için. ", en: "For a whole wall. ")
        }
        return s[l] + read
    }
    /// Larger picture suggested for many names; nil when the usual 70 × 100 is enough.
    public func largerAdvice(_ l: Language) -> String? {
        guard letter(.majlis) < 4 else { return nil }
        return Text3(ar: "شجرتكم كبيرة: مقاس \u{2066}70 × 100\u{2069} سم جيد، ومقاس \u{2066}100 × 140\u{2069} سم أفضل.", tr: "Ağacınız büyük: 70 × 100 cm iyi, 100 × 140 cm daha iyi.", en: "Your tree is large: 70 × 100 cm is good, 100 × 140 cm is better.")[l]
    }
}

/// The message that goes to the print shop together with the file.
public struct PrintOrder: Hashable, Sendable {
    public enum Material: String, CaseIterable, Sendable { case canvas, paper
        public var title: Text3 { self == .canvas ? Text3(ar: "كانفس مطفي", tr: "mat kanvas", en: "matte canvas") : Text3(ar: "ورق فاين آرت مطفي", tr: "mat fine art kâğıt", en: "matte fine art paper") }
    }
    public enum Frame: String, CaseIterable, Sendable { case walnut, black, gold, none
        public var title: Text3 {
            switch self {
            case .walnut: return Text3(ar: "إطار خشب بلون الجوز", tr: "ceviz renkli ahşap çerçeve", en: "walnut-coloured wooden frame")
            case .black: return Text3(ar: "إطار خشب أسود", tr: "siyah ahşap çerçeve", en: "black wooden frame")
            case .gold: return Text3(ar: "إطار ذهبي", tr: "altın renkli çerçeve", en: "gold-coloured frame")
            case .none: return Text3(ar: "بلا إطار", tr: "çerçevesiz", en: "no frame")
            }
        }
    }
    public var paper: Paper, material: Material, frame: Frame, copies: Int
    /// Width and height of a wall in centimetres, for the wall painting.
    public var wallSize: (width: Int, height: Int)?
    public init(paper: Paper = .majlis, material: Material = .canvas, frame: Frame = .walnut, copies: Int = 1, wallSize: (width: Int, height: Int)? = nil) { self.paper = paper; self.material = material; self.frame = frame; self.copies = max(1, copies); self.wallSize = wallSize }
    public static func == (a: PrintOrder, b: PrintOrder) -> Bool { a.paper == b.paper && a.material == b.material && a.frame == b.frame && a.copies == b.copies && a.wallSize?.width == b.wallSize?.width && a.wallSize?.height == b.wallSize?.height }
    public func hash(into h: inout Hasher) { h.combine(paper); h.combine(material); h.combine(frame); h.combine(copies) }

    /// The language is that of the print shop, which need not be the one of the app.
    public func message(_ l: Language) -> String {
        let w = wallSize?.width ?? Int((paper.width / 10).rounded()), h = wallSize?.height ?? Int((paper.height / 10).rounded()), small = paper.width < 400
        switch l {
        case .ar:
            let n = copies == 1 ? "نسخة واحدة" : copies == 2 ? "نسختين" : copies <= 10 ? "\(copies) نسخ" : "\(copies) نسخة"
            let size = small ? "مقاس \(paper.title(.ar))" : "عرض \(w) سم وارتفاع \(h) سم"
            return "السلام عليكم، أرغب في طباعة الملف المرفق على \(material.title.ar)، \(size)، \(n) دون قص، " + (frame == .none ? "بلا إطار" : "مع \(frame.title.ar)") + ". كم السعر؟ ومتى يكون جاهزًا؟"
        case .tr:
            let on = material == .canvas ? "mat kanvasa" : "mat fine art kâğıda", size = small ? "\(paper.title(.tr)) boyutunda" : "eni \(w) cm, boyu \(h) cm"
            return "Merhaba, ekteki dosyayı \(on), \(size), \(copies == 1 ? "bir" : String(copies)) adet, kırpmadan, " + (frame == .none ? "çerçevesiz" : "\(frame.title.tr)yle") + " bastırmak istiyorum. Fiyatı nedir, ne zaman hazır olur?"
        case .en:
            let size = small ? "size \(paper.title(.en))" : "\(w) cm wide and \(h) cm high"
            return "Hello, I would like to have the attached file printed on \(material.title.en), \(size), \(copies == 1 ? "one copy" : "\(copies) copies"), without cropping, " + (frame == .none ? "without a frame" : "with a \(frame.title.en)") + ". What does it cost, and when can it be ready?"
        }
    }
}
