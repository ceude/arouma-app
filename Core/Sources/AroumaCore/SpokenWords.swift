import Foundation

/// The small words of everyday language around the names: order («الأول بدر»), corrections («تصحيح: …»), greetings, relatives as labels («الأب: طلال»), wives by number, first person.
/// Every line passes here before the reader looks at it and leaves as one of the forms he knows. A word is taken away only where it cannot be the name itself.
enum SpokenWords {
    static func set(_ s: String) -> Set<String> { SpokenRemarks.set(s) }

    // MARK: order
    static let nth = set("الأول الأولى الاولي الثاني الثانية الثالث الثالثة الرابع الرابعة الخامس الخامسة السادس السادسة السابع السابعة الثامن الثامنة التاسع التاسعة العاشر العاشرة أولهم أولهن ثانيهم ثالثهم رابعهم خامسهم سادسهم سابعهم ثامنهم آخرهم")
    static let rank = nth.union(set("الكبير الكبيرة الكبرى الصغير الصغيرة الصغرى الأكبر الأصغر الأوسط الوسطى الوسطاني الوسطانية البكر الأخير الأخيرة أكبرهم أصغرهم أوسطهم كبيرهم صغيرهم كبيرتهم صغيرتهم أكبرهن أصغرهن büyüğü büyükleri küçüğü küçükleri ortancası ortancaları ilki birincisi ikincisi üçüncüsü dördüncüsü beşincisi altıncısı yedincisi sonuncusu eldest oldest youngest firstborn"))
    /// «أكبر عياله محمد»
    static let most = set("أكبر أصغر أول آخر"), then = set("ثم بعده بعدها بعدهم بعدين يليه تليه يليها")
    /// «جدنا الكبير سعد», «محمد جد العائلة»
    static let founder = set("جدنا جدي الجد جدهم الشايب"), ofFamily = set("العائلة العايلة الاسرة القبيلة الجميع الكل الاكبر الكبير الاول المؤسس كلنا")
    static let sons = set("ابنه ولده بنته ابنته الابن الولد البنت الابنة ابني ولدي بنتي oğlu kızı çocuğu son daughter")

    // MARK: small words
    static let behind = set("بس وبس فقط طبعا كمان برضو برضه يعني حاليا الحين sadece yalnızca only"), before = set("كان كانت وكان وكانت صار أيضا وأيضا كذلك وكذلك قد"), front = set("sadece yalnızca ayrıca sonra only also then just طبعا أيضا وأيضا كذلك وكذلك بعدين وبعدين")
    static let these = set("هذولا هذول هذولي هاذولا هاذول ذولا ذولي هذيلا هدول هدولي هاذولي هذيل دول")
    static let theirFather = set("ابوهم وابوهم أبوهن والدهم ووالدهم babaları"), theirMother = set("امهم وامهم والدتهم ووالدتهم anneleri")
    static let correction = set("تصحيح للتصحيح التصحيح تعديل للتعديل عفوا العفو معذرة المعذرة اعذروني آسف آسفة اسف سوري نسيت ناسي ناسين نسينا فاتني düzeltme düzeltiyorum pardon unuttum unutmuşum unutmuşuz unutuldu correction sorry oops forgot"), withCorrection = set("أضيف اضيف أذكر انا أنا لكم الاسم özür dilerim kusura bakmayın bakma i to add")

