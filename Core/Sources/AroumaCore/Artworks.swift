import Foundation

public enum ArtID: String, Codable, CaseIterable, Sendable, Identifiable {
    case mahtut, najd, sadu, layl, shamsa, nakhla
    public var id: String { rawValue }
}

/// One element of an artwork that can be switched off. Names of people are never an ornament.
public struct Ornament: Identifiable, Hashable, Sendable {
    /// Id kept with the family.
    public let id: String
    public let title: Text3
    /// Word the engine knows for it.
    let engine: String
    init(_ id: String, _ t: Text3, engine: String? = nil) { self.id = id; title = t; self.engine = engine ?? id }
}

/// Quick choice above the list of ornaments: everything outside `on` is switched off.
public struct OrnamentPreset: Identifiable, Hashable, Sendable {
    public let id: String, title: Text3, on: Set<String>
}

/// One of the six artworks.
public struct Artwork: Identifiable, Hashable, Sendable {
    /// How the names of those who passed away are marked.
    public enum LateMark: String, Sendable { case gold, ivory, white, thread }
    public let id: ArtID
    public let name: Text3
    public let about: Text3
    public let late: LateMark
    public let ornaments: [Ornament]
    public let presets: [OrnamentPreset]
    /// Trimmed size of the original sheet in millimetres.
    public let width = 700.0, height = 1000.0
    /// From this many names on, one sheet gets too crowded; offer a sheet per branch.
    public static let comfortableNames = 600

    /// «الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله»
    public var lateLine: Text3 { Artwork.lateLine(late) }
    public static func lateLine(_ m: LateMark) -> Text3 {
        switch m {
        case .gold: return Text3(ar: "الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله", tr: "Altın zeminli isimler, rahmete kavuşanlarımızdır", en: "Names on gold are those who have passed into God’s mercy")
        case .ivory: return Text3(ar: "الأسماء على خلفية عاجية لمن انتقل إلى رحمة الله", tr: "Fildişi zeminli isimler, rahmete kavuşanlarımızdır", en: "Names on ivory are those who have passed into God’s mercy")
        case .white: return Text3(ar: "الأسماء على خلفية بيضاء لمن انتقل إلى رحمة الله", tr: "Beyaz zeminli isimler, rahmete kavuşanlarımızdır", en: "Names on white are those who have passed into God’s mercy")
        case .thread: return Text3(ar: "الأسماء بالخيط الذهبي لمن انتقل إلى رحمة الله", tr: "Altın iplikle yazılanlar, rahmete kavuşanlarımızdır", en: "Names in gold thread are those who have passed into God’s mercy")
        }
    }
    /// How to read the palm. The engine leaves it out where no frond carries a father and his children.
    public static let palmGuide = Text3(ar: "الأسماء المؤطّرة على سعفة واحدة إخوة، وسعفتهم تخرج من اسم والدهم، والأوراق التي تلي كل اسم أولاد صاحبه",
                                        tr: "Aynı daldaki çerçeveli isimler kardeştir; dalları babalarının isminden çıkar. Her ismin ardından gelen yapraklar onun çocuklarıdır.",
                                        en: "Framed names on one frond are brothers and sisters, and their frond grows from their father’s name. The leaves that follow each name are that person’s children.")
    /// The same for a family in which a daughter has children who are fathers or mothers themselves.
    public static let palmGuideMothers = Text3(ar: "الأسماء المؤطّرة على سعفة واحدة إخوة، وسعفتهم تخرج من اسم والدهم أو والدتهم، والأوراق التي تلي كل اسم أولاد صاحبه",
                                        tr: "Aynı daldaki çerçeveli isimler kardeştir; dalları babalarının ya da annelerinin isminden çıkar. Her ismin ardından gelen yapraklar onun çocuklarıdır.",
                                        en: "Framed names on one frond are brothers and sisters, and their frond grows from their father’s or mother’s name. The leaves that follow each name are that person’s children.")

