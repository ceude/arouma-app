import AroumaCore
import Foundation
import Observation

/// The tree on the first page: drawn by the engine, touched name by name.
@MainActor @Observable final class TreeModel {
    @ObservationIgnored weak var app: AppModel?
    /// What is on the screen. While a new state is being drawn the last picture stays.
    struct Shown: Equatable {
        let job: ArtJob, picture: URL, width: Double, height: Double, spots: [Spot]
        /// Longest side of the picture in pixels.
        let pixels: Int
        var base: Double { Double(pixels) / max(width, height) }
        func spot(_ id: Person.ID) -> Spot? { job.people.firstIndex(of: id).flatMap { i in spots.first { $0.id == i } } }
        func person(at x: Double, _ y: Double, reach: Double) -> Person.ID? { Touch.name(at: x, y, in: spots, reach: reach).flatMap(job.person) }
    }
    private(set) var shown: Shown?
    /// 0…1 while drawing.
    private(set) var progress: Double?
    private(set) var failed = false
    var selected: Person.ID?
    @ObservationIgnored private var drawing: Task<Void, Never>?
    @ObservationIgnored private var wanted: ArtJob?
    static let pixels = 2048

    func reset() { drawing?.cancel(); drawing = nil; wanted = nil; shown = nil; progress = nil; failed = false; selected = nil }

    /// Draws the newest state of the family unless it is already there. Quick changes one after the other are drawn once.
    func refresh(after wait: Double = 0.3) {
        guard let app, let f = app.family, f.count > 0 else { return }
        if let s = selected, !f.contains(s) { selected = nil }
        guard let job = try? ArtJob(treeOf: f) else { return }
        if job == wanted, !failed { return }
        wanted = job; drawing?.cancel(); failed = false
        if shown?.job == job { progress = nil; return }
        progress = progress ?? 0
        let studio = app.studio, first = shown == nil
        drawing = Task { [weak self] in
            if !first { try? await Task.sleep(nanoseconds: UInt64(wait * 1e9)) }
            guard !Task.isCancelled else { return }
            do {
                let note: @Sendable (Double) -> Void = { p in Task { @MainActor in if let self, self.wanted == job, self.progress != nil { self.progress = max(self.progress ?? 0, p) } } }
                let url = try await studio.picture(job, longest: TreeModel.pixels, progress: note), s = try await studio.sheet(job)
                guard !Task.isCancelled, let self, self.wanted == job else { return }
                self.shown = Shown(job: job, picture: url, width: s.width, height: s.height, spots: s.spots, pixels: TreeModel.pixels); self.progress = nil
            } catch {
                guard !Task.isCancelled, let self, self.wanted == job else { return }
                self.progress = nil; self.failed = true
            }
        }
    }
    func retry() { failed = false; wanted = nil; refresh() }
    func waitUntilDrawn() async { await drawing?.value }

    /// The line below a name on its card: «رحمه الله · 5 أبناء».
    static func cardLine(_ id: Person.ID, in f: Family, _ l: Language) -> String {
        guard let p = f[id] else { return "" }
        var a: [String] = []
        if p.passedAway { a.append((p.sex == .male ? T.lateM : T.lateF)[l]) }
        a.append(Grammar.generation(f.generation(of: id), l))
        let k = f.children(of: id), s = k.filter { $0.sex == .male }.count
        if !k.isEmpty { a.append(Grammar.children(sons: s, daughters: k.count - s, l)) }
        return a.joined(separator: " · ")
    }
}

/// The gold thread between two names, drawn over a piece of the tree.
struct ThreadScene: Equatable, Sendable {
    /// Names along the way: up from the first to the shared ancestor, down to the second.
    let stops: [Spot]
    /// Place of the shared ancestor among the stops.
    let top: Int
    /// The piece of the sheet that is shown, in millimetres.
    let x: Double, y: Double, width: Double, height: Double

    /// `aspect`: width divided by height of the picture on the page.
    init?(_ k: Kinship, shown: TreeModel.Shown, aspect: Double) {
        let s = k.path.compactMap(shown.spot); guard s.count == k.path.count, s.count > 1 else { return nil }
        stops = s; top = k.stepsUp
        let pad = 26.0, x0 = s.map { $0.x - $0.w / 2 }.min()! - pad, x1 = s.map { $0.x + $0.w / 2 }.max()! + pad, y0 = s.map { $0.y - $0.h / 2 }.min()! - pad, y1 = s.map { $0.y + $0.h / 2 }.max()! + pad
        var w = max(x1 - x0, 150), h = max(y1 - y0, 150 / aspect)
        if w / h < aspect { w = h * aspect } else { h = w / aspect }
        if w > shown.width { w = shown.width; h = w / aspect }
        width = w; height = h
        x = min(max((x0 + x1) / 2 - w / 2, 0), shown.width - w); y = h >= shown.height ? (shown.height - h) / 2 : min(max((y0 + y1) / 2 - h / 2, 0), shown.height - h)
    }
}
