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

    /// Reads what people type: 1402هـ, 1982, نحو 1340هـ, 12 رجب 1375هـ, 12/7/1375, 1956-02-24, 18 Ekim 2023, 1920 civarı, 3.1954, «١٣٧٢هـ - ١٩٥٣م», «بين 1350 و1355», "12 Mart 1340 (rumi)". Nil when there is no usable year.
    /// Turkish and Arabic dates are day-month-year. `turkish`: a bare year from 1255 to 1341 is the one on an old identity card (Rumi). A Rumi date is kept as the Gregorian one.
    public static func parse(_ raw: String, turkish: Bool = false) -> LifeDate? { read(raw, turkish, strict: false) }
    /// The same for a field that holds nothing but one date: nil also when a number would be left over, so that nothing is dropped in silence.
    public static func typed(_ raw: String, _ l: Language) -> LifeDate? { read(raw, l == .tr, strict: true) }

    /// A number, a word or a sign of the text.
    private struct Piece { var value = -1, length = 0, word = "", sign: Character?; var isYear: Bool { length == 4 && (1000...2200).contains(value) || length == 3 && value >= 600 } }
    private static func read(_ raw: String, _ turkish: Bool, strict: Bool) -> LifeDate? {
        let p = Letters.plain(raw).replacingOccurrences(of: "\u{0640}", with: "")
        var t: [Piece] = [], cur = "", isNum = false
        func flush() {
            guard !cur.isEmpty else { return }; defer { cur = "" }
            guard isNum else { t += Letters.words(cur).map { Piece(word: $0) }; return }
            guard cur.utf8.count == 8, let v = Int(cur) else { t.append(Piece(value: cur.utf8.count <= 4 ? Int(cur)! : -2, length: cur.utf8.count)); return }
            // 19560224, 14031405
            let iso = (1200...2200).contains(v / 10000) && (1...12).contains(v / 100 % 100) && (1...31).contains(v % 100)
            t += (iso ? [(v / 10000, 4), (v / 100 % 100, 2), (v % 100, 2)] : [(v / 1_000_000, 2), (v / 10000 % 100, 2), (v % 10000, 4)]).map { Piece(value: $0.0, length: $0.1) }
        }
        for c in p {
            if c.isASCII, c.isNumber { if !isNum { flush() }; isNum = true; cur.append(c) }
            else if c.isLetter { if isNum { flush() }; isNum = false; cur.append(c) }
            else { flush(); if !c.isWhitespace { t.append(Piece(sign: c)) } }
        }
        flush()
        let numbers = t.filter { $0.length > 0 }, years = t.indices.filter { t[$0].isYear }
        guard numbers.count <= 6, !numbers.contains(where: { $0.value < 0 }) else { return nil }         // more: a telephone number
        guard years.count == 2 else { return numbers.count <= 3 ? one(t[...], turkish, strict) : nil }
        // two years: the same day in both calendars, or a span. Cut so that each half has its own era word, with the year first or last
        var pairs: [(LifeDate, LifeDate)] = []
        for cut in (years[0] + 1)...years[1] {
            func half(_ h: ArraySlice<Piece>) -> LifeDate? { let n = h.filter { $0.length > 0 }; return n.count <= 3 && (n.first!.isYear || n.last!.isYear) ? one(h, turkish, true) : nil }
            if let a = half(t[..<cut]), let b = half(t[cut...]) { pairs.append((a, b)) }
        }
        func detail(_ d: LifeDate) -> Int { d.day != nil ? 2 : d.month != nil ? 1 : 0 }
        let same = pairs.filter { $0.calendar != $1.calendar && abs($0.approximateDay - $1.approximateDay) <= 400 }
        // the more exact one, otherwise the first that was typed
        if let b = same.max(by: { detail($0.0) + detail($0.1) < detail($1.0) + detail($1.1) }) { var d = detail(b.1) > detail(b.0) ? b.1 : b.0; d.about = b.0.about || b.1.about; return d }
        if let (a, b) = pairs.first(where: { $0.calendar == $1.calendar }), abs(b.year - a.year) <= 15 { return LifeDate(a.calendar, abs(b.year - a.year) <= 2 ? min(a.year, b.year) : (a.year + b.year) / 2, about: true) }
        // born and died in one cell, or two years that contradict each other
        return strict ? nil : pairs.first?.0
    }
    /// One date with one year.
    private static func one(_ t: ArraySlice<Piece>, _ turkish: Bool, _ strict: Bool) -> LifeDate? {
        let at = t.indices.filter { t[$0].length > 0 }, words = t.filter { !$0.word.isEmpty }.map(\.word)
        var cal: Calendar?, rumi = false, about = t.contains { $0.sign == "~" || $0.sign == "?" || $0.sign == "؟" }, month: Int?, named: Calendar?, solar = false
        for (i, w) in words.enumerated() {
            let was = cal
            if ["ه", "هجري", "هجريه", "هجرى", "للهجره", "hicri", "h", "ah", "hijri"].contains(w) { cal = .hijri }
            else if ["م", "ميلادي", "ميلاديه", "miladi", "m", "ad", "ce", "gregorian"].contains(w) { cal = .gregorian }
            else if ["rumi", "r", "رومي", "روميه"].contains(w) { rumi = true }
            else if aboutWords.contains(w) { about = true }
            else if month == nil {
                let two = i + 1 < words.count ? w + words[i + 1] : "", three = i + 2 < words.count ? two + words[i + 2] : ""          // Rabi al-Awwal
                if let k = [three, two, w].first(where: { Hijri.monthNumbers[$0] != nil }), let m = Hijri.monthNumbers[k] { month = m.0; named = m.1; solar = Hijri.turkishMonths.contains(k); if cal == nil { cal = m.1 } }
            }
            if let was, let now = cal, was != now, month == nil { return nil }          // «1372هـ م»: not one date
        }
        if let named, named != cal { if strict { return nil }; cal = named }          // «12 رجب 1375م»
        guard !at.isEmpty, at.count <= 3 else { return nil }
        // «٧٢هـ», "24.02.56": the last century, if this one has not come so far yet
        var year = 0, yi = at.firstIndex { t[$0].isYear && t[$0].length == 4 } ?? at.firstIndex { t[$0].isYear }
        if let yi { year = t[at[yi]].value }
        else if let k = cal ?? (turkish && at.count == 3 ? .gregorian : nil), at.count != 2 || month != nil, t[at.last!].length == 2 {
            let now = thisYear(k), v = t[at.last!].value; guard v > now % 100, at.count < 3 || month == nil else { return nil }; year = now / 100 * 100 - 100 + v; yi = at.count - 1; cal = k
        }
        guard let yi, at.count > 1 || year >= 1000 || cal != nil || rumi else { return nil }
        let rest = at.indices.filter { $0 != yi }.map { t[at[$0]].value }; var day: Int?, left = 0
        if month != nil { day = rest.first { (1...31).contains($0) }; left = rest.count - (day == nil ? 0 : 1) }
        else if rest.count >= 2 {
            let (a, b) = (rest[0], rest[1])
            if yi == 0 { month = a; day = b }                       // 1956-02-24
            else if b > 12, a <= 12 { month = a; day = b }          // 02/24/1956
            else { day = a; month = b }
            if !(1...12).contains(month!) || !(1...31).contains(day!) { month = nil; day = nil; left = 2 }
        } else if let r = rest.first {
            let signs = t[(min(at[0], at[1]) + 1)..<max(at[0], at[1])].contains { $0.sign == "." || $0.sign == "/" || $0.sign == "-" }
            if (1...12).contains(r), signs || strict { month = r }                                                 // 3.1954, 1954-03
            else if yi == 0, signs, r > year % 100, r - year % 100 <= 15 { year += r - year % 100 > 2 ? (r - year % 100) / 2 : 0; about = true }          // 1950-55
            else { left = 1 }
        }
        if strict, left > 0 { return nil }
        // the solar calendar of the Ottoman state: on every identity card before 1926
        if rumi || (cal != .hijri && (turkish || solar) && (1255...1341).contains(year) && !words.contains { ["miladi", "ميلادي", "ميلاديه", "م"].contains($0) }) { return (1200...1400).contains(year) ? fromRumi(year, month, day, about) : nil }
        return LifeDate(cal ?? (year < 1600 ? .hijri : .gregorian), year, month, day, about: about)
    }
    private static let aboutWords: Set<String> = Set(Letters.words("نحو حوالي تقريبا قرابة قريب حدود قبل بعد بين او أو civarı civarında yaklaşık dolayları tahminen tahmini takriben önce sonra evvel ya veya yahut arası arasında ler lar li lu lerde larda lerin larin yıllar yılları yıllarda ortaları başları sonları about around circa ca c approx approximately before after between or s"))
    private static func thisYear(_ c: Calendar) -> Int { let b = Hijri.both(Date()); return (c == .hijri ? b.hijri : b.gregorian).year }
    /// The year began in March, thirteen days behind (twelve before March 1900). From March 1333 on the days are the Gregorian ones, from 1334 on the year begins in January.
    private static func fromRumi(_ y: Int, _ m: Int?, _ d: Int?, _ about: Bool) -> LifeDate {
        guard let m else { return LifeDate(.gregorian, y + 584, about: about) }
        let g = y + (m < 3 && y <= 1333 ? 585 : 584); guard let d else { return LifeDate(.gregorian, g, m, nil, about: about) }
        let late = y > 1332 || (y == 1332 && m == 2 && d > 15), n = Hijri.gregorianDayNumber(g, m, d) + (late ? 0 : (g, m) < (1900, 3) ? 12 : 13), o = Hijri.gregorian(dayNumber: n)
        return LifeDate(.gregorian, o.year, o.month, o.day, about: about)
    }

    /// First and last day that may be meant.
    var span: ClosedRange<Int> {
        func n(_ y: Int, _ m: Int, _ d: Int) -> Int { calendar == .hijri ? Hijri.dayNumber(y, m, d) : Hijri.gregorianDayNumber(y, m, d) }
        let a = n(year, month ?? 1, day ?? 1), b = day != nil ? a : (month ?? 12) == 12 ? n(year + 1, 1, 1) - 1 : n(year, month! + 1, 1) - 1, w = about ? 1100 : 0
        return (a - w)...(max(a, b) + w)
    }
    /// The day is not in the calendar: 31 February. A hijri month may have been seen to last 30 days, whatever the table says.
    var hasImpossibleDay: Bool {
        guard let d = day, let m = month else { return false }
        return calendar == .hijri ? d > 30 : d > Hijri.gregorianDayNumber(m == 12 ? year + 1 : year, m % 12 + 1, 1) - Hijri.gregorianDayNumber(year, m, 1)
    }
}