    public static func of(_ id: ArtID) -> Artwork { all.first { $0.id == id }! }
    /// In the order of the collection.
    public static let all: [Artwork] = {
        let dua = Ornament("dua", Text3(ar: "الدعاء", tr: "Dua", en: "Prayer")), count = Ornament("count", Text3(ar: "التاريخ والعدد", tr: "Tarih ve sayı", en: "Date and number")), late = Ornament("late", Text3(ar: "لون الراحلين", tr: "Vefat rengi", en: "Colour of the departed"))
        let foot = [dua, count, late]
        let twigs = Ornament("twigs", Text3(ar: "أوراق الزينة", tr: "Süs yaprakları", en: "Ornamental leaves")), roots = Ornament("roots", Text3(ar: "الجذور", tr: "Kökler", en: "Roots"))
        let full = Text3(ar: "كاملة", tr: "Tam", en: "Full"), calm = Text3(ar: "هادئة", tr: "Sade", en: "Calm"), bare = Text3(ar: "الشجرة وحدها", tr: "Yalnız ağaç", en: "Tree only")
        func art(_ id: ArtID, _ name: Text3, _ about: Text3, _ mark: LateMark, _ own: [Ornament], calm c: Set<String>, bare b: Set<String>, bareTitle: Text3? = nil) -> Artwork {
            let o = own + foot
            return Artwork(id: id, name: name, about: about, late: mark, ornaments: o, presets: [OrnamentPreset(id: "full", title: full, on: Set(o.map(\.id))), OrnamentPreset(id: "calm", title: calm, on: c), OrnamentPreset(id: "bare", title: bareTitle ?? bare, on: b)])
        }
        return [
            art(.mahtut, Text3(ar: "المذهّبة", tr: "Tezhipli", en: "Illuminated"),
                Text3(ar: "من فنّ تذهيب المخطوطات: إطار من نباتٍ ملتف، وأوراق ذهبية لمن رحل.", tr: "Eski el yazmalarının tezhibinden: kıvrık dallı çerçeve, vefat edenler için altın yapraklar.", en: "From the art of illuminated manuscripts: a frame of winding vines, and gold leaves for those who have passed away."), .gold,
                [Ornament("frame", Text3(ar: "الإطار المزخرف", tr: "Süslü çerçeve", en: "Ornate frame")), Ornament("panel", Text3(ar: "خلفية الاسم", tr: "İsim zemini", en: "Title panel")), Ornament("halo", Text3(ar: "الدائرة الذهبية", tr: "Altın halka", en: "Gold circle")), twigs, roots],
                calm: ["frame", "roots", "dua", "late"], bare: ["roots", "late"]),
            art(.najd, Text3(ar: "باب نجد", tr: "Necid Kapısı", en: "Najd Gate"),
                Text3(ar: "من أبواب نجد القديمة: شجرة من جصّ على جدار طيني، ولوحات بيضاء لمن رحل.", tr: "Eski Necid kapılarından: kerpiç duvarda alçıdan bir ağaç, vefat edenler için beyaz levhalar.", en: "From the old doors of Najd: a tree of gypsum on a clay wall, and white panels for those who have passed away."), .white,
                [Ornament("parapet", Text3(ar: "الشُّرفات", tr: "Mazgallar", en: "Battlements")), Ornament("bands", Text3(ar: "شريط الاسم", tr: "İsim kuşağı", en: "Bands beside the title")), Ornament("jambs", Text3(ar: "عمودا الباب", tr: "Kapı pervazı", en: "Door jambs")), Ornament("frieze", Text3(ar: "زخرفة الباب", tr: "Kapı süslemesi", en: "Door frieze")), twigs],
                calm: ["parapet", "jambs", "dua", "late"], bare: ["late"]),
            art(.sadu, Text3(ar: "السدو", tr: "Sadu", en: "Sadu"),
                Text3(ar: "من نسيج السدو: شجرة منسوجة خيطًا خيطًا، وخيط ذهبي لمن رحل.", tr: "Çöl dokuması sadudan: iplik iplik dokunmuş bir ağaç, vefat edenler için altın iplik.", en: "From Sadu weaving: a tree woven thread by thread, and gold thread for those who have passed away."), .thread,
                [Ornament("bands", Text3(ar: "أشرطة النسيج", tr: "Dokuma şeritleri", en: "Woven bands")), Ornament("motifs", Text3(ar: "نقوش السدو", tr: "Sadu motifleri", en: "Sadu motifs")), Ornament("tassels", Text3(ar: "الشراشيب", tr: "Püsküller", en: "Tassels"))],
                calm: ["bands", "dua", "late"], bare: ["late"]),
            art(.layl, Text3(ar: "الزمرّد", tr: "Zümrüt", en: "Emerald"),
                Text3(ar: "ذهبٌ على أخضر داكن تحت قوسٍ واحد، وأوراق عاجية لمن رحل.", tr: "Tek bir kemerin altında, koyu yeşil üzerine altın. Vefat edenler için fildişi yapraklar.", en: "Gold on deep green beneath a single arch, and ivory leaves for those who have passed away."), .ivory,
                [Ornament("arch", Text3(ar: "القوس", tr: "Kemer", en: "Arch")), Ornament("vine", Text3(ar: "زخرفة القوس", tr: "Kemer süslemesi", en: "Vines of the arch")), Ornament("rules", Text3(ar: "الخطوط الذهبية", tr: "Altın çizgiler", en: "Gold lines")), twigs, roots],
                calm: ["arch", "roots", "dua", "late"], bare: ["roots", "late"]),
            art(.shamsa, Text3(ar: "الشمسة", tr: "Şemse", en: "Shamsa"),
                Text3(ar: "الجدّ في القلب، والأجيال حوله حلقةً بعد حلقة، وذهبٌ لمن رحل.", tr: "Dede ortada, kuşaklar çevresinde halka halka. Vefat edenler altın üzerinde.", en: "The forefather at the heart, the generations around him ring by ring, and gold for those who have passed away."), .gold,
                [Ornament("frame", Text3(ar: "الإطار", tr: "Çerçeve", en: "Frame")), Ornament("panel", Text3(ar: "خلفية الاسم", tr: "İsim zemini", en: "Title panel")), Ornament("scroll", Text3(ar: "أغصان الزينة", tr: "Süs dalları", en: "Ornamental branches")), Ornament("braid", Text3(ar: "الجديلة", tr: "Örgü halka", en: "Plaited ring"))],
                calm: ["frame", "braid", "dua", "late"], bare: ["late"]),
            art(.nakhla, Text3(ar: "الباسقة", tr: "Hurma", en: "Palm"),
                Text3(ar: "نخلة باسقة، تحمل كل سعفةٍ منها أبًا وأبناءه، وذهبٌ لمن رحل.", tr: "Her dalı bir babayı ve çocuklarını taşıyan ulu bir hurma. Vefat edenler altın üzerinde.", en: "A tall date palm: each frond carries a father and his children, with gold for those who have passed away."), .gold,
                [Ornament("frame", Text3(ar: "الإطار", tr: "Çerçeve", en: "Frame")), Ornament("word", Text3(ar: "كلمة «مشجّرة»", tr: "“Şecere” yazısı", en: "The word “Family tree”")), Ornament("bayt", Text3(ar: "بيت الشعر", tr: "Beyit", en: "Line of poetry"), engine: "verse"), Ornament("dates", Text3(ar: "عذوق التمر", tr: "Hurma salkımı", en: "Date clusters")), Ornament("dunes", Text3(ar: "الكثبان", tr: "Kumullar", en: "Dunes")), Ornament("guide", Text3(ar: "دليل القراءة", tr: "Okuma rehberi", en: "Reading guide"))],
                calm: ["frame", "dates", "dua", "late", "guide"], bare: ["dates", "late"], bareTitle: Text3(ar: "النخلة وحدها", tr: "Yalnız hurma", en: "Palm only")),
        ]
    }()
}
