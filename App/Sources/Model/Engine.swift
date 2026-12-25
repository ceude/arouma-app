import Foundation
#if canImport(ArtEngine)
import ArtEngine
#endif

enum ArtProblem: Error, Equatable { case stopped, engine(String), noEngine }

/// Carries the progress of one job out of the engine and the wish to stop into it.
final class Ticket: @unchecked Sendable {
    private let lock = NSLock(); private var stop = false, last = -1.0
    private let report: (@Sendable (Double) -> Void)?
    init(_ report: (@Sendable (Double) -> Void)? = nil) { self.report = report }
    var stopped: Bool { lock.lock(); defer { lock.unlock() }; return stop }
    func cancel() { lock.lock(); stop = true; lock.unlock() }
    /// True: go on.
    func tick(_ f: Double) -> Bool {
        lock.lock(); let go = !stop, tell = go && (f - last >= 0.01 || f >= 1); if tell { last = f }; lock.unlock()
        if tell { report?(f) }
        return go
    }
}

/// Where a name stands on the sheet: centre and full size in millimetres, turned by `angle` (radians).
struct Spot: Codable, Hashable, Sendable {
    let id: Int, x: Double, y: Double, w: Double, h: Double, ang: Double
    /// Distance of a point from the name in millimetres, 0 inside.
    func distance(_ px: Double, _ py: Double) -> Double {
        let c = cos(-ang), s = sin(-ang), dx = px - x, dy = py - y, u = abs(dx * c - dy * s) - w / 2, v = abs(dx * s + dy * c) - h / 2
        return hypot(max(u, 0), max(v, 0))
    }
}

/// How a picture leaves the studio: as it is for those who bought it, otherwise with a mark laid across it.
enum Look: Hashable, Sendable {
    case clean, marked(String, strength: Double)
    /// Pixels per millimetre of the finest pieces that together make up a sheet that is not bought. In print it has 12.
    static let finest = 4.5
    /// A single view from near by may be finer than that, but it never has more pixels than this along its longer side.
    static let longest = 1300.0
    func fine(_ scale: Double, side: Double) -> Double { self == .clean ? scale : min(scale, Look.longest / max(side, 1)) }
    /// Height of the letters of the mark in a piece, in pixels.
    static let letters = 78.0
    /// Part of the name of a kept picture.
    var tag: String { if case .marked(let t, let s) = self { return "-m" + Key.of(t + "\(s)").prefix(6) }; return "" }
}

/// One placed sheet of the engine. Used by one job at a time.
final class Sheet: @unchecked Sendable {
    let width: Double, height: Double, layout: String, spots: [Spot], spotsJSON: String
    /// Kinds of mistakes the engine counted; empty when the sheet is clean.
    let faults: [String: Int]
    #if canImport(ArtEngine)
    private let raw: OpaquePointer
    private static let relay: ar_progress = { user, f in Unmanaged<Ticket>.fromOpaque(user!).takeUnretainedValue().tick(f) }
    private static func take(_ p: UnsafeMutablePointer<CChar>?) -> String { guard let p else { return "" }; defer { ar_free(p) }; return String(cString: p) }

    static func setFonts(_ folder: URL) { ar_set_fonts(folder.path) }

    /// Places the family, or takes an earlier placement if it still fits.
    init(request: String, layout known: String?, ticket: Ticket) throws {
        var problem: UnsafeMutablePointer<CChar>?, s: OpaquePointer?
        let user = Unmanaged.passUnretained(ticket).toOpaque()
        if let known { s = ar_open(request, known, Sheet.relay, user, &problem); if s == nil { _ = Sheet.take(problem); problem = nil } }
        if s == nil, !ticket.stopped { s = ar_open(request, nil, Sheet.relay, user, &problem) }
        guard let s else { let t = Sheet.take(problem); throw ticket.stopped ? ArtProblem.stopped : ArtProblem.engine(t) }
        raw = s
        var w = 0.0, h = 0.0; ar_size(s, &w, &h); width = w; height = h
        layout = Sheet.take(ar_layout_json(s)); spotsJSON = Sheet.take(ar_names_json(s))
        spots = (try? JSONDecoder().decode([Spot].self, from: Data(spotsJSON.utf8))) ?? []
        faults = ((try? JSONDecoder().decode([String: Int].self, from: Data(Sheet.take(ar_faults_json(s)).utf8))) ?? [:]).filter { $0.value != 0 }
    }
    deinit { ar_close(raw) }

    /// Any rectangle of the sheet, in pixels at `scale` pixels per millimetre.
    func render(scale: Double, x: Int, y: Int, width w: Int, height h: Int, look: Look, ticket: Ticket) throws -> Raster {
        var px = [UInt8](repeating: 255, count: w * h * 4)
        let ok = px.withUnsafeMutableBufferPointer { ar_render(raw, scale, Int32(x), Int32(y), Int32(w), Int32(h), $0.baseAddress!, w * 4, Sheet.relay, Unmanaged.passUnretained(ticket).toOpaque()) }
        guard ok else { throw ticket.stopped ? ArtProblem.stopped : ArtProblem.engine("render") }
        // a piece that should carry the mark and does not is never handed out
        if case .marked(let t, let strength) = look { guard px.withUnsafeMutableBufferPointer({ ar_mark(raw, scale, Int32(x), Int32(y), Int32(w), Int32(h), $0.baseAddress!, w * 4, t, Look.letters, strength) }) else { throw ArtProblem.engine("mark") } }
        return Raster(width: w, height: h, pixels: px)
    }
    func writeJPEG(longest: Int, quality: Int, look: Look, to url: URL, ticket: Ticket) throws {
        let user = Unmanaged.passUnretained(ticket).toOpaque()
        let ok: Bool
        switch look {
        case .clean: ok = ar_write_jpeg(raw, Int32(longest), Int32(quality), nil, 0, url.path, Sheet.relay, user)
        case .marked(let t, let strength): ok = ar_write_jpeg(raw, Int32(longest), Int32(quality), t, strength, url.path, Sheet.relay, user)
        }
        guard ok else { throw ticket.stopped ? ArtProblem.stopped : ArtProblem.engine("jpeg") }
    }
    func writePDF(scale: Double, bleed: Double, title: String, to url: URL, ticket: Ticket) throws {
        guard ar_write_pdf(raw, scale, bleed, url.path, title, Sheet.relay, Unmanaged.passUnretained(ticket).toOpaque()) else { throw ticket.stopped ? ArtProblem.stopped : ArtProblem.engine("pdf") }
    }
    #else
    static func setFonts(_ folder: URL) {}
    init(request: String, layout known: String?, ticket: Ticket) throws { throw ArtProblem.noEngine }
    func render(scale: Double, x: Int, y: Int, width w: Int, height h: Int, look: Look, ticket: Ticket) throws -> Raster { throw ArtProblem.noEngine }
    func writeJPEG(longest: Int, quality: Int, look: Look, to url: URL, ticket: Ticket) throws { throw ArtProblem.noEngine }
    func writePDF(scale: Double, bleed: Double, title: String, to url: URL, ticket: Ticket) throws { throw ArtProblem.noEngine }
    #endif
}