extension Family {
    /// What is odd about the dates of a person, in one sentence; nil: nothing. `p` is the person as edited, he need not be saved yet. Nothing is forbidden: ask with `Family.keepAnyway` and save if the user says so.
    public func dateDoubt(_ p: Person, now: Date = Date(), _ l: Language) -> String? {
        let today = Hijri.dayNumber(of: now), year = 365
        for d in [p.birth, p.death].compactMap({ $0 }) {
            if d.hasImpossibleDay, let day = d.day, let m = d.month {
                return d.calendar == .hijri ? Text3(ar: "لا يوجد يوم \(day) في \(Hijri.monthAfterIn(m)).", tr: "\(Hijri.monthName(m, .tr)) ayında \(day). gün yok.", en: "\(Hijri.monthName(m, .en)) has no day \(day).")[l]
                    : Text3(ar: "لا يوجد يوم \(day) في \(Hijri.gregorianMonthName(m, .ar)) \(d.year).", tr: "\(d.year) yılının \(Hijri.gregorianMonthName(m, .tr)) ayında \(day). gün yok.", en: "There is no \(day) \(Hijri.gregorianMonthName(m, .en)) in \(d.year).")[l]
            }
            if d.calendar == .gregorian, d.year < 1600 { return Text3(ar: "سنة \(d.year)م بعيدة جدًا. هل المقصود \(d.year)هـ؟", tr: "Miladi \(d.year) çok eski bir yıl. Hicri ya da rumi yılı mı yazmak istediniz?", en: "The year \(d.year) is very long ago. Did you mean \(d.year) AH?")[l] }
        }
        if let b = p.birth, b.span.lowerBound > today { return Text3(ar: "تاريخ الميلاد \(b.text(.ar)) لم يأتِ بعد.", tr: "Doğum tarihi (\(b.text(.tr))) henüz gelmedi.", en: "The date of birth, \(b.text(.en)), is in the future.")[l] }
        if let d = p.death, d.span.lowerBound > today { return Text3(ar: "تاريخ الوفاة \(d.text(.ar)) لم يأتِ بعد.", tr: "Vefat tarihi (\(d.text(.tr))) henüz gelmedi.", en: "The date of death, \(d.text(.en)), is in the future.")[l] }
        if let b = p.birth?.span, let d = p.death?.span {
            if d.upperBound < b.lowerBound { return Text3(ar: "تاريخ الوفاة قبل تاريخ الميلاد.", tr: "Vefat tarihi doğum tarihinden önce.", en: "The date of death is before the date of birth.")[l] }
            if d.lowerBound - b.upperBound > 120 * year { return Text3(ar: "بين الميلاد والوفاة أكثر من 120 سنة.", tr: "Doğum ile vefat arasında 120 yıldan fazla var.", en: "There are more than 120 years between birth and death.")[l] }
        }
        // parents and children: only when it cannot be otherwise
        func odd(_ c: Person, _ f: Person) -> String? {
            guard let b = c.birth?.span else { return nil }; let girl = c.sex == .female, mother = f.sex == .female
            let his = mother ? (girl ? "أمها" : "أمه") : (girl ? "أبيها" : "أبيه"), tr = mother ? "annesi" : "babası", en = "\(girl ? "her" : "his") \(mother ? "mother" : "father")"
            if let a = f.birth?.span {
                if b.upperBound < a.lowerBound || c.birth == f.birth { return Text3(ar: "\(c.name) \(girl ? "مولودة" : "مولود") قبل \(his) \(Grammar.afterNoun(f.name)) أو معه\(mother ? "ا" : "") في السنة نفسها.", tr: "\(c.name), \(tr) \(f.name) ile aynı yaşta ya da ondan büyük görünüyor.", en: "\(c.name) would be as old as \(en) \(f.name), or older.")[l] }
                if b.upperBound < a.lowerBound + 10 * year { return Text3(ar: "بين ميلاد \(Grammar.afterNoun(c.name)) وميلاد \(his) \(Grammar.afterNoun(f.name)) أقل من عشر سنوات.", tr: "\(c.name) ile \(tr) \(f.name) arasında on yıldan az var.", en: "\(c.name) would be less than ten years younger than \(en) \(f.name).")[l] }
            }
            if let d = f.death?.span, b.lowerBound > d.upperBound + 400 { return Text3(ar: "\(c.name) \(girl ? "مولودة" : "مولود") بعد وفاة \(his) \(Grammar.afterNoun(f.name)).", tr: "\(c.name), \(tr) \(f.name) vefat ettikten sonra doğmuş görünüyor.", en: "\(c.name) would be born after the death of \(en) \(f.name).")[l] }
            return nil
        }
        if let f = father(of: p.id), let o = odd(p, f) { return o }
        for c in children(of: p.id) { if let o = odd(c, p) { return o } }
        return nil
    }
    /// The question behind the sentence of `dateDoubt`.
    public static let keepAnyway = Text3(ar: "أتحفظه كما هو؟", tr: "Yine de kaydedilsin mi?", en: "Save it anyway?")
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
                       ("jan", 1), ("feb", 2), ("mar", 3), ("apr", 4), ("jun", 6), ("jul", 7), ("aug", 8), ("sep", 9), ("sept", 9), ("oct", 10), ("nov", 11), ("dec", 12)] + ottoman { d[Letters.words(s).joined()] = (m, .gregorian) }
        return d
    }()
    /// Names on old identity cards and gravestones.
    private static let ottoman = [("Kânunusani", 1), ("Kânunisani", 1), ("Kânun-ı Sâni", 1), ("İkincikânun", 1), ("Sonkânun", 1), ("Kânunuevvel", 12), ("Kânunievvel", 12), ("Kânunevvel", 12), ("Birincikânun", 12), ("İlkkânun", 12), ("Teşrinievvel", 10), ("Teşrinevvel", 10), ("Birinciteşrin", 10), ("İlkteşrin", 10), ("Teşrinisani", 11), ("Teşrinsani", 11), ("İkinciteşrin", 11), ("Sonteşrin", 11)]
    /// A month of the solar year in Turkish: with a year like 1340 it can only be Rumi.
    static let turkishMonths = Set((gregorianNames.map(\.tr) + ottoman.map(\.0)).map { Letters.words($0).joined() })
}
