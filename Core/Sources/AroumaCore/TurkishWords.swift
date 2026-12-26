import Foundation

/// How somebody stands to another person: «babamın babası» leads from the writer over his father to that man's father.
struct Relation {
    /// Whose relative: mine («babam»), his («babası»), or only the word («Baba: Kemal»).
    enum Speaker { case mine, his, bare }
    /// One letter per step: F father, M mother, C child, S wife or husband. A brother is a child of the father: "FC".
    var path: String, sex: Sex?, speaker: Speaker
    /// The word stands for several people: «kardeşlerim», «amcaları».
    var several = false
    /// Index behind the words.
    var end = 0
    /// «amcamın oğlu»: the one whose child he is was named, unlike «kuzenim».
    var direct = false
    /// The words themselves: "abim"; "abim" of «abimin», and whether that is a man or a woman.
    var word = "", owner = "", ownerSex: Sex?

    /// The son of the father is one step back, not a new person.
    static func shorter(_ p: String) -> String { var p = p; while let r = p.range(of: "CF") { p.removeSubrange(r) }; return p }
    /// Where the father (or, for a child of his daughter, the mother) of somebody stands.
    static func parent(_ p: String) -> String { p.last == "C" ? String(p.dropLast()) : p + "F" }
    /// He stands in the father's line, or descends from it. The tree has one line of fathers; everybody else belongs to other families.
    var isOurs: Bool { !path.contains("M") && !path.contains("S") }
    /// Wife of a man of ours: «annem», «babaannem», «eşim».
    var isWife: Bool { path.last == "M" && path.dropLast().allSatisfy { $0 == "F" } || path.last == "S" && !path.dropLast().contains { "MS".contains($0) } }
}

/// Words that Turkish lines are made of, all folded with `Letters.fold`.
enum TurkishWords {
    static func set(_ s: String) -> Set<String> { Set(s.split(separator: " ").map { Letters.fold(String($0)) }) }
    private static func phrases(_ s: String) -> [[String]] { s.split(separator: "|").map { Letters.words(String($0)) }.sorted { $0.count > $1.count } }

