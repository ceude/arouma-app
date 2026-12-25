import Foundation

/// Why a file could not be used.
public enum FileProblem: Error, Equatable, Sendable {
    case damaged, newerVersion, tooBig, unknownKind, empty, oldExcel, locked, notFound, cannotWrite
    public func text(_ l: Language) -> String {
        switch self {
        case .damaged: return Text3(ar: "الملف تالف أو ناقص، فلم نستطع قراءته.", tr: "Dosya bozuk ya da eksik, okunamadı.", en: "The file is damaged or incomplete, so it could not be read.")[l]
        case .newerVersion: return Text3(ar: "حُفظ هذا الملف بإصدار أحدث من التطبيق. حدّث التطبيق ثم افتحه.", tr: "Bu dosya uygulamanın daha yeni bir sürümüyle kaydedilmiş. Uygulamayı güncelleyip yeniden açın.", en: "This file was saved with a newer version of the app. Update the app, then open it.")[l]
        case .tooBig: return Text3(ar: "الملف أكبر مما يستطيع التطبيق قراءته.", tr: "Dosya, uygulamanın okuyabileceğinden büyük.", en: "The file is larger than the app can read.")[l]
        case .unknownKind: return Text3(ar: "لا نعرف هذا النوع من الملفات. نقرأ Excel ‏(xlsx) وCSV والنص (txt) ونسخ أرومة. إن كان ملف Word أو PDF فافتحه وانسخ الأسماء، ثم اختر «لصق قائمة».",
                                         tr: "Bu dosya türünü tanımıyoruz. Excel (xlsx), CSV, metin (txt) ve Arouma yedekleri okunur. Word ya da PDF ise dosyayı açıp isimleri kopyalayın, sonra “Liste yapıştır”ı seçin.",
                                         en: "We do not know this kind of file. Excel (xlsx), CSV, text (txt) and Arouma copies can be read. If it is Word or PDF, open it, copy the names and choose “Paste a list”.")[l]
        case .empty: return Text3(ar: "لم نجد أسماء في هذا الملف.", tr: "Bu dosyada isim bulamadık.", en: "We found no names in this file.")[l]
        case .oldExcel: return Text3(ar: "هذا ملف Excel قديم (xls). افتحه واحفظه بصيغة xlsx، ثم أعد المحاولة.", tr: "Bu eski bir Excel dosyası (xls). Açıp xlsx olarak kaydedin, sonra yeniden deneyin.", en: "This is an old Excel file (xls). Open it, save it as xlsx, then try again.")[l]
        case .locked: return Text3(ar: "الملف محمي بكلمة مرور. احفظ نسخة بلا كلمة مرور ثم أعد المحاولة.", tr: "Dosya parola korumalı. Parolasız bir kopya kaydedip yeniden deneyin.", en: "The file is protected by a password. Save a copy without one, then try again.")[l]
        case .notFound: return Text3(ar: "لم نجد هذه الشجرة في جوالك.", tr: "Bu ağaç telefonunuzda bulunamadı.", en: "This tree was not found on your phone.")[l]
        case .cannotWrite: return Text3(ar: "تعذّر الحفظ. تأكد من وجود مساحة في جوالك.", tr: "Kaydedilemedi. Telefonunuzda yer olduğundan emin olun.", en: "Saving failed. Make sure there is room on your phone.")[l]
        }
    }
}

/// Lifts an older stored form step by step to the current one. The step for version n changes the raw JSON of version n into that of version n + 1.
enum Migration {
    typealias Step = @Sendable (inout [String: Any]) -> Void
    static let steps: [Int: Step] = [:]

    static func raise(_ o: inout [String: Any], to target: Int, steps: [Int: Step] = Migration.steps) throws {
        var v = (o["version"] as? NSNumber)?.intValue ?? 1
        guard v <= target else { throw FileProblem.newerVersion }
        while v < target { guard let s = steps[v] else { throw FileProblem.damaged }; s(&o); v += 1; o["version"] = v }
    }
}

