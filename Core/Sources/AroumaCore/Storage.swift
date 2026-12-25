import Foundation

/// Keeps every family in a folder of its own.
///
///     <folder>/<id>/family.json      the family
///     <folder>/<id>/before.json      the state before the last save
///     <folder>/<id>/days/…           one copy per day of use, the newest ten
///     <folder>/<id>/damaged/…        files that could not be read; they are kept, never deleted
///     <folder>/<id>/layouts/…        placements made by the engine (can be made again at any time)
///
/// Every file is written completely under another name first and then takes the place of the old one, so a sudden end never leaves half a file.
/// Use one store from one task or actor at a time.
public struct FamilyStore: Sendable {
    public let folder: URL
    public init(folder: URL) { self.folder = folder }

    public struct Entry: Identifiable, Hashable, Sendable {
        public let id: UUID, title: String, founder: String, count: Int, changed: Date
        /// Set when the family could not be read at all.
        public let problem: FileProblem?
    }
    public struct Loaded: Sendable {
        public let family: Family
        /// The newest file was broken and this older state was taken. Tell the user.
        public let recoveredFrom: Date?
    }

    private var fm: FileManager { .default }
    public func home(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString, isDirectory: true) }
    private func file(_ id: UUID, _ name: String) -> URL { home(id).appendingPathComponent(name) }

    private func write(_ d: Data, to u: URL) throws {
        do {
            try fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try d.write(to: u, options: .atomic)
        } catch { throw FileProblem.cannotWrite }
    }

    // MARK: families
    /// Saves the family. The state before is kept.
    public func save(_ f: Family, now: Date = Date()) throws {
        let d = try FamilyFile.data(f), at = file(f.id, "family.json")
        if let old = try? Data(contentsOf: at), old != d {
            // a file that cannot be read must not push out the last good copy
            if (try? FamilyFile.family(old)) != nil { try write(old, to: file(f.id, "before.json")) } else { setAside(at, f.id, now) }
        }
        try write(d, to: at)
        guard (try? Data(contentsOf: at)) == d else { throw FileProblem.cannotWrite }
        let day = file(f.id, "days").appendingPathComponent(FamilyStore.stamp(now, time: false) + ".json")
        try? write(d, to: day)
        let days = ((try? fm.contentsOfDirectory(atPath: day.deletingLastPathComponent().path)) ?? []).filter { $0.hasSuffix(".json") }.sorted()
        for x in days.dropLast(10) { try? fm.removeItem(at: day.deletingLastPathComponent().appendingPathComponent(x)) }
    }
    static func stamp(_ d: Date, time: Bool) -> String {
        let s = Int(d.timeIntervalSince1970.rounded(.down)), n = s >= 0 ? s / 86400 : (s - 86399) / 86400, g = Hijri.gregorian(dayNumber: n), r = s - n * 86400
        return String(format: "%04d-%02d-%02d", g.year, g.month, g.day) + (time ? String(format: "-%02d%02d%02d", r / 3600, r / 60 % 60, r % 60) : "")
    }
    private func setAside(_ u: URL, _ id: UUID, _ now: Date) {
        let dir = file(id, "damaged"); try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        var n = 0, to = dir.appendingPathComponent(FamilyStore.stamp(now, time: true) + ".json")
        while fm.fileExists(atPath: to.path) { n += 1; to = dir.appendingPathComponent(FamilyStore.stamp(now, time: true) + "-\(n).json") }
        try? fm.moveItem(at: u, to: to)
    }

    /// Reads a family. If the newest file is broken it is put aside and the best older copy is taken.
    public func load(_ id: UUID, now: Date = Date()) throws -> Loaded {
        let at = file(id, "family.json"); var problem = FileProblem.notFound
        if let d = try? Data(contentsOf: at) {
            do { return Loaded(family: try FamilyFile.family(d), recoveredFrom: nil) } catch { problem = error as? FileProblem ?? .damaged }
            if problem == .newerVersion { throw problem }           // a good file: leave everything as it is
        }
        for u in copies(id) {
            guard let d = try? Data(contentsOf: u), let f = try? FamilyFile.family(d) else { continue }
            if fm.fileExists(atPath: at.path) { setAside(at, id, now) }
            try write(d, to: at)
            return Loaded(family: f, recoveredFrom: f.changed)
        }
        throw problem
    }
    /// Older copies, newest first.
    private func copies(_ id: UUID) -> [URL] {
        let days = file(id, "days"), names = ((try? fm.contentsOfDirectory(atPath: days.path)) ?? []).filter { $0.hasSuffix(".json") }
        return [file(id, "before.json")] + names.sorted(by: >).map { days.appendingPathComponent($0) }
    }
    /// Earlier states the user can go back to, newest first.
    public func history(_ id: UUID) -> [Family] {
        var seen = Set<Data>()
        return copies(id).compactMap { try? Data(contentsOf: $0) }.filter { seen.insert($0).inserted }.compactMap { try? FamilyFile.family($0) }.sorted { $0.changed > $1.changed }
    }
    public func contains(_ id: UUID) -> Bool { fm.fileExists(atPath: file(id, "family.json").path) || fm.fileExists(atPath: file(id, "before.json").path) }
    /// All families, last changed first. Unreadable ones are listed too, with the reason.
    public func list() -> [Entry] {
        ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap(UUID.init(uuidString:)).filter(contains).map { id in
            var problem = FileProblem.damaged
            for u in [file(id, "family.json")] + copies(id) {                 // only looks; mending is done by `load`, which can tell the user
                guard let d = try? Data(contentsOf: u) else { continue }
                do { let f = try FamilyFile.family(d); return Entry(id: id, title: f.title, founder: f.founder, count: f.count, changed: f.changed, problem: nil) }
                catch { problem = error as? FileProblem ?? .damaged; if problem == .newerVersion { break } }
            }
            return Entry(id: id, title: "", founder: "", count: 0, changed: Date(timeIntervalSince1970: 0), problem: problem)
        }.sorted { ($0.changed, $0.id.uuidString) > ($1.changed, $1.id.uuidString) }
    }
    /// Removes a family and everything that belongs to it from this phone.
    public func delete(_ id: UUID) throws { do { try fm.removeItem(at: home(id)) } catch { if fm.fileExists(atPath: home(id).path) { throw FileProblem.cannotWrite } } }

    // MARK: backups
    /// Takes a backup in. If the same family is already here it is only replaced when `replacing` is true; its present state stays in the history.
    /// Returns nil when the caller has to ask first.
    public func restore(_ f: Family, replacing: Bool = false, now: Date = Date()) throws -> Family? {
        if contains(f.id), !replacing { return nil }
        try save(f, now: now); return f
    }
    /// Remembers that the user saved a copy outside of the app.
    public func noteBackup(_ id: UUID, at d: Date = Date()) { try? write(Data(String(Int(d.timeIntervalSince1970)).utf8), to: file(id, "backup.txt")) }
    public func lastBackup(_ id: UUID) -> Date? { (try? String(contentsOf: file(id, "backup.txt"), encoding: .utf8)).flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }.map { Date(timeIntervalSince1970: $0) } }
    /// «آخر نسخة: 10 رجب 1448هـ», "Son yedek: 19 Aralık 2026"
    public static func backupLine(_ d: Date?, _ l: Language, zone: TimeZone = .current) -> String {
        guard let d = d else { return Text3(ar: "لم تُحفظ نسخة بعد", tr: "Henüz yedek yok", en: "No copy saved yet")[l] }
        let (h, g) = Hijri.both(d, in: zone)
        return Text3(ar: "آخر نسخة: \(h.text(.ar))", tr: "Son yedek: \(g.text(.tr))", en: "Last copy: \(g.text(.en))")[l]
    }

    // MARK: placements of the engine
    private func layoutFile(_ id: UUID, _ key: String) -> URL { file(id, "layouts").appendingPathComponent(String(key.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(40)) + ".json") }
    /// Key: `ArtRequest.placementKey`.
    public func saveLayout(_ json: String, key: String, of id: UUID) throws {
        try write(Data(json.utf8), to: layoutFile(id, key))
        let dir = file(id, "layouts"), all = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        guard all.count > 40 else { return }
        let old = all.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }.sorted { $0.1 > $1.1 }
        for (u, _) in old.dropFirst(40) { try? fm.removeItem(at: u) }
    }
    public func layout(key: String, of id: UUID) -> String? { try? String(contentsOf: layoutFile(id, key), encoding: .utf8) }
}

extension Family {
    /// The same family as a separate copy (a backup that shall stand beside the present one).
    public func asNewCopy() -> Family { var f = self; f.id = UUID(); f.branches = []; return f }
}
