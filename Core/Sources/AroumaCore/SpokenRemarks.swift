import Foundation

/// What people add to a name behind a dash, a comma or in brackets: job, town, age, telephone, state of life. It is never a person; it stays with the name as its note.
/// A word that is a first name as well («طالب», "Aydın") stays a name unless the words around it say otherwise.
enum SpokenRemarks {
    static func set(_ s: String) -> Set<String> { Set(s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { Letters.fold(String($0)).replacingOccurrences(of: " ", with: "") }) }

    // MARK: words
    /// They open a remark wherever they stand behind a name: «علي ساكن الدمام».
    private static let doing = set("ساكن ساكنة ساكنين يسكن تسكن يسكنون مقيم مقيمة يقيم تقيم يعيش تعيش يشتغل تشتغل يعمل تعمل يدرس تدرس متقاعد متقاعدة خريج خريجة يداوم تداوم مستقر مستقرة works lives living working studies studying retired")
    private static let job = set("""
    طبيب طبيبة مهندس مهندسة مدرس مدرسة معلم معلمة ممرض ممرضة ضابط عسكري عسكرية موظف موظفة تاجر محامي محامية قاضي طيار محاسب محاسبة مدير مديرة سائق مزارع شرطي خطيب نجار حداد صيدلي صيدلانية مبرمج مبرمجة مقاول سباك كهربائي ميكانيكي خباز
    دكتور دكتورة استاذ أستاذة استشاري استشارية أخصائي أخصائية جراح ممثل إعلامي إعلامية صحفي صحفية كاتب كاتبة رسام رسامة مصور جندي رقيب عقيد عميد لواء ملازم نقيب رائد مقدم سفير وزير طالبة عامل عاملة خياط حلاق بحار نوخذة غواص جزار باحث باحثة سكرتير سكرتيرة مشرف مشرفة
    öğretmen doktor mühendis hemşire avukat polis memur işçi öğrenci esnaf çiftçi emekli tüccar terzi berber kasap bakkal şoför eczacı muhasebeci hemşir ebe savcı mimar tamirci kuaför aşçı garson pilot subay astsubay dişçi veteriner akademisyen profesör doçent müteahhit nalbur marangoz bankacı sekreter teknisyen kaptan balıkçı çoban muallim
    doctor engineer teacher nurse student lawyer farmer driver policeman soldier officer accountant pilot merchant dentist architect pharmacist professor retired housewife banker chef
    """)
    /// Jobs that are first names as well stay names when they stand alone; those that are family names count only behind a sign.
    private static let alsoName = set("طالب رائد جراح عميد"), alsoFamily = set("نجار حداد خياط حلاق خباز جزار خطيب تاجر بحار سباك مصور رسام كاتب غواص نوخذة سائق معلم çiftçi terzi berber kasap bakkal çoban kaptan tüccar polis balıkçı marangoz mimar")
    private static let jobWith = set("متقاعد متقاعدة أسنان عيون أطفال عام عامة أول رياضيات لغة عربية انجليزي انجليزية علوم كيمياء فيزياء دين جامعي جامعية جامعة ثانوي ثانوية ابتدائي متوسط مدني معماري بترول نفط كمبيوتر حاسب طيران بحري بحرية حكومي حكومية أهلي سابق سابقا حاليا أعمال حر قانون طب هندسة شرعي شرعية تربية تاريخ جغرافيا ماجستير دكتوراه بناء شاحنة تاكسي مدرسة شركة البلدية الجيش الشرطة الداخلية الدفاع الحرس الوطني الصحة التعليم")
    private static let town = set("""
    الرياض جدة مكة المدينة الدمام الخبر الظهران الجبيل القطيف الأحساء الاحساء الهفوف المبرز الطائف تبوك حائل بريدة عنيزة القصيم الرس المجمعة الزلفي شقراء الدوادمي الخرج أبها جيزان جازان نجران الباحة ينبع عرعر سكاكا الجوف حفرالباطن الخفجي بيشة السعودية المملكة
    الكويت الجهراء الأحمدي الفحيحيل حولي السالمية الفروانية الفنطاس المنقف العارضية الجابرية كيفان الشامية الروضة الدوحة قطر الريان الوكرة الخور البحرين المنامة المحرق الرفاع عمان مسقط صلالة صحار نزوى صور البريمي عبري الإمارات دبي أبوظبي الشارقة عجمان الفجيرة العين
    العراق بغداد البصرة الموصل كربلاء النجف سوريا الشام دمشق حلب حمص حماة لبنان بيروت الأردن عمّان إربد فلسطين القدس غزة مصر القاهرة الإسكندرية اليمن صنعاء حضرموت السودان الخرطوم ليبيا تونس المغرب الجزائر تركيا إسطنبول اسطنبول أنقرة أمريكا امريكا كندا بريطانيا لندن ألمانيا المانيا برلين فرنسا باريس هولندا السويد استراليا الهند ماليزيا إيران
    İstanbul Ankara İzmir Bursa Antalya Adana Konya Gaziantep Antep Şanlıurfa Urfa Mersin Diyarbakır Kayseri Eskişehir Samsun Denizli Sakarya Adapazarı Trabzon Erzurum Van Malatya Kocaeli İzmit Gebze Manisa Balıkesir Aydın Muğla Bodrum Tekirdağ Sivas Tokat Çorum Amasya Ordu Giresun Rize Artvin Kars Ağrı Iğdır Ardahan Muş Bitlis Bingöl Tunceli Elazığ Erzincan Bayburt Gümüşhane Yozgat Kırşehir Nevşehir Niğde Aksaray Karaman Isparta Burdur Uşak Kütahya Afyon Afyonkarahisar Bilecik Bolu Düzce Zonguldak Bartın Karabük Kastamonu Sinop Çankırı Kırıkkale Kırklareli Edirne Çanakkale Yalova Hatay İskenderun Antakya Osmaniye Kahramanmaraş Maraş Adıyaman Mardin Batman Siirt Şırnak Hakkari Kilis Kıbrıs Lefkoşa Türkiye
    Almanya Avusturya Hollanda Fransa Belçika İsviçre İngiltere Londra Amerika Kanada Avustralya İsveç Norveç Danimarka Dubai Katar Kuveyt Suudi Arabistan Köln Berlin Hamburg Münih München Frankfurt Stuttgart Düsseldorf Dortmund Essen Duisburg Bremen Hannover Nürnberg Leipzig Dresden Mannheim Karlsruhe Augsburg Wiesbaden Mainz Kassel Bochum Wuppertal Bielefeld Bonn Münster Aachen Krefeld Gelsenkirchen Oberhausen Hagen Hamm Ulm Heilbronn Pforzheim Kiel Lübeck Ludwigshafen Offenbach Viyana Wien Linz Graz Salzburg Innsbruck Zürih Zürich Bern Cenevre Amsterdam Rotterdam Lahey Utrecht Brüksel Anvers Paris Lyon Strazburg Stockholm
    Germany Turkey Austria Netherlands Holland France Belgium Switzerland England London Manchester Birmingham America USA Canada Australia Sweden Denmark Norway Dubai Riyadh Jeddah Dammam Kuwait Muscat Bahrain Qatar Oman Cairo Beirut Damascus Baghdad Amman Istanbul Cologne Munich York
    """)
    /// Towns of two words, and what may stand beside a town.
    private static let towns: Set<String> = Set(["حفر الباطن", "رأس الخيمة", "خميس مشيط", "أم القيوين", "وادي الدواسر", "مكة المكرمة", "المدينة المنورة", "جدة البلد", "Suudi Arabistan", "New York"].map { Letters.words($0).joined(separator: " ") })
    private static let beside = set("هـ ه م عام سنة في مدينة حرر بتاريخ دولة")
    /// «الرياض», «مكة المكرمة», «الكويت 2025» on a line of its own.
    static func isPlaceLine(_ s: Substring, _ known: (String) -> Bool) -> Bool {
        guard s.count < 40, let f = s.first(where: { !$0.isWhitespace }), f.isLetter else { return false }
        let w = Letters.words(String(s)).map { String($0.drop(while: \.isNumber)) }.filter { !$0.isEmpty && !beside.contains($0) }
        return !w.isEmpty && w.count < 4 && (towns.contains(w.joined(separator: " ")) || w.allSatisfy { town.contains($0) && !known($0) })
    }
    /// «1446», «١٢/٣/١٤٤٦ هـ».
    static func isDateLine(_ s: Substring) -> Bool { s.count < 24 && s.filter(\.isNumber).count > 3 && s.allSatisfy { $0.isNumber || $0.isWhitespace || "هـم/.-".contains($0) } }
    private static let place = set("في من ساكن أهل سكان حاليا الآن مدينة منطقة قرب يسكن şehri şehrinde ilçesi ilçesinde köyü köyünde merkez yanında in from near city")
    private static let verb = set("oldu gitti gitmiş gelmiş geldi göçtü göçmüş taşındı yerleşti yerleşmiş kaldı yaşadı yaşıyor oturuyor çalışıyor okuyor evlendi evlenmedi evlenmemiş düştü yaşamış")
    private static let life = set("hayatta sağ yaşıyor alive bekar bekâr evli dul nişanlı boşanmış")
    /// Fits between the words of a remark, says nothing alone.
    private static let filler = set("ve da de şehrinde ilçesinde oturuyor yaşıyor çalışıyor okuyor kalıyor olarak orada burada şu an anda şimdi bir hala hâlâ halen eski a an the at as is and lives works in from living working studies ev hanımı kadını lise ilkokul üniversite üniversitesi matematik ingilizce türkçe diş")
    private static let age = set("عمره عمرها وعمره وعمرها العمر عمر بعمر yaşı age aged"), ageLead = set("وله له ولها لها عن من في يناهز ناهز تناهز حوالي قرابة تقريبا يقارب الان الآن"), span = set("سنة سنوات سنين عام عاما أعوام ربيعا شهر أشهر شهور شهرا yaşında yaş yaşındaydı yaşındayken yıl years yrs year")
    private static let tens = set("عشرين ثلاثين أربعين خمسين ستين سبعين ثمانين تسعين مئة مائة ميه عشر واحد اثنين ثلاث ثلاثة أربع أربعة خمس خمسة ست ستة سبع سبعة ثمان ثماني ثمانية تسع تسعة")
    private static let phone = set("جوال جواله جوالها الجوال جوالي هاتف هاتفه هاتفها الهاتف تلفون تلفونه تلفونها التلفون موبايل موبايله موبايلها واتس واتساب رقم رقمه رقمها الرقم tel telefon telefonu cep gsm numarası numara phone mobile whatsapp")
    private static let died = set("توفي توفيت مات ماتت متوفي توفت")
    private static let none: Set<String> = Set(["مافي", "ما في", "مافيه", "ما فيه", "ماكو", "ما عنده", "ماعنده", "ما عنده احد", "ما له احد", "بدون", "ما عندها", "ماعندها", "لا شيء", "لا شي", "لاشي", "لم يخلف", "لم تخلف", "لم يخلف احدا", "لم يرزق", "ما رزق", "ما جاب", "ماجاب", "ما ياب", "ما جابت", "ليس له", "ليس عنده"].map { Letters.words($0).joined(separator: " ") })
    private static let alive: Set<String> = Set(["حي يرزق", "حيه ترزق", "حي", "على قيد الحياة", "عايش", "بصحة وعافية", "بخير", "بخير وعافية", "موجود", "موجودة", "حاليا موجود"].map { Letters.words($0).joined(separator: " ") })
    static func saysNone(_ w: [String]) -> Bool { none.contains(w.joined(separator: " ")) }

