import Foundation

/// The line icons of the app on a field of 24 × 24, drawn for a page that reads from right to left.
enum Icon: String, CaseIterable, Sendable {
    case list = "M4 6h11M4 12h11M4 18h11M19.5 6h.01M19.5 12h.01M19.5 18h.01"
    case globe = "M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0zM3.5 12h17M12 3.5c3 2.6 3.6 5.5 3.6 8.5s-.6 5.9-3.6 8.5c-3-2.6-3.6-5.5-3.6-8.5S9 6.100 12 3.500z"
    case fwd = "M15 5l-7 7 7 7"
    case undo = "M8.500 5L4 9.500 8.500 14M4.500 9.500H14a5.500 5.500 0 010 11h-3"
    case gear = "M12.2 2h-.4a2 2 0 00-2 2v.2a2 2 0 01-1 1.7l-.4.3a2 2 0 01-2 0l-.2-.1a2 2 0 00-2.7.7l-.2.4a2 2 0 00.7 2.7l.2.1a2 2 0 011 1.7v.6a2 2 0 01-1 1.7l-.2.1a2 2 0 00-.7 2.7l.2.4a2 2 0 002.7.7l.2-.1a2 2 0 012 0l.4.3a2 2 0 011 1.7v.2a2 2 0 002 2h.4a2 2 0 002-2v-.2a2 2 0 011-1.7l.4-.3a2 2 0 012 0l.2.1a2 2 0 002.7-.7l.2-.4a2 2 0 00-.7-2.7l-.2-.1a2 2 0 01-1-1.7v-.6a2 2 0 011-1.7l.2-.1a2 2 0 00.7-2.7l-.2-.4a2 2 0 00-2.7-.7l-.2.1a2 2 0 01-2 0l-.4-.3a2 2 0 01-1-1.7V4a2 2 0 00-2-2zM9 12a3 3 0 1 0 6 0a3 3 0 1 0 -6 0z"
    case back = "M9 5l7 7-7 7"
    case search = "M4.5 11a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0 -13 0zM16 16l4.5 4.5"
    case plus = "M12 5v14M5 12h14"
    case share = "M12 15V4M8 7.5L12 3.5l4 4M5 12v7.5h14V12"
    case up = "M12 19.5V5M5.5 11.5L12 5l6.500 6.500"
    case down = "M5 8.5l7 7 7-7"
    case fold = "M5 15.5l7-7 7 7"
    case check = "M5 12.5l4.5 4.5L19 7.5"
    case grip = "M5 9h14M5 15h14"
    case mic = "M12 3.5h0a3 3 0 0 1 3 3v5a3 3 0 0 1 -3 3h-0a3 3 0 0 1 -3 -3v-5a3 3 0 0 1 3 -3zM5.5 11.5a6.5 6.5 0 0013 0M12 18v3"
    case sheet = "M6 4h12a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-12a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2zM4 10h16M4 15h16M10 4v16"
    case paste = "M7.5 5h9a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-9a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2zM9 5V3.5h6V5M9 11h6M9 15h4"
    case leaf = "M12 21v-5M12 16C6 14 5 8 12 3c7 5 6 11 0 13zM12 16V8"
    case frame = "M5 3.5h14a1 1 0 0 1 1 1v15a1 1 0 0 1 -1 1h-14a1 1 0 0 1 -1 -1v-15a1 1 0 0 1 1 -1zM7.5 7h9v10h-9v-10z"
    case file = "M6 3.5h8l4 4v13H6zM14 3.5v4h4"
    case print = "M7 9V4h10v5M7 17H4.5V9h15v8H17M7 14h10v6H7z"
    case phone = "M9.2 3h5.6a2.2 2.2 0 0 1 2.2 2.2v13.6a2.2 2.2 0 0 1 -2.2 2.2h-5.6a2.2 2.2 0 0 1 -2.2 -2.2v-13.6a2.2 2.2 0 0 1 2.2 -2.2zM11 18h2"
    case chat = "M4 5h16v11H11l-4.5 4V16H4z"
    case close = "M6 6l12 12M18 6L6 18"
    case cam = "M4 8h3.5L9 5.5h6L16.5 8H20v11H4zM8.6 13a3.4 3.4 0 1 0 6.8 0a3.4 3.4 0 1 0 -6.8 0z"
    case pen = "M4 20l1-4L16 5l3 3L8 19z"
    case more = "M6 12h.01M12 12h.01M18 12h.01"

