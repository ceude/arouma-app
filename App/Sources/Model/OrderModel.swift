import AroumaCore
import Foundation
import Observation

/// The way from the collection to the finished files: one artwork with its ornaments, words, size and check.
@MainActor @Observable final class OrderModel {
    @ObservationIgnored weak var app: AppModel?
    private(set) var art = ArtID.mahtut
    var copy = ArtRequest.Copy.majlis
    /// How well the names can be read, measured on the finished placement.
    private(set) var check: PrintCheck?
    @ObservationIgnored private var checked: String?

    func reset() { art = .mahtut; copy = .majlis; check = nil; checked = nil }
    func choose(_ a: ArtID) { if a != art { art = a; check = nil; checked = nil } }

    // MARK: steps
    /// The question about daughters belongs to the Arabic app and to families with daughters.
    var steps: [Route] { (app.map { a in a.family.map { DaughterRule.asks(a.language) && $0.hasDaughters } ?? false } ?? false ? [.daughters] : []) + [.phrase, .ornaments, .wall, .check] }
    func step(_ r: Route) -> (number: Int, of: Int)? { steps.firstIndex(of: r).map { ($0 + 1, steps.count) } }
    func next(after r: Route) -> Route { if let i = steps.firstIndex(of: r) { return i + 1 < steps.count ? steps[i + 1] : .buy }; return steps[0] }

    // MARK: size
    var paper: Paper {
        if let id = app?.family?.artworks[art]?.paper { return Paper.of(id) }
        return check.map { $0.verdict(.majlis) == .tooSmall ? $0.best : .majlis } ?? .majlis
    }
    func setPaper(_ p: Paper) { guard let app else { return }; let a = art; app.edit { $0.setPaper(p.id, of: a) } }
    /// The illuminated sheet has a wide form of its own for a whole wall.
    static func isMural(_ a: ArtID, _ p: Paper) -> Bool { a == .mahtut && p.id == "wall" }
    /// The room in which a size is shown.
    static func room(_ a: ArtID, _ p: Paper) -> String {
        switch p.id { case "a4", "a3": return "desk"; case "50x70": return "hall"; case "70x100": return "majlis"; case "wall": return a == .mahtut ? "wall" : "large"; default: return "large" }
    }

    // MARK: drawings
    func job(_ a: ArtID? = nil, copy c: ArtRequest.Copy? = nil, paper p: Paper? = nil, date: Date = Date()) -> ArtJob? {
        guard let app, let f = app.family else { return nil }
        let art = a ?? self.art
        // before the question about daughters is answered the pictures show every name
        let copy = c ?? (DaughterRule.mustAsk(f, app: app.language) ? .home : self.copy)
        return try? ArtJob(f, art: art, app: app.language, copy: copy, wall: p.map { OrderModel.isMural(art, $0) } ?? false, date: date)
    }
    /// The copy that hangs in front of guests, or the only one.
    var previewJob: ArtJob? { job(paper: nil) }

    /// The state of the family for which the engine could not make this artwork; `large`: there are more names than it holds. It is not sold then.
    private(set) var refused: (key: String, large: Bool)?
    var cannotBeMade: Bool { refused != nil && refused?.key == previewJob?.layoutKey }
    func sorry(_ l: Language) -> String { cannotBeMade && refused?.large == true ? T.tooManyNames[l] : T.drawFailed[l] }
    /// Measures the smallest name. Runs once per state of the family.
    func measure() async {
        guard let app, let j = job() else { return }
        guard checked != j.layoutKey else { return }
        let s: Sheet
        do { s = try await app.studio.sheet(j) } catch { if case ArtProblem.engine(let t)? = error as? ArtProblem { refused = (j.layoutKey, t.hasPrefix("too_large")) }; return }
        guard let c = try? PrintCheck(layout: s.layout, names: s.spotsJSON, art: j.art, script: j.script), j.art == art else { return }
        check = c; checked = j.layoutKey; refused = nil
    }
    /// The piece of the sheet for the page "One last look": around the smallest name.
    /// Of names about as small as that one, the one that leaves the most room around it: a long or an upright one would touch the ends of the window, which is about half as wide again as it is high.
    func closest(in s: Sheet) -> Spot? {
        guard let a = check?.smallestID.flatMap({ id in s.spots.first { $0.id == id } }) ?? s.spots.dropFirst().min(by: { $0.w * $0.h < $1.w * $1.h }) else { return nil }
        func room(_ p: Spot) -> Double { let c = abs(cos(p.ang)), d = abs(sin(p.ang)); return max((p.w * c + p.h * d) / 1.5, p.w * d + p.h * c) }
        return s.spots.dropFirst().filter { $0.h <= a.h * 1.15 }.min { room($0) < room($1) } ?? a
    }
}

/// Files that the family has bought: made on the phone, kept in the app's documents, made again whenever a name changes.
@MainActor @Observable final class FilesModel {
    enum Kind: Hashable, Sendable { case page(Paper), chat, wallpaper }
    /// What is remembered of a finished file.
    struct Made: Codable, Equatable, Sendable { let file: String, key: String, date: Date }

    @ObservationIgnored weak var app: AppModel?
    @ObservationIgnored let folder: URL
    @ObservationIgnored private let index: URL
    private(set) var made: [String: Made] = [:]
    /// The file that is being made, and how far it is.
    private(set) var making: (kind: Kind, progress: Double)?
    private(set) var failed = false
    /// The artwork whose files are shown.
    var art: ArtID?
    var copy = ArtRequest.Copy.majlis
    /// Pixels of the phone's screen, for the wallpaper.
    @ObservationIgnored var screen = (width: 1179, height: 2556)
    @ObservationIgnored private var work: Task<URL?, Never>?
    /// Number of the file that is being made; a cancelled one that ends late must not touch the next.
    @ObservationIgnored private var run = 0

