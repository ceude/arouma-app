import AroumaCore
import Foundation

/// The page of a print file.
struct PrintPage: Hashable, Sendable {
    /// Finished size in millimetres.
    let width: Double, height: Double
    /// Paper that is cut away on every side.
    let bleed: Double
    /// White edge, for printers that cannot print up to the edge.
    let margin: Double
    /// Bleed of the engine's own page.
    static let sheetBleed = 3.0

    init(width: Double, height: Double, bleed: Double, margin: Double) { self.width = width; self.height = height; self.bleed = bleed; self.margin = margin }
    /// `mural`: the wide wall painting, three to two.
    init(_ p: Paper, mural: Bool = false) {
        let small = p.width < 400
        self.init(width: mural ? 2100 : p.width, height: mural ? 1400 : p.height, bleed: small ? 0 : 3, margin: small ? 6 : 0)
    }

    /// Size of the picture on the page, without bleed. Sheets that differ from the paper by a few parts in a hundred are fitted exactly; nothing is cut off.
    func picture(sheet w: Double, _ h: Double) -> (width: Double, height: Double) {
        let a = width - 2 * margin, b = height - 2 * margin
        if margin == 0, abs((a / b) / (w / h) - 1) < 0.035 { return (a, b) }
        let k = min(a / w, b / h); return (w * k, h * k)
    }
    /// Pixels per millimetre of the sheet: 300 per inch on paper, but never more than 100 million pixels.
    func pixels(sheet w: Double, _ h: Double) -> Double {
        let p = picture(sheet: w, h), k = 300 / 25.4 * p.width / w
        return min(k, (100_000_000 / (w * h)).squareRoot())
    }

    enum Problem: Error { case unknownFile }

    /// Puts the engine's page on this page. The picture inside is copied byte by byte, so nothing is lost and little memory is used.
    func fit(_ from: URL, sheet w: Double, _ h: Double, to: URL) throws {
        let fm = FileManager.default
        guard let size = (try fm.attributesOfItem(atPath: from.path)[.size] as? NSNumber)?.intValue, size > 0 else { throw Problem.unknownFile }
        let input = try FileHandle(forReadingFrom: from); defer { try? input.close() }
        let head = try input.read(upToCount: 65536) ?? Data()
        guard let o3 = head.range(of: Data("\n3 0 obj".utf8))?.lowerBound, let o5 = head.range(of: Data("\n5 0 obj".utf8))?.lowerBound else { throw Problem.unknownFile }
        try input.seek(toOffset: UInt64(max(0, size - 4096)))
        let tail = try input.readToEnd() ?? Data(), tailAt = max(0, size - 4096)
        guard let x = tail.range(of: Data("\nxref\n".utf8), options: .backwards)?.lowerBound, let old = String(data: tail[x...], encoding: .isoLatin1) else { throw Problem.unknownFile }
        let xrefAt = tailAt + tail.distance(from: tail.startIndex, to: x) + 1
        // the table of places: lines of twenty characters after "0 n"
        let lines = old.split(separator: "\n").map(String.init)
        guard lines.count > 3, let n = Int(lines[1].split(separator: " ").last ?? ""), lines.count > n + 2, let trailer = old.range(of: "trailer"), let start = old.range(of: "startxref") else { throw Problem.unknownFile }
        var places = (0..<n).map { Int(lines[2 + $0].prefix(10)) ?? 0 }

        let u = 72 / 25.4, p = picture(sheet: w, h), b = bleed > 0 ? PrintPage.sheetBleed : 0
        func s(_ v: Double) -> String { String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), v) }
        // the picture with its bleed, laid in the middle of the page
        let kx = p.width / w, ky = p.height / h, pw = (w + 2 * b) * kx, ph = (h + 2 * b) * ky, W = width + 2 * bleed, H = height + 2 * bleed
        let box = "[0 0 \(s(W * u)) \(s(H * u))]", trim = "[\(s(bleed * u)) \(s(bleed * u)) \(s((W - bleed) * u)) \(s((H - bleed) * u))]"
        // where the picture is larger than the page with its bleed the page cuts it
        let content = "q \(s(pw * u)) 0 0 \(s(ph * u)) \(s((W - pw) / 2 * u)) \(s((H - ph) / 2 * u)) cm /P Do Q"
        var new = Data(head[head.startIndex...o3])
        places[3] = new.count
        new += Data("3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox \(box) /CropBox \(box) /BleedBox \(box) /TrimBox \(trim) /ArtBox \(trim) /Resources << /XObject << /P 5 0 R >> /ColorSpace << /C 7 0 R >> >> /Contents 4 0 R >>\nendobj\n".utf8)
        places[4] = new.count
        new += Data("4 0 obj\n<< /Length \(content.utf8.count) >>\nstream\n\(content)\nendstream\nendobj\n".utf8)
        let copyFrom = head.distance(from: head.startIndex, to: o5) + 1, shift = new.count - copyFrom
        for i in 5..<max(5, n) { places[i] += shift }

        let part = to.appendingPathExtension("part"); try? fm.removeItem(at: part); defer { try? fm.removeItem(at: part) }
        guard fm.createFile(atPath: part.path, contents: new) else { throw Problem.unknownFile }
        let out = try FileHandle(forWritingTo: part)
        do {
            try out.seekToEnd(); try input.seek(toOffset: UInt64(copyFrom))
            var left = xrefAt - copyFrom
            while left > 0 { guard let d = try input.read(upToCount: min(left, 1 << 20)), !d.isEmpty else { throw Problem.unknownFile }; try out.write(contentsOf: d); left -= d.count }
            var table = "xref\n0 \(n)\n0000000000 65535 f \n"
            for i in 1..<n { table += String(format: "%010d 00000 n \n", places[i]) }
            table += String(old[trailer.lowerBound..<start.lowerBound]) + "startxref\n\(xrefAt + shift)\n%%EOF\n"
            try out.write(contentsOf: Data(table.utf8)); try out.close()
        } catch { try? out.close(); throw error }
        try? fm.removeItem(at: to); try fm.moveItem(at: part, to: to)
    }
}
