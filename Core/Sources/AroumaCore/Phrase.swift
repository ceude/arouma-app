import Foundation

public enum PhraseKind: String, Codable, CaseIterable, Sendable {
    case dua, hadith, verse, poem, none
    public var title: Text3 {
        switch self {
        case .dua: return Text3(ar: "دعاء", tr: "Dua", en: "Prayer")
        case .hadith: return Text3(ar: "حديث", tr: "Hadis", en: "Hadith")
        case .verse: return Text3(ar: "آية", tr: "Ayet", en: "Quran verse")
        case .poem: return Text3(ar: "شعر", tr: "Şiir", en: "Poem")
        case .none: return Text3(ar: "بلا عبارة", tr: "Yazısız", en: "No text")
        }
    }
}

/// A ready text for the artwork. Always printed in Arabic; `meaning` is shown in the app only (empty in Arabic).
public struct PhraseText: Identifiable, Hashable, Sendable {
    public let id: String
    public let kind: PhraseKind
    public let arabic: String
    public let source: String
    public let meaning: Text3
}

/// The text the family chose to stand beside the tree.
public struct Phrase: Codable, Hashable, Sendable {
    public var kind: PhraseKind
    /// Id of the chosen `PhraseText` (dua, hadith, verse).
    public var id: String?
    /// The two halves of the family's own line of poetry and its poet.
    public var first: String, second: String, poet: String
    public init(kind: PhraseKind, id: String? = nil, first: String = "", second: String = "", poet: String = "") { self.kind = kind; self.id = id; self.first = first; self.second = second; self.poet = poet }

    public static let standard = Phrase(kind: .dua, id: PhraseTexts.duas[0].id)
    public static func choices(_ k: PhraseKind) -> [PhraseText] { switch k { case .dua: return PhraseTexts.duas; case .hadith: return PhraseTexts.hadiths; case .verse: return PhraseTexts.verses; default: return [] } }
    /// The ready text, if one is chosen. An unknown id (from a newer version) falls back to the first text of its kind.
    public var text: PhraseText? { let c = Phrase.choices(kind); return c.first { $0.id == id } ?? c.first }
    /// Both halves of the poem in one line, as the engine expects them.
    static func poemLine(_ a: String, _ b: String) -> String { let x = Letters.clean(a), y = Letters.clean(b); return x.isEmpty ? y : y.isEmpty ? x : x + " * " + y }

    enum CodingKeys: String, CodingKey { case kind, id, first, second, poet }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(kind: (try? c.decodeIfPresent(PhraseKind.self, forKey: .kind)) ?? .dua, id: try c.decodeIfPresent(String.self, forKey: .id), first: try c.decodeIfPresent(String.self, forKey: .first) ?? "", second: try c.decodeIfPresent(String.self, forKey: .second) ?? "", poet: try c.decodeIfPresent(String.self, forKey: .poet) ?? "")
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self); try c.encode(kind, forKey: .kind); try c.encodeIfPresent(id, forKey: .id)
        if !first.isEmpty { try c.encode(first, forKey: .first) }; if !second.isEmpty { try c.encode(second, forKey: .second) }; if !poet.isEmpty { try c.encode(poet, forKey: .poet) }
    }
}