    /// way, sex | my … | of my … | his … | of his … | the word alone in front of a colon
    private static let table = """
    F m|babam babamız|babamın babamızın|babası|babasının|baba father dad daddy
    FF m|dedem dedemiz büyükbabam|dedemin dedemizin|dedesi büyükbabası|dedesinin|dede büyükbaba grandfather grandpa granddad
    FFF m|büyükdedem büyükdedemiz|büyükdedemin|büyükdedesi|büyükdedesinin|büyükdede
    M f|annem annemiz anam|annemin annemizin anamın|annesi anası|annesinin|anne ana mother mom mum
    FM f|babaannem babaannemiz ninem nenem|babaannemin ninemin nenemin|babaannesi ninesi|babaannesinin ninesinin|babaanne nine grandmother grandma granny
    MM f|anneannem anneannemiz|anneannemin|anneannesi|anneannesinin|anneanne
    FFC m|amcam amcamız amcalarım+ amcalarımız+|amcamın|amcası amcaları+|amcasının|amca amcalar+ uncle uncles+
    FFC f|halam halamız halalarım+ halalarımız+|halamın|halası halaları+|halasının|hala halalar+ aunt aunts+
    MFC m|dayım dayımız dayılarım+ dayılarımız+|dayımın|dayısı dayıları+|dayısının|dayı dayılar+
    MFC f|teyzem teyzemiz teyzelerim+ teyzelerimiz+|teyzemin|teyzesi teyzeleri+|teyzesinin|teyze teyzeler+
    FC -|kardeşim kardeşimiz kardeşlerim+ kardeşlerimiz+|kardeşimin|kardeşi kardeşleri+|kardeşinin|kardeş kardeşler+ sibling siblings+
    FC m|ağabeyim abim ağabeylerim+ abilerim+|ağabeyimin abimin|ağabeyi abisi ağabeyleri+|ağabeyinin abisinin|ağabey abi brother brothers+
    FC f|ablam ablalarım+|ablamın|ablası ablaları+|ablasının|abla sister sisters+
    C m|oğlum oğullarım+|oğlumun|oğlu oğulları+|oğlunun|
    C f|kızım kızlarım+|kızımın|kızı kızları+|kızının|
    C -|çocuğum çocuklarım+ çocuklarımız+|çocuğumun|çocuğu çocukları+|çocuğunun|çocuklar+
    CC -|torunum torunlarım+|torunumun|torunu torunları+|torununun|torun torunlar+
    S f|hanımım karım|hanımımın karımın|hanımı karısı|hanımının karısının|
    S m|kocam|kocamın|kocası|kocasının|
    S -|eşim|eşimin|eşi|eşinin|eş
    FCC -|yeğenim yeğenlerim+||yeğeni yeğenleri+||yeğen yeğenler+ nephew nephews+ niece nieces+
    FFCC -|kuzenim kuzenlerim+||kuzeni kuzenleri+||kuzen kuzenler+ cousin cousins+
    CS f|gelinim gelinimiz||gelini||
    CS m|damadım||damadı||
    SF m|kayınpederim kayınbabam||kayınpederi||
    SM f|kayınvalidem||kayınvalidesi||
    """
    private struct Word { let path: String, sex: Sex?, speaker: Relation.Speaker, several: Bool }
    /// Words that end the way, and words that lead on («babamın …»).
    private static let ends: [String: Word] = words(columns: [1: .mine, 3: .his, 5: .bare]), leads: [String: Word] = words(columns: [2: .mine, 4: .his])
    private static func words(columns: [Int: Relation.Speaker]) -> [String: Word] {
        var d: [String: Word] = [:]
        for l in table.split(separator: "\n") {
            let c = l.split(separator: "|", omittingEmptySubsequences: false).map(String.init), h = c[0].split(separator: " ").map(String.init)
            for (i, s) in columns where i < c.count { for w in c[i].split(separator: " ") { d[Letters.fold(String(w)).trimmingCharacters(in: .whitespaces)] = Word(path: h[0], sex: h[1] == "m" ? .male : h[1] == "f" ? .female : nil, speaker: s, several: w.hasSuffix("+")) } }
        }
        return d
    }
    /// The writer himself, or the one the lines are about.
    private static let me = set("ben bendeniz kendim me myself"), himself = set("kendisi kendi")
    /// Words between the relation and the name: "babamın adı Kemal".
    static let called = set("adı ismi isimleri adları adım ismim name")
    static let rank = set("en büyük küçük ortanca ilk son birinci ikinci üçüncü dördüncü beşinci altıncı tek biricik öz diğer öbür")

    /// Reads «babam», «Babasının Babası», «dedemin adı», «büyük amcam» at the start of these words.
    /// - Parameter bare: «Baba», «Dede» alone count as well, because a colon follows.
    static func relation(_ w: [String], bare: Bool) -> Relation? {
        var i = 0, path = "", who: Relation.Speaker?, great = false, led = false, owner = "", ownerSex: Sex?, sex: Sex?
        while i < w.count, rank.contains(w[i]) || w[i] == "my" || w[i] == "our" { great = great || w[i] == "buyuk"; if w[i] == "my" || w[i] == "our" { who = .mine }; i += 1 }
        while i < w.count, let g = leads[w[i]] { path += great && g.path == "FF" ? "FFF" : g.path; led = true; owner = String(w[i].dropLast(2)); ownerSex = g.sex; great = false; who = who ?? g.speaker; sex = g.sex; i += 1 }
        func done(_ several: Bool = false) -> Relation { var e = i; if e < w.count, called.contains(w[e]) { e += 1 }; return Relation(path: Relation.shorter(path), sex: sex, speaker: who ?? .bare, several: several, end: e, direct: led, word: i > 0 ? w[i - 1] : "", owner: owner, ownerSex: ownerSex) }
        guard i < w.count else { return nil }
        // «kız kardeşim»
        var own: Sex?; if i + 1 < w.count, w[i] == "kiz" || w[i] == "erkek", let k = ends[w[i + 1]], k.path == "FC" { own = w[i] == "kiz" ? .female : .male; i += 1 }
        if let e = ends[w[i]], e.speaker != .bare || bare || who == .mine {
            // a word that belongs to somebody named before it: «Ali'nin babası»; behind «babamın» only «babası» can follow
            path += great && e.path == "FF" ? "FFF" : great && e.path == "F" ? "FF" : e.path; who = who ?? e.speaker; sex = own ?? e.sex; i += 1
            return done(e.several)
        }
        if !path.isEmpty, called.contains(w[i]) { return done() }
        if path.isEmpty, !great {
            if me.contains(w[i]) { who = .mine; i += 1; return done() }
            if himself.contains(w[i]) { who = .his; i += 1; return done() }
            if w[i] == "benim", i + 1 < w.count, w[i + 1] == "adim" || w[i + 1] == "ismim" { who = .mine; i += 2; return done() }
            if w[i] == "adim" || w[i] == "ismim" { who = .mine; i += 1; return done() }
        }
        return nil
    }