    // MARK: finding them
    /// How many tokens at `i` are such a remark, and the note it leaves (nil: nothing, as for a telephone number).
    /// `inside`: the tokens stand in brackets behind a name.
    static func at(_ a: [Token], _ i: Int, inside: Bool, known: (String) -> Bool) -> (count: Int, kind: Token.Kind?)? {
        let x = a[i], named = inside || a[..<i].contains { $0.isWord || { if case .group = $0.kind { return true }; return false }($0) }
        func key(_ j: Int) -> String { j < a.count && a[j].isWord ? a[j].key : "" }
        guard named else { return nil }
        if x.isNumber || age.contains(x.key) || ageLead.contains(x.key) || tens.contains(x.key), let n = years(a, i) {
            // "80 yaşında vefat etti"
            if ["vefat", "oldu", "olmus", "olen"].contains(key(i + n)) { let e = ["etti", "etmis", "eden"].contains(key(i + n + 1)) ? n + 2 : n + 1; return (e, .remark(dead: true)) }
            return (n, .remark(dead: false))
        }
        guard x.isWord else { return nil }
        let k = x.key
        if k == "cok", ["kucukken", "kucuk", "gencken", "genc", "erken"].contains(key(i + 1)), i + 2 < a.count { return (2, .remark(dead: false)) }          // "çok küçükken öldü"
        if died.contains(k), let n = years(a, i + 1), a[(i + 1)..<(i + 1 + n)].contains(where: { age.contains($0.key) || $0.key == "عن" }) { return (n + 1, .remark(dead: true)) }
        if phone.contains(k), let n = number(a, i) { return (n, nil) }
        if ["توه", "توها", "حديثا"].contains(k) { if ["متزوج", "متزوجه", "مخطوب", "مخطوبه"].contains(key(i + 1)) { return (2, .remark(dead: false)) } }
        // the words up to the next sign, or to «وعنده …»
        var e = i + 1; while e < a.count, a[e].isWord || a[e].isNumber, !isKids(a[e].key) { e += 1 }
        // "Seda evli 2 çocuk": the number counts the children
        if e < a.count, e - 1 > i, isKids(a[e].key), a[e - 1].isNumber || TurkishWords.numbers[a[e - 1].key] != nil { e -= 1 }
        let sign = i == 0 ? inside : a[i - 1].isSeparator || { switch a[i - 1].kind { case .remark, .dead, .born, .died, .date, .group: return true; default: return false } }()
        let words = a[i..<e].map(\.key), all = words.joined(separator: " ")
        if none.contains(all), e < a.count, ["عيال", "اولاد", "ذريه", "ابناء", "احد"].contains(a[e].key) { return nil }          // «ما عنده عيال»
        if none.contains(all), sign || a[i - 1].isColon || a[i - 1].isWord && !isKids(a[i - 1].key) { return (e - i, .remark(dead: false)) }
        if alive.contains(all), sign || a[i - 1].isWord && words.count > 1 { return (e - i, .remark(dead: false)) }
        if sign, isRemark(Array(a[i..<e]), known) { return (e - i, .remark(dead: false)) }
        // "Veli askerde şehit oldu", "Ayşe, Bursa'ya gelin gitti"
        if i > 0, sign || a[i - 1].isWord && !isKids(a[i - 1].key), !isKids(k), !Letters.hasArabic(x.text), !Words.conj.contains(k), !known(k), x.text.first!.isLowercase || x.text.contains("'"), words.count > 1, verb.contains(words.last!), !(words.last == "evlendi" && ["'le", "'la", "'yle", "'yla"].contains(where: x.text.hasSuffix)), a[(i + 1)..<e].allSatisfy({ $0.isNumber || $0.text.first!.isLowercase && !Words.conj.contains($0.key) }), !died.contains(k) { return (e - i, .remark(dead: words.contains("sehit") || words.contains("vefat"))) }
        guard i > 0, a[i - 1].isWord, !isKids(a[i - 1].key), !Words.sonJoin.contains(a[i - 1].key) else { return nil }
        // "Mustafa Sivas doğumlu", "Ömer sağ"
        if ["dogumlu", "dogumludur"].contains(key(i + 1)) { return (2, .remark(dead: false)) }
        if life.contains(k), x.text.first!.isLowercase, known(a[i - 1].key), e == i + 1 || isRemark(Array(a[i..<e]), known) { return (e - i, .remark(dead: false)) }
        // without a sign: «علي ساكن الدمام», «سعد من الرياض», "Ali Almanya'da yaşıyor", "Veli emekli öğretmen"
        if doing.contains(k) || k.first == "و" && doing.contains(String(k.dropFirst())) { return (e - i, .remark(dead: false)) }
        if ["في", "من"].contains(k), words.count > 1, town.contains(words[1]), !known(words[1]) || k == "في" { return (e - i, .remark(dead: false)) }
        if isPlaceCase(x, known), !["olan", "olma", "dogan", "dogma", "olanlar"].contains(key(i + 1)), !(e < a.count && isKids(a[e].key)) { return (e - i, .remark(dead: false)) }
        if job.contains(k), !alsoName.contains(k), !alsoFamily.contains(k), Letters.hasArabic(x.text) || x.text.first!.isLowercase, isRemark(Array(a[i..<e]), known) { return (e - i, .remark(dead: false)) }
        return nil
    }
    private static func isKids(_ k: String) -> Bool { Words.kids[k] != nil || k.first == "و" && Words.kids[String(k.dropFirst())] != nil || Words.turkishKid.contains(k) }
    /// «٢٥ سنة», «وله من العمر ٨٠ سنة», «عمره ٢٥», "25 yaşında": how many tokens.
    private static func years(_ a: [Token], _ s: Int) -> Int? {
        var i = s, said = false; func key(_ j: Int) -> String { j < a.count && a[j].isWord ? a[j].key : "" }
        while i < s + 5, age.contains(key(i)) || ageLead.contains(key(i)) { said = said || age.contains(key(i)); i += 1 }
        if i < a.count, a[i].isColon, said { i += 1 }
        guard i < a.count else { return nil }
        if a[i].isNumber { guard let v = Int(a[i].text), v < 131 else { return nil }; i += 1 } else {
            let n = i; while tens.contains(key(i)) || key(i).first == "و" && tens.contains(String(key(i).dropFirst())) { i += 1 }; if i == n { return nil }
            // «خمس سنوات» is an age, «ثلاث» alone is none
            if !said, !span.contains(key(i)) { return nil }
        }
        if span.contains(key(i)) { i += 1; if key(i) == "old" { i += 1 } } else if !said { return nil }
        return i - s
    }
    /// «جوال ٠٥٥…», "Tel: 0555 123 45 67".
    private static func number(_ a: [Token], _ s: Int) -> Int? {
        var i = s, digits = 0, end = s
        while i < a.count, a[i].isWord, phone.contains(a[i].key) { i += 1 }
        while i < a.count, i < s + 12 {
            if a[i].isNumber { digits += a[i].text.count; end = i + 1 } else if a[i].isWord || a[i].isArrow || { if case .group = a[i].kind { return true }; return false }() { break }
            i += 1
        }
        return digits > 5 ? end - s : nil
    }
    /// "Köln'de", "Bafra'dan": where somebody lives. "Ayşe'den" is about a mother.
    private static func isPlaceCase(_ x: Token, _ known: (String) -> Bool) -> Bool {
        guard x.isWord, let c = x.text.lastIndex(of: "'"), ["de", "da", "te", "ta", "den", "dan", "ten", "tan"].contains(Letters.fold(String(x.text[x.text.index(after: c)...]))) else { return false }
        return !known(Letters.key(String(x.text[..<c])))
    }
    /// Words between two signs that name a job, a place or a state of life, and nobody.
    static func isRemark(_ t: [Token], _ known: (String) -> Bool) -> Bool {
        guard let f = t.first, f.isWord else { return false }
        let w = t.filter(\.isWord), k = w.map(\.key); if towns.contains(k.joined(separator: " ")) { return true }
        func isTown(_ x: Token) -> Bool { town.contains(x.key) && !known(x.key) || x.key.first == "ب" && x.key.dropFirst().hasPrefix("ال") && town.contains(String(x.key.dropFirst())) || isPlaceCase(x, known) }
        func isJob(_ k: String) -> Bool { job.contains(k) }
        if doing.contains(f.key), w.count > 1 || !known(f.key) { return true }
        if f.key == "طالب", w.count > 1, jobWith.contains(k[1]) || place.contains(k[1]) { return true }
        // «دكتور محمد» has a title, «طبيب اسنان» a job
        if isJob(f.key), Letters.hasArabic(f.text) { return w.count == 1 ? !known(f.key) && !alsoName.contains(f.key) : jobWith.contains(k[1]) || place.contains(k[1]) || isTown(w[1]) || (!known(k[1]) && !Letters.titles.contains(f.key) && !Words.sonJoin.contains(k[1])) }
        if w.count > 1, ["koyu", "koyunde", "koyunden", "koylu", "ilcesinden", "mahallesinden", "mahallesi", "ilcesi", "kasabasi", "sehri"].contains(k.last!) { return true }
        let strong = w.filter { isTown($0) || isJob($0.key) && !known($0.key) || life.contains($0.key) || ["hanimi", "oturuyor", "yasiyor", "calisiyor"].contains($0.key) && w.count > 1 }
        return !strong.isEmpty && w.allSatisfy { x in isTown(x) || isJob(x.key) || life.contains(x.key) || place.contains(x.key) || filler.contains(x.key) || jobWith.contains(x.key) }
    }
}
