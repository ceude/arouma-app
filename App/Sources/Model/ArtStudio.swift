import AroumaCore
import Foundation

/// One picture to be drawn: everything the engine needs, and the keys under which its results are kept.
struct ArtJob: Hashable, Sendable {
    let family: UUID, art: ArtID, wall: Bool
    let request: String
    /// Same key: same picture.
    let key: String
    /// Same key: same placement, only ornaments or lines differ.
    let layoutKey: String
    /// Person for every number of the engine.
    let people: [Person.ID]
    let script: Script
    var count: Int { people.count }
    static func == (a: ArtJob, b: ArtJob) -> Bool { a.key == b.key }
    func hash(into h: inout Hasher) { h.combine(key) }

    /// An artwork as it will be printed.
    init(_ f: Family, art: ArtID, app: Language, copy: ArtRequest.Copy = .majlis, wall: Bool = false, date: Date = Date()) throws { try self.init(drawn: f, art: art, app: app, copy: copy, wall: wall, date: date) }

    /// The family's tree on the first page: the tree of the illuminated sheet without frame, title and lines, always with every name.
    init(treeOf f: Family) throws {
        var e = FamilyEditor(f)
        for o in Artwork.of(.mahtut).ornaments { e.setOrnament(o.id, of: .mahtut, on: ["twigs", "roots", "late"].contains(o.id)) }
        e.setTitle(""); e.setPhrase(Phrase(kind: .none))
        try self.init(drawn: e.family, art: .mahtut, app: f.language, copy: .home, wall: false, date: Date(timeIntervalSince1970: 0), lines: false)
    }

    /// Only the plate with the family's name, for the page where the name is typed.
    init(titleOf title: String, founder: String, language: Language, script: Script) throws {
        try self.init(drawn: Family(title: title, founder: founder, language: language, script: script, now: Date(timeIntervalSince1970: 0)), art: .mahtut, app: language, copy: .home, wall: false, date: Date(timeIntervalSince1970: 0))
    }