    /// Can a relation begin here?
    static func opens(_ k: String) -> Bool { ends[k] != nil || leads[k] != nil || me.contains(k) || himself.contains(k) || k == "benim" || k == "my" || k == "our" }
    static func isMe(_ k: String) -> Bool { me.contains(k) }
    /// Between the relation and the name: "iki amcam var: …", "my father is …".
    static let between = set("var vardı ise da de is was are the")

    /// Names that often stand in front of a second one: Mehmet Kemal, Ayşe Defne.
    static let oftenFirst = Set(["Mehmet", "Ahmet", "Mustafa", "Muhammed", "Muhammet", "Ali", "Hasan", "Ayşe", "Fatma", "Emine", "Hatice"].map(Letters.key))

    /// First names that are much more often the name of a family when they stand behind another name.
    static let surnames = set("kaya yıldız aydın demir şahin polat aslan arslan yıldırım çetin tekin doğan kurt koç çelik kılıç bulut güneş aksoy özgür turan ateş korkmaz bozkurt duman toprak")

    static let ordinals = ["birinci", "ikinci", "ucuncu", "dorduncu", "besinci", "altinci", "yedinci", "sekizinci"]
    /// Words for more than one child.
    static let severalKids = Set(["çocukları", "oğulları", "kızları", "evlatları", "evlatlarının"].map(Letters.key))

