import Foundation
#if canImport(ImageIO)
import CoreGraphics
import ImageIO
#endif

/// A picture in memory: RGBA, four bytes per pixel, rows from top to bottom without gaps.
struct Raster: Sendable, Equatable {
    let width: Int, height: Int
    var pixels: [UInt8]
    init(width: Int, height: Int, pixels: [UInt8]) { precondition(pixels.count == width * height * 4); self.width = width; self.height = height; self.pixels = pixels }
    init(width: Int, height: Int, colour: (UInt8, UInt8, UInt8) = (255, 255, 255)) {
        self.width = width; self.height = height
        pixels = [UInt8](repeating: 255, count: width * height * 4)
        pixels.withUnsafeMutableBufferPointer { p in for i in 0..<width * height { p[i * 4] = colour.0; p[i * 4 + 1] = colour.1; p[i * 4 + 2] = colour.2 } }
    }

    /// The same picture in half the size, used again and again for clean shrinking.
    func halved() -> Raster {
        let w = max(1, width / 2), h = max(1, height / 2)
        guard width >= 2, height >= 2 else { return self }
        var o = [UInt8](repeating: 255, count: w * h * 4)
        pixels.withUnsafeBufferPointer { s in
            o.withUnsafeMutableBufferPointer { d in
                for y in 0..<h { for x in 0..<w {
                    let a = (y * 2 * width + x * 2) * 4, b = a + width * 4, to = (y * w + x) * 4
                    for c in 0..<4 {
                        let upper = Int(s[a + c]) + Int(s[a + 4 + c]), lower = Int(s[b + c]) + Int(s[b + 4 + c])
                        d[to + c] = UInt8((upper + lower + 2) / 4)
                    }
                } }
            }
        }
        return Raster(width: w, height: h, pixels: o)
    }
}

#if canImport(ImageIO)
extension Raster {
    var cgImage: CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    init?(_ image: CGImage) {
        let w = image.width, h = image.height; var px = [UInt8](repeating: 255, count: w * h * 4)
        let ok = px.withUnsafeMutableBytes { b -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)); return true
        }
        guard ok else { return nil }
        self.init(width: w, height: h, pixels: px)
    }
    /// A picture file; `longest` makes it smaller while reading.
    init?(file u: URL, longest: Int? = nil) {
        guard let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
        if let longest {
            let o = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: longest, kCGImageSourceCreateThumbnailWithTransform: true] as [CFString: Any]
            guard let i = CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary) else { return nil }; self.init(i)
        } else { guard let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else { return nil }; self.init(i) }
    }
    /// Focal length of the camera that took the picture, as on 35 mm film.
    static func lens(file u: URL) -> Double? { CGImageSourceCreateWithURL(u as CFURL, nil).flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [String: Any] }.flatMap(TrueSize.lens) }
    func writeJPEG(quality: Double, to u: URL) throws {
        guard let i = cgImage, let d = CGImageDestinationCreateWithURL(u as CFURL, "public.jpeg" as CFString, 1, nil) else { throw ArtProblem.engine("jpeg") }
        CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(d) else { throw ArtProblem.engine("jpeg") }
    }
}
#else
extension Raster { static func lens(file u: URL) -> Double? { nil }; func writeJPEG(quality: Double, to u: URL) throws { throw ArtProblem.noEngine } }
#endif

/// One of the approved room pictures: where the sheet hangs in it and how the light falls there.
struct Room: Decodable, Sendable {
    /// Corners of the sheet in pixels of the picture: top left, top right, bottom right, bottom left.
    let corners: [[Double]]
    /// White in the light picture stands for this factor.
    let light: Double
    let width: Int, height: Int

    static func all(_ data: Data) throws -> [String: Room] { try JSONDecoder().decode([String: Room].self, from: data) }