    // MARK: talk
    static let branch = set("الفرع فرع القسم kol kolu dal dalı branch")
    static let severalWives = set("زوجاته زوجاتها زوجتيه زوجات حريمه نساؤه نسائه نسوانه حرمتيه eşleri hanımları karıları wives")
    private static let talk = set("""
    اللهم واسمحوا اسمحوا اسمحولي اسمحولنا سامحونا سامحوني اعذرونا واعذرونا التقصير تقصير أدري مدري ماادري ندري أعرف نعرف ماعرف أتذكر متذكر نتذكر غلط غلطان خطأ صح صحيح اوكي اوك ممكن ياليت ليت أتمنى نتمنى الرجاء رجاء بكمل نكمل كملوا انتظروا انتظروني دعواتكم تقبلوا عساكم وعساكم عشان علشان شوفوا طالعوا اكتبوا كتبت أكتب بكتب برسل أرسلت راسلوني بالتوفيق موفقين خلصت خلصنا الفاتحة
    kadar gerisi gerisini kalanı kalanını kalanlar diğerleri diğerlerini devamı devamını saygılar saygılarımla saygılarımızla sevgiler sevgilerimle sevgilerle selamlar emanet atıyorum atarım atacağım gönderiyorum gönderdim göndereceğim yazıyorum yazdım yazarım yazacağım listeyi listemiz köyümüz memleketimiz aslımız bilir biliyor bilmiyorum bilmiyoruz bilmiyom hatırlamıyorum hatırlamıyoruz hatırlayamadım hatırladığım sanırım galiba herhalde inşallah görüşürüz görüşmek dualarınızı dualarınız duanızı tamam tamamdır evet hayır yanlış yanlışlık yanlışım kimdi kimdir kimler kimlerdi kimin hangisi neydi nedir bekliyorum şimdilik maalesef ederim ederiz soracağım sorayım sorup eklerim ekleyeceğim ekleyin düzeltin düzeltirsiniz aşağıda aşağıdadır ektedir ekte aşağıdaki bilgilerimiz kökenimiz iyiyim canım nasılsın nasılsınız yukarıda yukarıdaki helal ellerinize
    دمتم ودمتم تنسون تنسونا تنسوني تنسوا لاتنسون لاتنسونا لاتنسوا iletildi forwarded
    regards cheers attached below don't dont remember sincerely that's thats
    """)
    static let asked = set("kim kimdi kimler kimlerdi kimdir neydi")
    /// What follows them on the line is the signature.
    private static let signed = set("saygılar saygılarımla saygılarımızla sevgiler sevgilerimle sevgilerle selamlar regards cheers sincerely")
    /// Never a name, also without a chat around them.
    private static let reply = set("ok okay okey oki tmm tmam tamam tamamdır aynen aynı haklısın haklısınız evet hayır süper super olur olmaz oldu peki anladım tabi tabii sağol yes thanks اوك اوكي أوكي نعم")
    /// Alone on a line of a chat; «تمام» may also be a man.
    static let chat = set("تمام طيب حلو زين اوكي اوك ok okay tamam olur super süper")
    private static let hello = set("السلام سلام مرحبا مراحب هلا اهلا أهلين ياهلا وعليكم عليكم حياكم حياك مساكم صباحكم selam selamlar selamün selamun merhaba merhabalar aleyküm aleykümselam günaydın hello hi hey salam")
    private static let morning = set("الخير النور الورد الفل الياسمين السعادة الجمال الخيرات السرور المسرات"), wish = set("günler akşamlar geceler sabahlar cumalar bayramlar pazarlar çalışmalar işler morning evening day")
    private static let hearers = set("عليكم ورحمة الله وبركاته وعليكم السلام والله وسهلا وسلم وعلى يا جماعة ياجماعة الجماعة جميعا جميع شباب اخوان اخواني كيف حالكم حالك شلونكم شلونك اخباركم شخباركم بخير الحمد لله والحمد فيك فيكم بالجميع الكريم aleyküm aleykum ve rahmetullahi rahmetullah berekatühü herkese millet arkadaşlar canlar iyi hayırlı nasılsınız everyone all there good family")
    /// «السلام عليكم», «صباح النور», "İyi akşamlar arkadaşlar".
    static func isGreeting(_ w: [String]) -> Bool {
        guard let f = w.first, w != ["سلام"] else { return false }          // «سلام» may be a man of the list
        if ["صباح", "مساء", "مسا"].contains(f), w.count > 1, morning.contains(w[1]) { return true }
        if ["iyi", "hayirli", "good"].contains(f), w.count > 1, w.count < 5, wish.contains(w[1]) { return true }
        if f == "هلا", w.count == 1 || Words.daughterJoin.contains(w[1]) { return false }          // a girl's name
        // «السلام عليكم يا عيال العم», «هلا يا آل فهد»
        if hello.contains(f), let y = w.firstIndex(of: "يا"), y + 1 < w.count, w.count < y + 5, !w[(y + 1)...].contains(where: { $0.hasPrefix("هذ") || $0.hasPrefix("اسما") }) { return isGreeting(Array(w[..<y])) || y == 1 }
        return hello.contains(f) && w.dropFirst().allSatisfy { hello.contains($0) || hearers.contains($0) || morning.contains($0) || wish.contains($0) }
    }
    /// Words between two signs that speak about the list or to its reader, and name nobody new.
    static func isTalk(_ w: [String]) -> Bool { w.contains(where: talk.contains) || w.count < 4 && !w.isEmpty && w.allSatisfy(reply.contains) || w.count > 1 && w.last == "kim" || w.starts(with: ["hepsi", "bu"]) || w.starts(with: ["hepsi", "bunlar"]) || isGreeting(w) }
    static func isSigned(_ w: [String]) -> Bool { w.contains(where: signed.contains) }
    /// A whole line of such words.
    static func isTalk(_ s: String) -> Bool {
        guard s.count < 160, !s.contains(":") else { return false }
        let p = s.split { ",،.!؛;…".contains($0) }.map { Letters.words(String($0)) }.filter { !$0.isEmpty }
        // "Osman'ın çocukları kimdi?": the answer may follow
        if p.count == 1, let l = p[0].last, asked.contains(l), p[0].contains(where: Words.turkishKid.contains), !p[0].dropLast().contains(where: talk.contains) { return false }
        return !p.isEmpty && (p.allSatisfy(isTalk) || isSigned(p[0]) && !p.joined().contains { Words.kids[$0] != nil || Words.turkishKid.contains($0) })
    }