    init(folder: URL, index: URL) {
        self.folder = folder; self.index = index
        made = (try? JSONDecoder().decode([String: Made].self, from: Data(contentsOf: index))) ?? [:]
    }
    func reset() { cancel(); art = nil; copy = .majlis; failed = false }
    var shownArt: ArtID? { guard let app else { return nil }; if let a = art, app.shop.owns(a) { return a }; return app.shop.owned.first }
    var hasTwoCopies: Bool { guard let app, let f = app.family else { return false }; return DaughterRule.hasTwoCopies(f, app: app.language) }

    /// Sizes for the print shop, and sizes for the printer at home.
    static let large: [Paper] = [.salon, .majlis, .large, .wall], small: [Paper] = [.a4, .a3]
    private func place(_ a: ArtID, _ k: Kind) -> String {
        let c = hasTwoCopies ? copy.rawValue : "one", s: String
        switch k { case .page(let p): s = p.id; case .chat: s = "chat"; case .wallpaper: s = "wallpaper" }
        return "\(app?.family?.id.uuidString ?? "")/\(a.rawValue)/\(c)/\(s)"
    }
    private func job(_ a: ArtID, _ k: Kind, _ date: Date) -> ArtJob? {
        guard let app else { return nil }
        if case .page(let p) = k { return app.order.job(a, copy: hasTwoCopies ? copy : .majlis, paper: p, date: date) }
        return app.order.job(a, copy: hasTwoCopies ? copy : .majlis, date: date)
    }
    /// The finished file, if the family has not changed since.
    func ready(_ k: Kind) -> URL? {
        guard let a = shownArt, let m = made[place(a, k)], job(a, k, m.date)?.key == m.key else { return nil }
        let u = folder.appendingPathComponent(m.file); return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    private func name(_ a: ArtID, _ k: Kind, _ place: String) -> String {
        guard let app, let f = app.family else { return "Arouma" }
        let l = app.language, size: String
        switch k { case .page(let p): size = p.id == "wall" ? p.title(l) : p.id.uppercased().replacingOccurrences(of: "X", with: "x"); case .chat: size = "WhatsApp"; case .wallpaper: size = T.fileWallpaper[l] }
        let parts = [String((f.title.isEmpty ? f.founder : f.title).prefix(60)), Artwork.of(a).name[l]] + (hasTwoCopies ? [copy.title[l]] : []) + [size]
        let clean = String(parts.joined(separator: " - ").map { "/\\:*?\"<>|".contains($0) || $0.isNewline ? "-" : String($0) }.joined().drop { $0 == "." || $0 == " " })
        var ending = ".jpg"; if case .page = k { ending = ".pdf" }
        // two trees may carry the same title; each keeps files of its own
        var n = 1, file = clean + ending; while made.contains(where: { $0.key != place && $0.value.file == file }) { n += 1; file = "\(clean) \(n)\(ending)" }
        return file
    }

    /// Makes the file, or gives back the one that is still right.
    func make(_ k: Kind) async -> URL? {
        if let u = ready(k) { return u }
        guard making == nil, let app, let a = shownArt, app.shop.owns(a) else { return nil }
        let now = Date(); guard let j = job(a, k, now) else { failed = true; return nil }
        failed = false; making = (k, 0); run += 1
        let mine = run, key = place(a, k), file = name(a, k, key), u = folder.appendingPathComponent(file), studio = app.studio, folder = folder, screen = screen
        let title = (app.family?.title).flatMap { $0.isEmpty ? nil : $0 } ?? app.family?.founder ?? "Arouma"
        let note: @Sendable (Double) -> Void = { p in Task { @MainActor [weak self] in if let self, self.run == mine, let m = self.making, p > m.progress { self.making = (k, p) } } }
        let t = Task { () -> URL? in
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                // the half-finished file does not lie where the user sees his files
                let part = try app.temporary(Key.of(key) + "-\(mine)"); defer { try? FileManager.default.removeItem(at: part) }
                switch k {
                case .page(let p): try await studio.writePDF(j, page: PrintPage(p, mural: OrderModel.isMural(a, p)), title: title, to: part, progress: note)
                case .chat: try await studio.writeJPEG(j, longest: 2400, to: part, progress: note)
                case .wallpaper: try await studio.writeWallpaper(j, screen: screen, to: part, progress: note)
                }
                try? FileManager.default.removeItem(at: u); try FileManager.default.moveItem(at: part, to: u)
                return u
            } catch { return nil }
        }
        work = t
        let r = await t.value
        if run == mine { making = nil; work = nil }
        guard let r else { if run == mine { failed = !t.isCancelled }; return nil }
        if let old = made[key], old.file != file, !made.contains(where: { $0.key != key && $0.value.file == old.file }) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(old.file)) }
        made[key] = Made(file: file, key: j.key, date: now); keep()
        return t.isCancelled ? nil : r
    }
    func cancel() { work?.cancel(); work = nil; making = nil; run += 1 }
    private func keep() { if let d = try? JSONEncoder().encode(made) { try? d.write(to: index, options: .atomic) } }
    /// The message for the print shop.
    func message(_ order: PrintOrder) -> String { order.message(app?.language ?? .ar) }
    func order(_ p: Paper) -> PrintOrder { let m = shownArt.map { OrderModel.isMural($0, p) } ?? false; return PrintOrder(paper: p, wallSize: m ? (210, 140) : nil) }
}