    private init(drawn f: Family, art: ArtID, app: Language, copy: ArtRequest.Copy, wall: Bool, date: Date, lines: Bool = true) throws {
        let r = try ArtRequest(f, art: art, app: app, copy: copy, wall: wall, date: date)
        // the names keep the colour of the departed, only the sentence about it goes
        let json = lines ? r.json : r.json.replacingOccurrences(of: #""late_line":"[^"]*""#, with: #""late_line":"""#, options: .regularExpression)
        family = f.id; self.art = art; self.wall = wall; request = json; people = r.people; key = Key.of(json); script = f.script
        // the places of the names do not depend on ornaments, nor (for the four trees) on the title
        var e = FamilyEditor(f); for o in Artwork.of(art).ornaments { e.setOrnament(o.id, of: art, on: true) }
        if [.mahtut, .najd, .layl].contains(art) { e.setTitle("") }
        layoutKey = (try? ArtRequest(e.family, art: art, app: app, copy: copy, wall: wall, date: Date(timeIntervalSince1970: 0)).placementKey) ?? r.placementKey
    }
    func person(_ s: Spot) -> Person.ID? { people.indices.contains(s.id) ? people[s.id] : nil }
}

enum Key {
    /// Short name for a text, the same in every run.
    static func of(_ s: String) -> String {
        var a: UInt64 = 0xcbf2_9ce4_8422_2325, b: UInt64 = 0x84222325_cbf29ce4
        for u in s.utf8 { a = (a ^ UInt64(u)) &* 0x100_0000_01b3; b = (b &+ UInt64(u)) &* 0x9E37_79B9_7F4A_7C15; b ^= b >> 29 }
        return String(a, radix: 36) + String(b, radix: 36)
    }
}

/// Draws all pictures of the app, one after the other, away from the screen. Placements are kept with the family, pictures in the caches folder.
actor ArtStudio {
    enum Lane: Sendable { case front, back }
    private let front = DispatchQueue(label: "art.front", qos: .userInitiated), back = DispatchQueue(label: "art.back", qos: .utility)
    private let store: FamilyStore, cache: URL
    /// Finished sheets, newest last. A sheet of a large family needs up to 200 MB, so only two are kept.
    private var sheets: [(key: String, sheet: Sheet)] = []
    private struct Opening { let number: Int, task: Task<Sheet, Error>, ticket: Ticket; var watchers: [Int: @Sendable (Double) -> Void] = [:] }
    private var opening: [String: Opening] = [:]
    private var serial = 0

    init(store: FamilyStore, cache: URL, fonts: URL?) {
        self.store = store; self.cache = cache
        if let fonts { Sheet.setFonts(fonts) }
        try? FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
    }

    // MARK: sheets
    /// The placed sheet. Several callers share one placement; it is stopped when nobody waits for it any more.
    func sheet(_ job: ArtJob, lane: Lane = .front, progress: (@Sendable (Double) -> Void)? = nil) async throws -> Sheet {
        while true {
            do { return try await once(job, lane, progress) }
            catch ArtProblem.stopped where !Task.isCancelled { continue }        // it was stopped for somebody who had left; this caller still wants it
        }
    }
    private func once(_ job: ArtJob, _ lane: Lane, _ progress: (@Sendable (Double) -> Void)?) async throws -> Sheet {
        try Task.checkCancellation()
        if let i = sheets.firstIndex(where: { $0.key == job.key }) { let s = sheets.remove(at: i); sheets.append(s); return s.sheet }
        serial += 1; let me = serial, key = job.key
        if opening[key] == nil {
            let known = store.layout(key: job.layoutKey, of: job.family), t = Ticket { f in Task { await self.tell(key, f) } }
            let q = lane == .front ? front : back, request = job.request
            let task = Task<Sheet, Error> { try await withCheckedThrowingContinuation { c in q.async { c.resume(with: Result { if t.stopped { throw ArtProblem.stopped }; return try Sheet(request: request, layout: known, ticket: t) }) } } }
            opening[key] = Opening(number: me, task: task, ticket: t)
        }
        opening[key]!.watchers[me] = progress ?? { _ in }
        let task = opening[key]!.task, number = opening[key]!.number
        let result: Result<Sheet, Error> = await withTaskCancellationHandler { await task.result } onCancel: { Task { await self.leave(key, me) } }
        if opening[key]?.number == number {
            opening[key] = nil
            if case .success(let s) = result {
                sheets.append((key, s)); if sheets.count > 2 { sheets.removeFirst() }
                if known(job) != s.layout, store.contains(job.family) { try? store.saveLayout(s.layout, key: job.layoutKey, of: job.family) }
            }
        }
        try Task.checkCancellation()
        return try result.get()
    }
    private func known(_ job: ArtJob) -> String? { store.layout(key: job.layoutKey, of: job.family) }
    private func tell(_ key: String, _ f: Double) { for w in (opening[key]?.watchers ?? [:]).values { w(f) } }
    private func leave(_ key: String, _ who: Int) {
        guard opening[key]?.watchers.removeValue(forKey: who) != nil, opening[key]!.watchers.isEmpty else { return }
        opening[key]!.ticket.cancel()
    }
    /// Gives back memory; the pictures on disk stay.
    func forget() { sheets = [] }

    private func work<R: Sendable>(_ lane: Lane, _ progress: (@Sendable (Double) -> Void)?, _ body: @escaping @Sendable (Ticket) throws -> R) async throws -> R {
        let t = Ticket(progress), q = lane == .front ? front : back
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { c in q.async { c.resume(with: Result { if t.stopped { throw ArtProblem.stopped }; return try body(t) }) } }
        } onCancel: { t.cancel() }
    }