    /// Words that are never anybody's name.
    static let nobody = set("ben sen biz siz o onlar kendim kendisi çocuk çocuğu çocuklar çocukları çocuklu oğlan oğlanlar erkek kız evlat olmadı olmamış")
    static let kid = set("çocuk çocuğu çocukları çocuklu oğlan oğlu oğulları kız kızı kızları erkek evlat evladı"), boy = set("oğlan oğlu oğulları erkek"), girl = set("kız kızı kızları")
    static let pronoun = set("onun bunun şunun"), pronouns = set("onların bunların")
    static let named = set("adında adlı isminde isimli adlarında isimlerinde adındaki ismindeki"), were = set("var vardı vardır varmış oldu olmuş olmuştur"), too = set("de da")
    static let spouse = set("eşi hanımı karısı kocası"), fromSpouse = set("eşinden hanımından karısından kocasından"), couple = set("çiftinin çifti")
    static let numbers: [String: Int] = ["bir": 1, "iki": 2, "uc": 3, "dort": 4, "bes": 5, "alti": 6, "yedi": 7, "sekiz": 8, "dokuz": 9, "on": 10]
    static let generation = set("kuşak kuşağı kuşağımız nesil nesli göbek generation gen")
    /// "doğ. 1901", "öl.1970", "rhm."
    static let short: [String: String] = ["dog": "doğum", "dgm": "doğum", "dogm": "doğum", "dt": "doğum", "ol": "vefat", "olm": "vefat", "vef": "vefat", "vft": "vefat", "rhm": "rahmetli", "rhmt": "rahmetli", "merh": "merhum", "mrh": "merhum", "tar": "tarihi"]
/// The long word of an abbreviation: "doğ. 1901", "Öl: 1970", "rhm. Mustafa". `j`: behind the word; moves behind its dot.
    static func long(_ key: String, _ c: [Character], _ j: inout Int) -> String? {
        guard let l = short[key] else { return nil }
        let dot = j < c.count && c[j] == "." || j > 0 && c[j - 1] == "."
        var k = j; while k < c.count, c[k] == " " || c[k] == ":" || c[k] == "." { k += 1 }
        guard dot || k < c.count && (c[k].isNumber || c[k] == "?") || !key.contains(where: { "aeiou".contains($0) }) else { return nil }
        if j < c.count, c[j] == "." { j += 1 }
        return l
    }
    private static let yearEnd: Set<String> = ["de", "da", "te", "ta"]
    /// "1901 doğumlu", "1970 yılında öldü", unless the word opens the next date: "1901 vefat 1970". `end`: behind the words.
    static func saidBehind(_ t: [Token], _ i0: Int) -> (died: Bool, end: Int)? {
        var i = i0; if i < t.count, ["yilinda", "senesinde", "tarihinde"].contains(t[i].key) { i += 1 }
        if i < t.count, t[i].isWord, yearEnd.contains(t[i].key), i + 1 < t.count, ["dogdu", "vefat", "oldu", "dogmus"].contains(t[i + 1].key) { i += 1 }          // "2001 de vefat etti"
        // "1932 yılında Rize'de doğdu"
        if i + 1 < t.count, t[i].isWord, t[i].text.contains("'"), let c = t[i].text.lastIndex(of: "'"), yearEnd.contains(Letters.fold(String(t[i].text[t[i].text.index(after: c)...]))), ["dogdu", "dogmus", "vefat", "oldu"].contains(t[i + 1].key) { i += 1 }
        guard i < t.count, t[i].isWord else { return nil }
        if ["dogumlu", "dogum", "dogdu", "dogmus"].contains(t[i].key) { return (false, i + 1) }
        guard ["vefat", "oldu"].contains(t[i].key), t[i].key == "vefat" || i > i0, !(i + 1 < t.count && (t[i + 1].isNumber || t[i + 1].isColon)) else { return nil }
        return (true, i + 1 < t.count && ["etti", "etmis", "etmistir"].contains(t[i + 1].key) ? i + 2 : i + 1)
    }
    /// "doğum tarihi" without a date says nothing: "(1901 - öl. ?)", "doğ: ?".
    static func withoutLooseDates(_ t0: [Token]) -> [Token] {
        var t = t0
        for i in t.indices {
            if case .group(let g) = t[i].kind { t[i].kind = .group(withoutLooseDates(g)) }
            if case .date(let d) = t[i].kind, i + 2 < t.count, t[i + 1].isDash, t[i + 2].isWord, t[i + 2].key == "vefat" { t[i].kind = .born(d) }
        }
        func empty(_ i: Int) -> Bool { t[i].isWord && (t[i].key == "dogum" || t[i].key == "tarihi" && i > 0 && ["dogum", "vefat", "olum"].contains(t[i - 1].key)) }
        return t.indices.contains(where: empty) ? t.indices.filter { !empty($0) }.map { t[$0] } : t
    }

    /// Remarks of several words that stay with the name; `dead`: they say that he has passed away.
    private static let dead = phrases("küçükken ölen|çocukken ölen|bebekken ölen|bebek iken ölen|genç yaşta ölen|küçük yaşta ölen|küçükken vefat eden|çocukken vefat eden|bebekken vefat eden|genç yaşta vefat eden|vefat eden|çocuğu olmadan vefat|çocuksuz vefat")
    private static let childless = phrases("çocuğu olmadı|çocuğu olmamış|çocuğu olmamıştır|çocuğu olmuyor|çocukları olmadı|çocukları olmamış|hiç çocuğu olmadı|hiç çocuğu olmamış|hiç çocuğu yok|hiç çocuğu yoktu|çocuğu yoktu|çocuğu yoktur|çocukları yoktur|evladı yoktur|hiç çocuğu yoktur|çocuğu olmamıştı|çocuğu yokmuş|çocukları yok|çocukları yoktu|çocuk yok|evlatları olmadı|evladı olmadı|evladı yok|hiç evlenmemiş|çocuğu olmayan|çocuksuz vefat")
    static func remark(_ a: [Token], _ i: Int) -> (count: Int, dead: Bool)? {
        let k = a[i].key
        func match(_ l: [[String]]) -> Int? { l.first { p in p[0] == k && i + p.count <= a.count && zip(p, a[i...]).allSatisfy { $1.isWord && $1.key == $0 } }?.count }
        if let n = match(dead) { return (n, true) }
        return match(childless).map { ($0, false) }
    }
    static func isChildless(_ w: [String]) -> Bool { childless.contains(w) || w.count > 1 && (dead.contains(w) || dead.contains(w.dropLast() + ["vefat"])) }
}
