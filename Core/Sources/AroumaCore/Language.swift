import Foundation

/// Language of the app, and of the lines that are printed on an artwork.
public enum Language: String, Codable, CaseIterable, Sendable { case ar, tr, en }

/// Letters of the names on the artworks (same words as the engine).
public enum Script: String, Codable, CaseIterable, Sendable { case arab, latn }

/// Digits: the app shows 1 2 3, the artworks show ١ ٢ ٣ in Arabic lines.
public enum Digits: Sendable {
    case western, arabic

    public func string(_ n: Int) -> String {
        switch self {
        case .western: return String(n)
        case .arabic: return String(String(n).map { c in c.wholeNumberValue.map { Character(Unicode.Scalar(0x0660 + UInt32($0))!) } ?? c })
        }
    }
}

/// One text in the three languages of the app.
public struct Text3: Sendable, Hashable, Codable {
    public let ar, tr, en: String
    public init(ar: String, tr: String, en: String) { self.ar = ar; self.tr = tr; self.en = en }
    public subscript(_ l: Language) -> String { switch l { case .ar: return ar; case .tr: return tr; case .en: return en } }
}