    // MARK: labels in front of a colon
    /// Arabic relatives and the Turkish word that `Kin` reads: as a label («الأب: طلال»), of the one named before («اخوانه: عيسى»), of the writer («ابوي خالد»).
    static let bare: [String: String] = table("الأب baba|الأم anne|الوالد baba|الوالدة anne|الجد dede|الجدة babaanne|العم amca|الأجداد dede|الأعمام amcalar|العمام amcalar|العمة hala|العمات halalar|الخال dayı|الأخوال dayılar|الخوال dayılar|الخالة teyze|الخالات teyzeler|الأخ abi|الإخوة kardeşler|الإخوان kardeşler|الأخت abla|الأخوات sisters")
    static let his: [String: String] = table("والده babası|أبوه babası|والدته annesi|أمه annesi|جده dedesi|جدته babaannesi|اخوانه kardeşleri|إخوته kardeşleri|اخوانها kardeşleri|اخوتها kardeşleri|أخته ablası|اخواته ablaları|خواته ablaları|أعمامه amcaları|عمامه amcaları|عماته halaları|أخواله dayıları|خواله dayıları|خالاته teyzeleri|أبوها babası|والدها babası|جدها dedesi|أخوه abisi|أخوها abisi|أختها ablası|عمه amcası|عمها amcası|عمته halası|خاله dayısı|خالها dayısı|خالته teyzesi")
    static let heads: Set<String> = Set("رأس العائلة|رأس الشجرة|راس العايلة|مؤسس العائلة|مؤسس الشجرة|كبير العائلة|كبير العايلة|أصل العائلة|أصل الشجرة|ailenin büyüğü|aile büyüğü|aile reisi|ailenin reisi|ailenin atası|ailenin kurucusu|soyun başı|ağacın başı|ağacın kökü|head of family|head of the family|root of the tree".split(separator: "|").map { $0.split(separator: " ").map { Letters.fold(String($0)) }.joined(separator: " ") })
    static let we = set("biz bizler احنا إحنا حنا نحن نحنا وحنا واحنا ونحن"), ours = set("ابونا والدنا امنا جدتنا عمنا اعمامنا عمامنا خالنا")
    static let counts = set("واحد اثنين اثنان ثنين ثلاثة ثلاث أربعة أربع خمسة خمس ستة ست سبعة سبع ثمانية ثمان تسعة تسع عشرة عشر")
    static let mine: [String: String] = table("ابويا babam|ابوية babam|جدو dedem|ابونا babam|والدنا babam|امنا annem|جدتنا babaannem|عمنا amcam|اعمامنا amcalarım|عمامنا amcalarım|خالنا dayım|ابوي babam|أبي babam|والدي babam|الوالد babam|جدي dedem|جدنا dedem|أمي annem|والدتي annem|جدتي babaannem|عمي amcam|أعمامي amcalarım|عمامي amcalarım|عماني amcalarım|عمتي halam|عماتي halalarım|خالي dayım|أخوالي dayılarım|خوالي dayılarım|خالتي teyzem|خالاتي teyzelerim|اخوي abim|أخي abim|أخوي abim|اخواني kardeşlerim|اخوتي kardeşlerim|خواني kardeşlerim|أختي ablam|اختي ablam|اخواتي ablalarım|خواتي ablalarım|ابني oğlum|ولدي oğlum|بنتي kızım|ابنتي kızım|أحفادي torunlarım|زوجتي karım")
    /// «عندي ٣ اعمام: …»
    static let several: [String: String] = table("أعمام amcalarım|عمام amcalarım|عمان amcalarım|عمين amcalarım|أخوال dayılarım|خوال dayılarım|خوالين dayılarım|خالين dayılarım|اخوان kardeşlerim|خوان kardeşlerim|اخوة kardeşlerim|اخوين kardeşlerim|أخوات ablalarım|خوات ablalarım|اختين ablalarım|عمات halalarım|عمتين halalarım|خالات teyzelerim|خالتين teyzelerim")
    private static func table(_ s: String) -> [String: String] { Dictionary(s.split(separator: "|").map { let p = $0.split(separator: " "); return (Letters.fold(String(p[0])), Letters.fold(String(p[1]))) }, uniquingKeysWith: { a, _ in a }) }
    static let me = set("أنا انا وانا اسمي معكم محدثكم"), myName = set("اسمي معكم محدثكم")

