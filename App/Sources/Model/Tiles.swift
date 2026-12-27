import Foundation

/// A square piece of a sheet at one of a few fixed scales.
struct Tile: Hashable, Sendable {
    static let side = 512
    /// Pixels per millimetre.
    let scale: Double
    let x: Int, y: Int
    /// Place on the sheet in millimetres.
    var frame: (x: Double, y: Double, size: Double) { let s = Double(Tile.side) / scale; return (Double(x) * s, Double(y) * s, s) }

    /// Scales at which tiles are drawn. Below the first one the picture of the whole sheet is sharp enough.
    static let scales: [Double] = [3, 6, 12]
    /// The scale for a zoom, nil when the whole picture will do. `base`: pixels per millimetre of that picture.
    static func scale(for pixelsPerMM: Double, base: Double, look: Look) -> Double? {
        let scales = look == .clean ? scales : scales.filter { $0 < Look.finest } + [Look.finest]
        guard pixelsPerMM > base * 1.25 else { return nil }
        return scales.first { $0 >= pixelsPerMM * 0.8 } ?? scales.last
    }
    /// Tiles that touch a rectangle (millimetres), nearest to its middle first.
    static func covering(x: Double, y: Double, width: Double, height: Double, scale: Double, sheet w: Double, _ h: Double) -> [Tile] {
        let s = Double(side) / scale, x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + width), y1 = min(h, y + height)
        guard x1 > x0, y1 > y0 else { return [] }
        let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2
        var a: [Tile] = []
        for j in Int(y0 / s)...Int((y1 - 1e-6) / s) { for i in Int(x0 / s)...Int((x1 - 1e-6) / s) { a.append(Tile(scale: scale, x: i, y: j)) } }
        func far(_ t: Tile) -> Double { let f = t.frame; return hypot(f.x + f.size / 2 - cx, f.y + f.size / 2 - cy) }
        return a.sorted { far($0) < far($1) }
    }
}

enum Touch {
    /// The name under a finger. `reach`: how far beside the name it may be, in millimetres.
    static func name(at x: Double, _ y: Double, in spots: [Spot], reach: Double) -> Spot? {
        spots.map { ($0, $0.distance(x, y)) }.filter { $0.1 <= reach }.min { ($0.1, $0.0.w * $0.0.h) < ($1.1, $1.0.w * $1.0.h) }?.0
    }
}

extension Sheet {
    /// A name to look at from near by: level if there is such a one, near the middle of the sheet. The piece around it holds the whole name; `tall` is its height for each unit of width.
    func piece(tall: Double) -> (spot: Spot, width: Double, height: Double)? {
        func tilt(_ s: Spot) -> Double { abs(sin(s.ang)) }
        func rank(_ s: Spot) -> (Int, Double) { (tilt(s) < 0.35 ? 0 : 1, abs(s.y - height * 0.45)) }
        guard let s = spots.dropFirst().filter({ $0.w > 14 }).min(by: { rank($0) < rank($1) }), tall > 0 else { return nil }
        let c = abs(cos(s.ang)), d = tilt(s), w = min(max(88, (s.w * c + s.h * d) * 1.12, (s.w * d + s.h * c) * 1.12 / tall), width)
        return (s, w, min(w * tall, height))
    }
}

/// True sizes on a phone.
enum TrueSize {
    /// Points per millimetre of glass: 460 pixels per inch at three pixels per point, 326 at two.
    static func pointsPerMM(screenScale: Double) -> Double { (screenScale >= 3 ? 460.0 / 3 : 326.0 / 2) / 25.4 }
    /// The piece of the sheet (millimetres) that fills a view when it is shown as large as on paper, with `around` in its middle.
    static func window(width: Double, height: Double, pointsPerMM: Double, paperScale: Double, around: (Double, Double), sheet w: Double, _ h: Double) -> (x: Double, y: Double, width: Double, height: Double) {
        let ww = width / pointsPerMM / paperScale, hh = height / pointsPerMM / paperScale, k = min(1, w / ww, h / hh), a = ww * k, b = hh * k
        return (min(max(around.0 - a / 2, 0), w - a), min(max(around.1 - b / 2, 0), h - b), a, b)
    }
    /// Points that one metre of a wall takes in a view which its photo fills. The film is 43.27 mm from corner to corner; a phone's main camera sees as wide as 26 mm on it.
    static func pointsPerMetre(photo pw: Double, _ ph: Double, view w: Double, _ h: Double, metres: Double, lens: Double?) -> Double {
        guard pw > 0, ph > 0, metres > 0 else { return 0 }
        let f = lens.flatMap { (8...400).contains($0) ? $0 : nil } ?? 26, across = metres * 43.27 / f
        return max(w / pw, h / ph) * hypot(pw, ph) / across
    }
    /// From what the camera wrote into the photo.
    static func lens(_ properties: [String: Any]) -> Double? { ((properties["{Exif}"] as? [String: Any])?["FocalLenIn35mmFilm"] as? NSNumber)?.doubleValue }
}