    /// Hangs the artwork in the room: every pixel inside the four corners is taken from the artwork and shaded like the sheet that hung there before.
    func hang(_ art: Raster, in room: Raster, light map: Raster) -> Raster {
        guard corners.count == 4, let back = Homography(from: corners.map { ($0[0], $0[1]) }) else { return room }
        var levels = [art]
        let span = max(hypot(corners[1][0] - corners[0][0], corners[1][1] - corners[0][1]), hypot(corners[2][0] - corners[3][0], corners[2][1] - corners[3][1]))
        while Double(levels.last!.width) > span * 2, levels.last!.width > 8 { levels.append(levels.last!.halved()) }
        let a = levels.last!, aw = Double(a.width), ah = Double(a.height), lw = Double(map.width), lh = Double(map.height)
        let xs = corners.map { $0[0] }, ys = corners.map { $0[1] }
        let x0 = max(0, Int(xs.min()!.rounded(.down)) - 1), x1 = min(room.width - 1, Int(xs.max()!.rounded(.up)) + 1), y0 = max(0, Int(ys.min()!.rounded(.down)) - 1), y1 = min(room.height - 1, Int(ys.max()!.rounded(.up)) + 1)
        guard x0 <= x1, y0 <= y1 else { return room }
        var out = room
        out.pixels.withUnsafeMutableBufferPointer { o in a.pixels.withUnsafeBufferPointer { s in map.pixels.withUnsafeBufferPointer { m in
            func sample(_ p: UnsafeBufferPointer<UInt8>, _ w: Int, _ h: Int, _ x: Double, _ y: Double) -> (Double, Double, Double) {
                let fx = min(max(x - 0.5, 0), Double(w - 1)), fy = min(max(y - 0.5, 0), Double(h - 1)), ix = min(Int(fx), max(w - 2, 0)), iy = min(Int(fy), max(h - 2, 0)), tx = fx - Double(ix), ty = fy - Double(iy)
                let i = (iy * w + ix) * 4, r = w > 1 ? 4 : 0, b = h > 1 ? w * 4 : 0
                func v(_ c: Int) -> Double { (Double(p[i + c]) * (1 - tx) + Double(p[i + r + c]) * tx) * (1 - ty) + (Double(p[i + b + c]) * (1 - tx) + Double(p[i + b + r + c]) * tx) * ty }
                return (v(0), v(1), v(2))
            }
            for y in y0...y1 { for x in x0...x1 {
                // four points per pixel keep the edge of the sheet clean
                var c = (0.0, 0.0, 0.0), n = 0.0
                for (dx, dy) in [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)] {
                    guard let (u, v) = back.unit(Double(x) + dx, Double(y) + dy), u >= 0, u <= 1, v >= 0, v <= 1 else { continue }
                    let p = sample(s, a.width, a.height, u * aw, v * ah), l = sample(m, map.width, map.height, u * lw, v * lh)
                    c.0 += p.0 * l.0; c.1 += p.1 * l.1; c.2 += p.2 * l.2; n += 1
                }
                guard n > 0 else { continue }
                let i = (y * out.width + x) * 4, k = light / 255 / n, w = n / 4
                func put(_ j: Int, _ v: Double) { o[i + j] = UInt8(min(255, max(0, v * k * w + Double(o[i + j]) * (1 - w))).rounded()) }
                put(0, c.0); put(1, c.1); put(2, c.2)
            } }
        } } }
        return out
    }
}

/// Finds for a point inside four corners its place on the flat sheet, 0…1 in both directions.
struct Homography {
    private let m: [Double]
    init?(from q: [(Double, Double)]) {
        // unit square → corners
        let (x0, y0) = q[0], (x1, y1) = q[1], (x2, y2) = q[2], (x3, y3) = q[3]
        let sx = x0 - x1 + x2 - x3, sy = y0 - y1 + y2 - y3, dx1 = x1 - x2, dx2 = x3 - x2, dy1 = y1 - y2, dy2 = y3 - y2, d = dx1 * dy2 - dx2 * dy1
        guard abs(d) > 1e-9 else { return nil }
        let g = (sx * dy2 - dx2 * sy) / d, h = (dx1 * sy - sx * dy1) / d
        let a = x1 - x0 + g * x1, b = x3 - x0 + h * x3, c = x0, e = y1 - y0 + g * y1, f = y3 - y0 + h * y3, i = y0
        // the way back
        m = [f - i * h, c * h - b, b * i - c * f, i * g - e, a - c * g, c * e - a * i, e * h - f * g, b * g - a * h, a * f - b * e]
    }
    func unit(_ x: Double, _ y: Double) -> (Double, Double)? {
        let w = m[6] * x + m[7] * y + m[8]; guard abs(w) > 1e-12 else { return nil }
        return ((m[0] * x + m[1] * y + m[2]) / w, (m[3] * x + m[4] * y + m[5]) / w)
    }
}

/// The artwork as background of a phone: whole, with quiet room above for the clock.
enum Wallpaper {
    /// Pixels of the artwork that fit a screen of this size, and where they go.
    static func place(screen w: Int, _ h: Int, art aw: Double, _ ah: Double) -> (x: Int, y: Int, width: Int, height: Int) {
        let k = min(Double(w) * 0.84 / aw, Double(h) * 0.62 / ah), pw = Int((aw * k).rounded()), ph = Int((ah * k).rounded())
        return ((w - pw) / 2, Int((Double(h) * 0.62 - Double(ph) / 2).rounded()), pw, ph)
    }
    static func compose(screen w: Int, _ h: Int, art: Raster) -> Raster {
        let p = place(screen: w, h, art: Double(art.width), Double(art.height))
        var o = Raster(width: w, height: h, colour: (14, 37, 29))
        let line = max(2, w / 390), gap = max(4, w / 60)
        func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: (UInt8, UInt8, UInt8)) {
            for y in max(0, y0)..<min(h, y1) { for x in max(0, x0)..<min(w, x1) { let i = (y * w + x) * 4; o.pixels[i] = c.0; o.pixels[i + 1] = c.1; o.pixels[i + 2] = c.2 } }
        }
        // a thin gold line around the sheet
        rect(p.x - gap - line, p.y - gap - line, p.x + art.width + gap + line, p.y + art.height + gap + line, (169, 138, 76))
        rect(p.x - gap, p.y - gap, p.x + art.width + gap, p.y + art.height + gap, (14, 37, 29))
        for y in 0..<art.height where p.y + y >= 0 && p.y + y < h {
            for x in 0..<art.width where p.x + x >= 0 && p.x + x < w {
                let i = ((p.y + y) * w + p.x + x) * 4, j = (y * art.width + x) * 4
                o.pixels[i] = art.pixels[j]; o.pixels[i + 1] = art.pixels[j + 1]; o.pixels[i + 2] = art.pixels[j + 2]
            }
        }
        return o
    }
}