    // MARK: pictures. Every one asks for its look, so that none can leave without the mark by an oversight.
    private nonisolated func file(_ job: ArtJob, _ longest: Int, _ look: Look) -> URL { cache.appendingPathComponent("\(job.key)-\(longest)\(look.tag).jpg") }
    /// A picture that was made before, without waiting.
    nonisolated func known(_ job: ArtJob, longest: Int, look: Look) -> URL? {
        let u = file(job, longest, look)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    /// The whole sheet as a picture file.
    func picture(_ job: ArtJob, longest: Int, look: Look, lane: Lane = .front, progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL {
        let u = file(job, longest, look)
        if FileManager.default.fileExists(atPath: u.path) { try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: u.path); return u }
        let s = try await sheet(job, lane: lane) { f in progress?(f * 0.8) }
        try await work(lane, { f in progress?(0.8 + f * 0.2) }) { t in try s.writeJPEG(longest: longest, quality: 88, look: look, to: u, ticket: t) }
        tidy()
        return u
    }
    /// A rectangle of the sheet given in millimetres.
    func region(_ job: ArtJob, x: Double, y: Double, width: Double, height: Double, scale: Double, look: Look, lane: Lane = .front) async throws -> Raster {
        let scale = look.fine(scale, side: max(width, height))
        let s = try await sheet(job, lane: lane)
        return try await work(lane, nil) { t in try s.render(scale: scale, x: Int((x * scale).rounded()), y: Int((y * scale).rounded()), width: max(1, Int((width * scale).rounded())), height: max(1, Int((height * scale).rounded())), look: look, ticket: t) }
    }
    func tile(_ job: ArtJob, _ tile: Tile, look: Look) async throws -> Raster {
        let s = try await sheet(job)
        return try await work(.front, nil) { t in try s.render(scale: tile.scale, x: tile.x * Tile.side, y: tile.y * Tile.side, width: Tile.side, height: Tile.side, look: look, ticket: t) }
    }
    /// The whole sheet at `width` pixels, in memory.
    func whole(_ job: ArtJob, width: Int, look: Look, lane: Lane = .front, progress: (@Sendable (Double) -> Void)? = nil) async throws -> Raster {
        let s = try await sheet(job, lane: lane) { f in progress?(f * 0.8) }
        return try await work(lane, { f in progress?(0.8 + f * 0.2) }) { t in let k = Double(width) / s.width; return try s.render(scale: k, x: 0, y: 0, width: width, height: Int((s.height * k).rounded()), look: look, ticket: t) }
    }

    // MARK: files to keep. Only `FilesModel.make` calls these, and only for an artwork that was bought.
    func writeJPEG(_ job: ArtJob, longest: Int, to u: URL, progress: (@Sendable (Double) -> Void)?) async throws {
        let s = try await sheet(job) { f in progress?(f * 0.5) }
        try await work(.front, { f in progress?(0.5 + f * 0.5) }) { t in try s.writeJPEG(longest: longest, quality: 90, look: .clean, to: u, ticket: t) }
    }
    /// The artwork as background of a phone.
    func writeWallpaper(_ job: ArtJob, screen: (width: Int, height: Int), to u: URL, progress: (@Sendable (Double) -> Void)?) async throws {
        let s = try await sheet(job) { f in progress?(f * 0.5) }
        let p = Wallpaper.place(screen: screen.width, screen.height, art: s.width, s.height)
        let art = try await whole(job, width: p.width, look: .clean) { f in progress?(0.5 + f * 0.4) }
        try await work(.front, nil) { _ in try Wallpaper.compose(screen: screen.width, screen.height, art: art).writeJPEG(quality: 0.92, to: u) }
        progress?(1)
    }
    /// A page for the print shop or for a home printer. 300 pixels per inch for sheets up to 70 × 100 cm; larger walls are seen from farther away.
    func writePDF(_ job: ArtJob, page: PrintPage, title: String, to u: URL, progress: (@Sendable (Double) -> Void)?) async throws {
        let s = try await sheet(job) { f in progress?(f * 0.15) }
        try await work(.front, { f in progress?(0.15 + f * 0.84) }) { t in
            let raw = u.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".pdf"); defer { try? FileManager.default.removeItem(at: raw) }
            try s.writePDF(scale: page.pixels(sheet: s.width, s.height), bleed: page.bleed > 0 ? PrintPage.sheetBleed : 0, title: title, to: raw, ticket: t)
            try page.fit(raw, sheet: s.width, s.height, to: u)
        }
        progress?(1)
    }

    /// Keeps the folder of pictures below 200 MB; the oldest go first.
    private func tidy(limit: Int = 200 << 20) {
        let fm = FileManager.default, keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        var all = ((try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: Array(keys))) ?? []).compactMap { u in (try? u.resourceValues(forKeys: keys)).map { (u, $0.fileSize ?? 0, $0.contentModificationDate ?? .distantPast) } }
        var sum = all.reduce(0) { $0 + $1.1 }; guard sum > limit else { return }
        all.sort { $0.2 < $1.2 }
        for (u, n, _) in all.dropLast(8) where sum > limit { try? fm.removeItem(at: u); sum -= n }
    }
}