/// A family or a branch as a file or as text (JSON in both cases).
public enum FamilyFile {
    /// Ending of every file the app shares.
    public static let fileExtension = "arouma"
    public static let maxBytes = 64 << 20
    static let familyKind = "arouma.family", branchKind = "arouma.branch"

    /// What was inside an .arouma file.
    public enum Content: Sendable { case family(Family), branch(BranchPackage) }

    static func encoder() -> JSONEncoder { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; e.dateEncodingStrategy = .iso8601; return e }
    static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    private struct Head: Decodable { let kind: String?; let version: Int?; struct Inner: Decodable { let version: Int? }; let family: Inner? }
    private struct Wrapped: Codable { let kind: String; let version: Int; let family: Family }

    /// The stored form of a family.
    static func data(_ f: Family) throws -> Data { try encoder().encode(f) }

    /// Reads the stored form, also of older versions.
    static func family(_ d: Data, steps: [Int: Migration.Step] = Migration.steps, target: Int = Family.currentVersion) throws -> Family {
        guard d.count <= maxBytes else { throw FileProblem.tooBig }
        guard let h = try? decoder().decode(Head.self, from: d) else { throw FileProblem.damaged }
        guard let v = h.version else { throw FileProblem.damaged }
        guard v <= target else { throw FileProblem.newerVersion }
        var data = d
        if v < target {
            guard var o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw FileProblem.damaged }
            try Migration.raise(&o, to: target, steps: steps)
            data = try JSONSerialization.data(withJSONObject: o)
        }
        do { return try decoder().decode(Family.self, from: data) } catch let p as FileProblem { throw p } catch { throw FileProblem.damaged }
    }

    /// The backup of a family: one file with everything, to be kept anywhere.
    public static func backup(_ f: Family) throws -> Data { try encoder().encode(Wrapped(kind: familyKind, version: 1, family: f)) }
    /// «شجرة آل وارف 1448-07-15.arouma»
    public static func backupName(_ f: Family, date: Date = Date(), zone: TimeZone = .current) -> String {
        let (h, g) = Hijri.both(date, in: zone), d = f.language == .ar ? h : g
        return safeName(f.title.isEmpty ? f.founder : f.title) + String(format: " %04d-%02d-%02d", d.year, d.month!, d.day!) + "." + fileExtension
    }
    /// A title without the characters that are not allowed in file names.
    static func safeName(_ s: String) -> String { let t = String(String.UnicodeScalarView(Letters.clean(s).unicodeScalars.map { "/\\:*?\"<>|".unicodeScalars.contains($0) ? "-" : $0 }).prefix(80)); return t.isEmpty ? "Arouma" : t }

    /// Opens any .arouma file: a backup, or the branch of a relative.
    public static func open(_ d: Data) throws -> Content {
        guard d.count <= maxBytes else { throw FileProblem.tooBig }
        guard let h = try? decoder().decode(Head.self, from: d) else { throw FileProblem.damaged }
        switch h.kind {
        case branchKind:
            guard (h.version ?? 1) <= BranchPackage.currentVersion else { throw FileProblem.newerVersion }
            do { return .branch(try decoder().decode(BranchPackage.self, from: d)) } catch let p as FileProblem { throw p } catch { throw FileProblem.damaged }
        case familyKind, nil:
            if h.kind == nil && h.family == nil { return .family(try family(d)) }       // the bare stored form
            guard (h.version ?? 1) <= 1, (h.family?.version ?? 1) <= Family.currentVersion else { throw FileProblem.newerVersion }
            guard h.family != nil, let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let inner = o["family"], let raw = try? JSONSerialization.data(withJSONObject: inner) else { throw FileProblem.damaged }
            return .family(try family(raw))
        default: throw FileProblem.unknownKind
        }
    }
}
