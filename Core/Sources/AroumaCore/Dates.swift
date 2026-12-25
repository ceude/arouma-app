import Foundation

/// A date of birth or death as people know it: often only a year, often "about".
public struct LifeDate: Codable, Hashable, Sendable {
    public enum Calendar: String, Codable, Sendable { case hijri, gregorian }
    public var calendar: Calendar
    public var year: Int
    public var month: Int?
    public var day: Int?
    /// «نحو 1340هـ»
    public var about: Bool

    public init(_ calendar: Calendar, _ year: Int, _ month: Int? = nil, _ day: Int? = nil, about: Bool = false) {
        self.calendar = calendar; self.year = year
        self.month = month.flatMap { (1...12).contains($0) ? $0 : nil }
        self.day = self.month == nil ? nil : day.flatMap { (1...31).contains($0) ? $0 : nil }
        self.about = about
    }
    enum CodingKeys: String, CodingKey { case calendar, year, month, day, about }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(try c.decodeIfPresent(Calendar.self, forKey: .calendar) ?? .hijri, try c.decode(Int.self, forKey: .year), try c.decodeIfPresent(Int.self, forKey: .month), try c.decodeIfPresent(Int.self, forKey: .day), about: try c.decodeIfPresent(Bool.self, forKey: .about) ?? false)
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(calendar, forKey: .calendar); try c.encode(year, forKey: .year); try c.encodeIfPresent(month, forKey: .month); try c.encodeIfPresent(day, forKey: .day); if about { try c.encode(about, forKey: .about) }
    }

    /// The same date in the other calendar. A bare year has no single partner year: the later half of the year is taken and the result is marked "about".
    public var other: LifeDate {
        let to: Calendar = calendar == .hijri ? .gregorian : .hijri
        if let m = month {
            let n = calendar == .hijri ? Hijri.dayNumber(year, m, day ?? 15) : Hijri.gregorianDayNumber(year, m, day ?? 15)
            let (y, mm, dd) = to == .hijri ? Hijri.date(dayNumber: n) : Hijri.gregorian(dayNumber: n)
            return day == nil ? LifeDate(to, y, mm, nil, about: true) : LifeDate(to, y, mm, dd, about: about)
        }
        let n = calendar == .hijri ? Hijri.dayNumber(year, 7, 1) : Hijri.gregorianDayNumber(year, 7, 1)
        return LifeDate(to, to == .hijri ? Hijri.date(dayNumber: n).0 : Hijri.gregorian(dayNumber: n).0, about: true)
    }

    /// Comparable value (days). Used only to order and to check.
    public var approximateDay: Int { calendar == .hijri ? Hijri.dayNumber(year, month ?? 7, day ?? 1) : Hijri.gregorianDayNumber(year, month ?? 7, day ?? 1) }

    /// «12 رجب 1375هـ», «نحو 1340هـ», "24 Şubat 1956", "about 1920"
    public func text(_ l: Language, digits: Digits = .western) -> String {
        var s = ""
        let name = month.map { calendar == .hijri ? Hijri.monthName($0, l) : Hijri.gregorianMonthName($0, l) }
        switch l {
        case .ar:
            if let d = day { s += digits.string(d) + " " }
            if let n = name { s += n + " " }
            s += digits.string(year) + (calendar == .hijri ? "هـ" : "م")
            return about ? "نحو " + s : s
        case .tr:
            if let d = day { s += "\(d) " }
            if let n = name { s += n + " " }
            s += "\(year)"
            if name == nil && calendar == .hijri { s = "hicri " + s }
            return about ? s + " civarı" : s
        case .en:
            if let d = day { s += "\(d) " }
            if let n = name { s += n + " " }
            s += "\(year)"
            if name == nil && calendar == .hijri { s += " AH" }
            return about ? "about " + s : s
        }
    }

    /// Reads what people type: 1402هـ, 1982, نحو 1340هـ, 12 رجب 1375هـ, 12/7/1375, 1956-02-24, 18 Ekim 2023, 1920 civarı. Nil when there is no usable year.
    /// Turkish and Arabic dates are day-month-year.
    public static func parse(_ raw: String) -> LifeDate? {
        let p = Letters.plain(raw).replacingOccurrences(of: "\u{0640}", with: "")
        var numbers: [(value: Int, length: Int)] = [], letters: [String] = [], cur = "", isNum = false
        func flush() { guard !cur.isEmpty else { return }; if isNum { if cur.utf8.count <= 4 { numbers.append((Int(cur)!, cur.utf8.count)) } else if cur.utf8.count == 8, let v = Int(cur) { numbers += [(v / 10000, 4), (v / 100 % 100, 2), (v % 100, 2)] } else { numbers.append((-1, cur.utf8.count)) } } else { letters.append(contentsOf: Letters.words(cur)) }; cur = "" }
        for c in p {
            if c.isASCII, c.isNumber { if !isNum { flush() }; isNum = true; cur.append(c) }
            else if c.isLetter { if isNum { flush() }; isNum = false; cur.append(c) }
            else { flush() }
        }
        flush()
        guard numbers.count <= 3, !numbers.contains(where: { $0.value < 0 }) else { return nil }         // more: a telephone number
        guard let yi = numbers.firstIndex(where: { $0.length == 4 && (1000...2200).contains($0.value) }) ?? numbers.firstIndex(where: { $0.length == 3 && $0.value >= 600 }) else { return nil }
        let year = numbers[yi].value; var rest = numbers; rest.remove(at: yi)
        var cal: Calendar?
        var about = false, month: Int?
        for (i, w) in letters.enumerated() {
            if ["ه", "هجري", "هجريه", "هجرى", "للهجره", "hicri", "h", "ah", "hijri"].contains(w) { cal = .hijri }
            else if ["م", "ميلادي", "ميلاديه", "miladi", "ad", "ce", "gregorian"].contains(w) { cal = .gregorian }
            else if ["نحو", "حوالي", "تقريبا", "قرابه", "قريب", "حدود", "civari", "civarinda", "yaklasik", "dolaylari", "about", "around", "circa", "ca", "c", "approx", "approximately", "tahminen"].contains(w) { about = true }
            else if month == nil {
                let two = i + 1 < letters.count ? w + letters[i + 1] : "", three = i + 2 < letters.count ? two + letters[i + 2] : ""          // Rabi al-Awwal
                if let m = Hijri.monthNumbers[three] ?? Hijri.monthNumbers[two] ?? Hijri.monthNumbers[w] { month = m.0; if cal == nil { cal = m.1 } }
            }
        }
        if p.contains("~") { about = true }
        if numbers.count == 1, year < 1000, cal == nil { return nil }
        let c = cal ?? (year < 1600 ? .hijri : .gregorian)
        var day: Int?
        if month != nil { day = rest.first(where: { (1...31).contains($0.value) })?.value }
        else if rest.count >= 2 {
            let (a, b) = (rest[0].value, rest[1].value)
            if yi == 0 { month = a; day = b }                       // 1956-02-24
            else if b > 12, a <= 12 { month = a; day = b }          // 02/24/1956
            else { day = a; month = b }
            if !(1...12).contains(month!) || !(1...31).contains(day!) { month = nil; day = nil }
        }
        return LifeDate(c, year, month, day, about: about)
    }
}