    /// Labels whose words are no names: about the person above («المهنة: معلم»), or about the list («التاريخ: …», "Çocuk sayısı: 2").
    enum Label { case person, plain, list, surname }
    private static let labels: [([String], Label)] = {
        func l(_ s: String, _ k: Label) -> [([String], Label)] { s.split(separator: "|").map { (Letters.words(String($0)), k) } }
        return l("ملاحظة|ملاحظات|ملحوظة|المهنة|الوظيفة|العمل|عمله|not|notu|notlar|açıklama|meslek|mesleği|işi|note|notes|job|occupation|profession|work", .plain)
            + l("مكان الميلاد|مكان الولادة|مكان الوفاة|السكن|مكان السكن|مكان الإقامة|المدينة|المنطقة|القرية|البلد|الدولة|العنوان|العمر|عمره|عمرها|الجنسية|الحالة|الحالة الاجتماعية|الدراسة|المؤهل|doğum yeri|doğduğu yer|ölüm yeri|yer|yeri|yaşadığı yer|şehir|ilçe|il|köy|köyü|memleket|memleketi|adres|yaş|yaşı|ülke|medeni hali|medeni durumu|durumu|mezar yeri|place of birth|birthplace|place|city|country|address|age|lives in|location", .person)
            + l("عدد الأبناء|إعداد|اعداد|كتبه|جمعه|أعده|hazırlayan|gönderen|prepared by|عدد الأولاد|عدد العيال|عدد البنات|عدد أبنائه|عدد أولاده|عدد عياله|عدد الإخوان|عدد الإخوة|عدد أفراد الأسرة|عدد أفراد العائلة|عدد الأفراد|العدد|المجموع|التاريخ|تاريخ|اليوم|الجوال|رقم الجوال|الهاتف|رقم الهاتف|الرقم|رقم|الايميل|المصدر|الموضوع|çocuk sayısı|çocuklarının sayısı|çocukların sayısı|kardeş sayısı|torun sayısı|kişi sayısı|nüfus|sayı|toplam|tarih|telefon|telefonu|tel|cep|gsm|e posta|eposta|email|e mail|kaynak|konu|number of children|children count|total|date|phone|mobile|source|subject", .list)
            + l("اللقب|العائلة|اسم العائلة|القبيلة|الأسرة|الكنية|aile adı|family name|surname|last name", .surname)
    }()
    static func label(_ w: [String]) -> Label? { w.isEmpty || w.count > 4 ? nil : labels.first { $0.0 == w }?.1 }
    static func isRole(_ k: String) -> Bool { bare[k] != nil || his[k] != nil || mine[k] != nil }

    static let wives = ArabicLine.wives.union(set("الزوجة زوجاته زوجتيه زوجاتها حريمه حريمة نساؤه نسائه نسوانه حرمتيه")), wifeOrdinal = set("الأولى الأولي الثانية الثالثة الرابعة الأخيرة القديمة الجديدة الاولى")
    static let bore = set("جابت وجابت يابت ويابت انجبت أنجبت وأنجبت خلفت وخلفت ولدت وولدت جاب وجاب ورزق وله"), times = set("مرتين ثلاث أربع مرات اثنتين ثنتين حرمتين")
}