    /// These point somewhere and are turned around when the page reads from left to right.
    var turns: Bool { [.back, .fwd, .list].contains(self) }
}

/// Reads the drawing commands of an SVG path. Arcs become curves.
enum VectorPath {
    enum Step: Equatable, Sendable { case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close }

    static func read(_ s: String) -> [Step] {
        let c = Array(s.utf8); var i = 0, out: [Step] = [], x = 0.0, y = 0.0, sx = 0.0, sy = 0.0, kx = 0.0, ky = 0.0, command: UInt8 = 0, before: UInt8 = 0
        func isNumber(_ b: UInt8) -> Bool { (48...57).contains(b) || b == 45 || b == 46 || b == 43 }
        func skip() { while i < c.count, c[i] == 32 || c[i] == 44 || c[i] == 10 { i += 1 } }
        func number() -> Double {
            skip(); let a = i; var dot = false
            if i < c.count, c[i] == 45 || c[i] == 43 { i += 1 }
            while i < c.count { if c[i] == 46 { if dot { break }; dot = true } else if !(48...57).contains(c[i]) { break }; i += 1 }
            return Double(String(decoding: c[a..<i], as: UTF8.self)) ?? 0
        }
        func flag() -> Bool { skip(); defer { i += 1 }; return i < c.count && c[i] == 49 }
        while true {
            skip(); guard i < c.count else { break }
            if !isNumber(c[i]) { command = c[i]; i += 1 } else if command == 77 { command = 76 } else if command == 109 { command = 108 }
            let own = command >= 97, ox = own ? x : 0, oy = own ? y : 0
            switch command & 0xDF {
            case 77: x = ox + number(); y = oy + number(); sx = x; sy = y; out.append(.move(x, y))
            case 76: x = ox + number(); y = oy + number(); out.append(.line(x, y))
            case 72: x = ox + number(); out.append(.line(x, y))
            case 86: y = oy + number(); out.append(.line(x, y))
            case 67, 83:
                var a = x, b = y
                if command & 0xDF == 67 { a = ox + number(); b = oy + number() } else if before & 0xDF == 67 || before & 0xDF == 83 { a = 2 * x - kx; b = 2 * y - ky }
                kx = ox + number(); ky = oy + number(); x = ox + number(); y = oy + number(); out.append(.curve(a, b, kx, ky, x, y))
            case 65:
                let rx = number(), ry = number(); _ = number(); let large = flag(), sweep = flag(), tx = ox + number(), ty = oy + number()
                out += arc(x, y, rx, ry, large, sweep, tx, ty); x = tx; y = ty
            case 90: x = sx; y = sy; out.append(.close)
            default: return out
            }
            before = command
        }
        return out
    }
    /// An upright arc as curves of at most a quarter turn.
    private static func arc(_ x0: Double, _ y0: Double, _ a: Double, _ b: Double, _ large: Bool, _ sweep: Bool, _ x1: Double, _ y1: Double) -> [Step] {
        guard a > 0, b > 0, x0 != x1 || y0 != y1 else { return [.line(x1, y1)] }
        let hx = (x0 - x1) / 2, hy = (y0 - y1) / 2, l = hx * hx / (a * a) + hy * hy / (b * b), k = max(1, l.squareRoot()), rx = a * k, ry = b * k
        let u = hx * hx / (rx * rx) + hy * hy / (ry * ry), f = (max(0, 1 / u - 1)).squareRoot() * (large == sweep ? -1 : 1)
        let cx = f * rx * hy / ry + (x0 + x1) / 2, cy = -f * ry * hx / rx + (y0 + y1) / 2
        let from = atan2((y0 - cy) / ry, (x0 - cx) / rx); var turn = atan2((y1 - cy) / ry, (x1 - cx) / rx) - from
        if sweep, turn < 0 { turn += 2 * .pi } else if !sweep, turn > 0 { turn -= 2 * .pi }
        let n = Int((abs(turn) / (.pi / 2) - 1e-9).rounded(.up)), d = turn / Double(max(n, 1)), t = 4 / 3 * tan(d / 4)
        return (0..<max(n, 1)).map { i in
            let p = from + Double(i) * d, q = p + d, ax = cos(p), ay = sin(p), bx = cos(q), by = sin(q)
            return .curve(cx + rx * (ax - t * ay), cy + ry * (ay + t * ax), cx + rx * (bx + t * by), cy + ry * (by - t * bx), cx + rx * bx, cy + ry * by)
        }
    }
}