/// Umm al-Qura calendar without the system calendar: quick and the same on every device. Outside 1300-1600 AH the arithmetic calendar is used.
public enum Hijri {
    private static let starts: [Int] = {
        var a = [HijriTable.firstDay]; a.reserveCapacity(HijriTable.months.count + 1)
        for bits in HijriTable.months { a.append(a.last! + 29 * 12 + bits.nonzeroBitCount) }
        return a
    }()
    private static func length(_ bits: UInt16, _ month: Int) -> Int { bits & (1 << (month - 1)) != 0 ? 30 : 29 }

    private static func civil(_ y: Int, _ m: Int, _ d: Int) -> Int { d + (59 * (m - 1) + 1) / 2 + (y - 1) * 354 + floorDiv(3 + 11 * y, 30) + 1948439 - 2440588 }
    private static func floorDiv(_ a: Int, _ b: Int) -> Int { a >= 0 ? a / b : -((-a + b - 1) / b) }

    /// Days since 1 January 1970.
    public static func dayNumber(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let i = y - HijriTable.firstYear
        guard HijriTable.months.indices.contains(i) else { return civil(y, m, d) }
        let bits = HijriTable.months[i]
        return starts[i] + (1..<max(1, m)).reduce(0) { $0 + length(bits, $1) } + min(d, length(bits, m)) - 1
    }
    public static func date(dayNumber n: Int) -> (year: Int, month: Int, day: Int) {
        if n >= starts[0], n < starts.last! {
            var lo = 0, hi = starts.count - 1
            while hi - lo > 1 { let mid = (lo + hi) / 2; if starts[mid] <= n { lo = mid } else { hi = mid } }
            var left = n - starts[lo], m = 1; let bits = HijriTable.months[lo]
            while left >= length(bits, m) { left -= length(bits, m); m += 1 }
            return (HijriTable.firstYear + lo, m, left + 1)
        }
        var y = floorDiv(30 * (n + 2440588 - 1948439) + 10646, 10631)
        while civil(y, 1, 1) > n { y -= 1 }
        while civil(y + 1, 1, 1) <= n { y += 1 }
        var m = 12; while m > 1, civil(y, m, 1) > n { m -= 1 }
        return (y, m, n - civil(y, m, 1) + 1)
    }
    public static func gregorianDayNumber(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let yy = m <= 2 ? y - 1 : y, era = floorDiv(yy, 400), yoe = yy - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
    }
    public static func gregorian(dayNumber n: Int) -> (year: Int, month: Int, day: Int) {
        let z = n + 719468, era = floorDiv(z, 146097), doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365, doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, doy - (153 * mp + 2) / 5 + 1)
    }
    /// Day number of a moment in a time zone.
    public static func dayNumber(of date: Date, in zone: TimeZone = .current) -> Int { Int(((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86400).rounded(.down)) }
    /// The moment in both calendars.
    public static func both(_ date: Date, in zone: TimeZone = .current) -> (hijri: LifeDate, gregorian: LifeDate) {
        let n = dayNumber(of: date, in: zone), h = Hijri.date(dayNumber: n), g = gregorian(dayNumber: n)
        return (LifeDate(.hijri, h.year, h.month, h.day), LifeDate(.gregorian, g.year, g.month, g.day))
    }

    private static let hijriNames: [Text3] = [
        Text3(ar: "محرم", tr: "Muharrem", en: "Muharram"), Text3(ar: "صفر", tr: "Safer", en: "Safar"), Text3(ar: "ربيع الأول", tr: "Rebiülevvel", en: "Rabi al-Awwal"), Text3(ar: "ربيع الآخر", tr: "Rebiülahir", en: "Rabi al-Akhir"),
        Text3(ar: "جمادى الأولى", tr: "Cemaziyelevvel", en: "Jumada al-Ula"), Text3(ar: "جمادى الآخرة", tr: "Cemaziyelahir", en: "Jumada al-Akhirah"), Text3(ar: "رجب", tr: "Recep", en: "Rajab"), Text3(ar: "شعبان", tr: "Şaban", en: "Shaban"),
        Text3(ar: "رمضان", tr: "Ramazan", en: "Ramadan"), Text3(ar: "شوال", tr: "Şevval", en: "Shawwal"), Text3(ar: "ذو القعدة", tr: "Zilkade", en: "Dhu al-Qadah"), Text3(ar: "ذو الحجة", tr: "Zilhicce", en: "Dhu al-Hijjah")]
    private static let gregorianNames: [Text3] = [
        Text3(ar: "يناير", tr: "Ocak", en: "January"), Text3(ar: "فبراير", tr: "Şubat", en: "February"), Text3(ar: "مارس", tr: "Mart", en: "March"), Text3(ar: "أبريل", tr: "Nisan", en: "April"),
        Text3(ar: "مايو", tr: "Mayıs", en: "May"), Text3(ar: "يونيو", tr: "Haziran", en: "June"), Text3(ar: "يوليو", tr: "Temmuz", en: "July"), Text3(ar: "أغسطس", tr: "Ağustos", en: "August"),
        Text3(ar: "سبتمبر", tr: "Eylül", en: "September"), Text3(ar: "أكتوبر", tr: "Ekim", en: "October"), Text3(ar: "نوفمبر", tr: "Kasım", en: "November"), Text3(ar: "ديسمبر", tr: "Aralık", en: "December")]
    public static func monthName(_ m: Int, _ l: Language) -> String { hijriNames[min(max(m, 1), 12) - 1][l] }
    public static func gregorianMonthName(_ m: Int, _ l: Language) -> String { gregorianNames[min(max(m, 1), 12) - 1][l] }
    /// After a preposition: «في ذي القعدة».
    static func monthAfterIn(_ m: Int) -> String { m == 11 ? "ذي القعدة" : m == 12 ? "ذي الحجة" : monthName(m, .ar) }

    /// Folded month names (two words joined) in all spellings people use.
    static let monthNumbers: [String: (Int, LifeDate.Calendar)] = {
        var d: [String: (Int, LifeDate.Calendar)] = [:]
        func add(_ names: [Text3], _ c: LifeDate.Calendar) { for (i, t) in names.enumerated() { for s in [t.ar, t.tr, t.en] { d[Letters.words(s).joined()] = (i + 1, c) } } }
        add(hijriNames, .hijri); add(gregorianNames, .gregorian)
        for (s, m) in [("المحرم", 1), ("ربيع اول", 3), ("ربيع 1", 3), ("ربيع الثاني", 4), ("ربيع ثاني", 4), ("ربيع آخر", 4), ("جماد الأول", 5), ("جمادى الأول", 5), ("جماد أول", 5), ("جماد الأولى", 5), ("جماد الثاني", 6), ("جمادى الثاني", 6), ("جمادى الثانية", 6), ("جماد ثاني", 6), ("جمادى الآخر", 6), ("جماد الآخر", 6), ("ذي القعدة", 11), ("ذوالقعدة", 11), ("القعدة", 11), ("ذي الحجة", 12), ("الحجة", 12),
                       ("Receb", 7), ("Rebiülevvel", 3), ("Rebîülâhir", 4), ("Rebiulahir", 4), ("Safer", 2), ("Dhul Qidah", 11), ("Dhul Hijjah", 12), ("Shaaban", 8), ("Ramadhan", 9)] { d[Letters.words(s).joined()] = (m, .hijri) }
        for (s, m) in [("كانون الثاني", 1), ("شباط", 2), ("آذار", 3), ("نيسان", 4), ("أيار", 5), ("حزيران", 6), ("تموز", 7), ("آب", 8), ("أيلول", 9), ("تشرين الأول", 10), ("تشرين الثاني", 11), ("كانون الأول", 12), ("ابريل", 4), ("اغسطس", 8),
                       ("jan", 1), ("feb", 2), ("mar", 3), ("apr", 4), ("jun", 6), ("jul", 7), ("aug", 8), ("sep", 9), ("sept", 9), ("oct", 10), ("nov", 11), ("dec", 12)] { d[Letters.words(s).joined()] = (m, .gregorian) }
        return d
    }()
}
