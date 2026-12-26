import Foundation

/// The words a text reader has to know. All are folded with `Letters.fold`.
enum Words {
    /// How a word like "children" stands to the name beside it.
    enum KidsForm { case construct, possessive, label }
    struct Kids { let form: KidsForm; var sex: Sex?; var grand = false }

    private static func set(_ s: String) -> Set<String> { Set(s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { Letters.fold(String($0)) }) }
    private static func phrases(_ s: String) -> [[String]] { s.split(separator: "|").map { Letters.words(String($0)) }.sorted { $0.count > $1.count } }

    // «أبناء ناصر», "children of"
    static let kids: [String: Kids] = {
        var d: [String: Kids] = [:]
        func add(_ s: String, _ k: Kids) { for w in set(s) { d[w] = k } }
        add("أبناء ابناء أبنا أولاد عيال بنو بني ذرية نسل أنجال فرع بيت", Kids(form: .construct))
        add("يهال بزران ورعان", Kids(form: .construct))          // Kuwait and the Emirates, Najd
        add("يهاله يهالها بزرانه بزرانها ورعانه ورعانها عيالهم أولادهم أبناؤهم أبنائهم ابناءهم ويهاله وبزرانه وورعانه وعيالهم وأولادهم وأبناؤهم وأبنائهم", Kids(form: .possessive))
        add("عندهم وعندهم لديهم ولديهم عندها وعندها", Kids(form: .possessive))
        add("حفيده وحفيده", Kids(form: .possessive, sex: .male, grand: true)); add("حفيدته وحفيدته", Kids(form: .possessive, sex: .female, grand: true))
        add("بناتهم وبناتهم", Kids(form: .possessive, sex: .female))
        add("اليهال البزران الورعان", Kids(form: .label))
        add("بنون", Kids(form: .construct, sex: .male))
        add("بنات", Kids(form: .construct, sex: .female))
        add("أحفاد", Kids(form: .construct, grand: true))
        add("أبناؤه أبنائه ابناءه أبناؤها أبنائها أبناءها أولاده أولادها عياله عيالها أبناه ذريته ذريتها أنجاله وأبناؤه وأبنائه وابناءه وأبناؤها وأبنائها وأولاده وأولادها وعياله وعيالها وذريته له لها وله ولها عنده وعنده لديه ولديه أنجب وأنجب أنجبت أعقب وأعقب", Kids(form: .possessive))
        add("بناته بناتها وبناته وبناتها", Kids(form: .possessive, sex: .female))
        add("أحفاده أحفادها وأحفاده", Kids(form: .possessive, grand: true))
        add("الأبناء الأولاد العيال الذرية", Kids(form: .label)); add("الأحفاد", Kids(form: .label, grand: true))
        add("الذكور البنون البنين", Kids(form: .label, sex: .male))
        add("البنات الإناث", Kids(form: .label, sex: .female))
        add("çocukları çocuğu evlatları çocukların", Kids(form: .possessive))
        add("oğulları", Kids(form: .possessive, sex: .male))
        add("kızları", Kids(form: .possessive, sex: .female))
        add("torunları", Kids(form: .possessive, grand: true))
        add("çocuklar evlatlar", Kids(form: .label))
        add("oğullar erkekler erkek", Kids(form: .label, sex: .male))
        add("kızlar kız", Kids(form: .label, sex: .female))
        add("عيالي أولادي أبنائي çocuklarım çocuklarımız", Kids(form: .label))
        add("بناتي kızlarım", Kids(form: .label, sex: .female))
        add("oğullarım", Kids(form: .label, sex: .male))
        add("children kids", Kids(form: .label))
        add("sons", Kids(form: .label, sex: .male))
        add("daughters", Kids(form: .label, sex: .female))
        add("grandchildren", Kids(form: .label, grand: true))
        return d
    }()
    /// Words between "children" and the names: «وله من الأبناء», «أبناؤه هم», "three", …
    static let fill: [String: Sex?] = {
        var d: [String: Sex?] = [:]
        for w in set("مسميه مسميها مسمينه سميناه سماه سماها أسماه أسماها سموه سموها اسمه اسمها اسمهم أسماؤهم أسمائهم اسماهم أساميهم isimleri adları واحد واحدة هو هي وهو وهي اثنان اثنين كلهم فقط only من هم وهم هن وهن كل التالي التالية كالتالي ابنان ابنين ولدان ولدين الأبناء الأولاد الولد الذرية العيال أبناء أولاد ابن ولد ثلاثة أربعة خمسة ستة سبعة ثمانية تسعة عشرة are is were namely two three four five six seven iki uc dort bes alti yedi sekiz dokuz on tane adet") { d[w] = .some(nil) }
        for w in set("ابنتان ابنتين بنتان بنتين بنات البنات الإناث بنت daughters") { d[w] = .some(.female) }
        for w in set("الذكور ذكور sons") { d[w] = .some(.male) }
        return d
    }()
    static let sonJoin = set("بن ابن ولد bin ibn ibni"), daughterJoin = set("بنت bint binti")
    static let turkishSon = "oglu", turkishDaughter = "kizi"

    /// Somebody has passed away. `before`: may stand in front of the name.
    static let deadOne = phrases("الله يرحمه ويسكنه فسيح جناته|الله يرحمها ويسكنها فسيح جناته|الله يرحمها ويغفر لها|الله يرحمه ويسكنه الجنة|الله يرحمه ويجعل مثواه الجنة|رحمه الله تعالى وأسكنه فسيح جناته|رحمه الله وأسكنه فسيح جناته|رحمها الله وأسكنها فسيح جناته|رحمها الله وأسكنها فسيح جناتها|أسكنه الله فسيح جناته|وأسكنه فسيح جناته|رحمه الله وجعل مثواه الجنة|وجعل مثواه الجنة|الله يرحمه|الله يرحمها|رحمه الله وغفر له|رحمها الله وغفر لها|رحمه الله تعالى|رحمها الله تعالى|رحمه الله|رحمها الله|رحمة الله عليه|رحمة الله عليها|عليه رحمة الله|يرحمه الله|يرحمها الله|غفر الله له|غفر الله لها|الله يغفر له|الله يرحمه ويغفر له|الله يرحمه برحمته الواسعة|طيب الله ثراه|تغمده الله بواسع رحمته|تغمده الله برحمته|تغمدها الله برحمتها|توفاه الله|توفى الله|انتقل إلى رحمة الله|انتقلت إلى رحمة الله|في ذمة الله|متوفى|متوفي|متوفاة|متوفيه|توفي|توفيت|ميت|رحمه|مرحوم|vefat etti|vefat etmiş|vefat|ölü|allah rahmet eylesin|allah rahmet etsin|mekanı cennet olsun|nur içinde yatsın|rahmetli oldu|passed away|may god have mercy on him|may allah have mercy on him|may god have mercy on her|rest in peace|rip|deceased|died|dead")
    static let deadBefore = phrases("المرحوم بإذن الله|المرحومة بإذن الله|المرحوم|المرحومة|المغفور له بإذن الله|المغفور له|المغفور لها|الراحل|الراحلة|الفقيد|الفقيدة|merhum|merhume|rahmetli|rahmetlik|the late|late")
    static let deadTwo = phrases("رحمهما الله|الله يرحمهما|غفر الله لهما")
    static let deadAll = phrases("الله يرحمهم ويغفر لهم جميعا|الله يرحمهم ويغفر لهم|رحمهم الله وغفر لهم|رحمهم الله واسكنهم فسيح جناته|الله يرحمهم ويسكنهم فسيح جناته|الله يرحمهم ويسكنهم الجنة|الله يرحمهم برحمته|الله يغفر لهم ويرحمهم|رحمهم الله جميعا|رحمهم الله|الله يرحمهم جميعا|الله يرحمهم|غفر الله لهم|يرحمهم الله|رحمة الله عليهم|hepsi rahmetli|hepsi vefat etti|all deceased|all passed away|allah rahmet eylesin hepsine")
    /// Words of good wish for the living; they are left out.
    static let wishes = phrases("والله ولي التوفيق|والله الموفق|وبالله التوفيق|وصلى الله على نبينا محمد وعلى آله وصحبه أجمعين|وصلى الله على نبينا محمد|الحمد لله رب العالمين|والحمد لله|الحمد لله|والله أعلم|إن شاء الله|بإذن الله|حفظه الله ورعاه|حفظها الله|حفظه الله|الله يحفظه|الله يحفظها|حفظهم الله|الله يحفظهم|أطال الله عمره|الله يطول عمره|سلمه الله|أصلحه الله|ما شاء الله|تبارك الله|allah korusun|allah bağışlasın|maşallah|mashallah")
    /// Remarks that say there are no children, or tell how somebody died: kept as a note.
    static let remarks = phrases("çocukken vefat|çocukken vefat etti|çocukken vefat etmiş|küçükken vefat|bebekken vefat|genç yaşta vefat|genç yaşta vefat etti|genç yaşta vefat etmiş|ما تزوج|ما تزوجت|لم تتزوج|عزابي|عزباء|لم ينجب|ما خلف|hiç evlenmedi|evlenmedi|evlenmemiş|never married|had no children|has no children|no children|without children|ليس عنده أبناء|ليس عنده أولاد|ما عنده عيال|ما عنده أولاد|ما عنده أبناء|ما له عيال|ماله عيال|ما عندها عيال|ما عنده أحد|فلم يعقب|ولم يعقب|لم يرزق بأبناء|لا يوجد|لايوجد|لا أحد|yok|none|توفي صغيرا|توفيت صغيرة|مات صغيرا|توفي طفلا|توفي ولم يعقب|لم يعقب|لا عقب له|بلا عقب|ليس له عقب|ليس له أبناء|ليس له أولاد|بدون أبناء|بلا أبناء|ليس له ذرية|لا يوجد له أبناء|لم يتزوج|أعزب|عقيم|غير متزوج|متزوج|متزوجة|أرمل|أرملة|مطلقة|مخطوب|مخطوبة|شهيد|الشهيد|küçükken vefat etti|küçük yaşta vefat etti|bebekken vefat etti|çocuğu yok|çocuksuz|bekar|evli|dul|nişanlı|boşanmış|şehit|no children|unmarried|single|married|widowed|divorced|engaged|died young|died in childhood|died as a child")
    static let remarkDead = phrases("çocukken vefat|çocukken vefat etti|çocukken vefat etmiş|küçükken vefat|bebekken vefat|genç yaşta vefat|genç yaşta vefat etti|genç yaşta vefat etmiş|توفي صغيرا|توفيت صغيرة|مات صغيرا|توفي طفلا|توفي ولم يعقب|شهيد|الشهيد|küçükken vefat etti|küçük yaşta vefat etti|bebekken vefat etti|şehit|died young|died in childhood|died as a child")

    static let bornWords = set("مواليد ولد ولدت ولادة ميلاد الميلاد تولد doğum doğumlu dogum dogdu born birth b")
    static let diedWords = set("ت مات ماتت توفي توفيت المتوفى وفاة الوفاة وفاته متوفى توفى vefat vefatı öldü ölüm ö v died death deceased")
    static let dateFill = set("عام سنة في بتاريخ سنه تاريخ yılında yili yil tarihi in on year")
    static let era = set("ه هـ هجري هجرية م ميلادي ميلادية hicri miladi h ah ad ce")
    static let about = set("نحو حوالي تقريبا قرابة حدود civarı civarında yaklaşık about around circa ca c")

    /// «ناصر تزوج من نورة وأنجبت له:»
    static let married = set("تزوج وتزوج متزوج ومتزوج فتزوج"), bore = set("أنجبت وأنجبت فأنجبت أنجب وأنجب ورزق رزق منها ومنها وولدت ولدت")
    static let mother = set("أمه أمها أمهم أمهن والدته والدتها والدتهم الأم والدة annesi anneleri anne mother")
    static let wife = set("زوجته زوجة الزوجة زوجاته زوجها الزوج حرمه حرم وزوجته أرملته طليقته eşi eşleri karısı hanımı kocası wife wives husband spouse")
    static let brother = set("أخوه أخوهم وأخوه أخوها kardeşi ağabeyi abisi brother"), sister = set("أخته أختهم وأخته أختها ablası kızkardeşi sister")
    static let nameLabel = set("الاسم اسم isim adı ad name kök الجذر الجد جد جدنا المؤسس الأصل dede dedemiz atamız kurucu ceddimiz grandfather founder ancestor")
    /// Those of them that mean the oldest one.
    static let founderLabel = nameLabel.subtracting(set("الاسم اسم isim adı ad name"))
    /// «الجد الأكبر:», "büyük dede:"
    /// «جد العائلة راشد», "Ailenin büyüğü Mehmet": two words in front of the oldest one.
    static let headOf = set("جد مؤسس عميد كبير الجد ailenin ailemizin aile sülalenin"), headOfWhat = set("العائلة العايلة العيلة الأسرة القبيلة الفخذ العشيرة büyüğü büyüğümüz kurucusu atası dedesi")
    static let greatest = set("الأكبر الكبير المؤسس الأول büyük en the great our")
    /// «عيال جدي صالح»: how the writer is related to him
    static let kin = set("جدي جدنا ابوي أبوي أبي والدي والدنا الوالد الجد عمي العم خالي الخال أخوي اخوي أخي dedem dedemiz babam babamız amcam amcamız dayım my our grandfather uncle father")
    /// Behind a heading: «أبناء ناصر هم:»
    /// In front of a heading: «هذه أسماء أبناء ناصر»
    static let lead = set("أسماء الأسماء قائمة كل جميع أما وأما كذلك وكذلك أيضا the")
    /// «الجد سعيد»: says who he is, but is no part of his name
    /// "Nasuh dedenin çocukları", "Raşit amca"
    static let turkishKin = set("dedenin amcanın babanın halanın teyzenin dayının ninenin abinin ablanın beyin hanımın"), turkishKinPlain = set("dede amca hala teyze dayı nine abi abla bey hanım")
    static let turkishOrder = set("tek biricik bir büyük küçük ortanca ilk öz"), turkishWere = set("var vardı vardır varmış olmuş oldu")
    /// The rest of a line that tells a story about the founder
    static let story = set("gelmiş geldi göç göçmüş yaşamış yaşardı doğmuş kurmuş كان هاجر سكن جاء عاش نزح came lived moved settled")
    static let founder = set("büyükdedem büyükdedemiz الجد جدنا المؤسس dedemiz dedem atamız ceddimiz kurucu founder grandfather my our")
    /// "Babamın adı Hüseyin", «جدي اسمه صالح»
    static let kinOf = set("babamın babamızın dedemin dedemizin ceddimizin annemin father's grandfather's fathers grandfathers"), isNamed = set("adı ismi اسمه اسمها سماه سماها أسماه أسماها سموه سموها name")
    static let siblings = set("kardeş kardeştik kardeştiler kardeşler kardeşiz kardeşti إخوة أخوة اخوان إخوان brothers siblings")
    static let turkishKid = set("oğlu kızı çocuğu evladı oğlan kız erkek çocuk çocukları oğulları kızları"), englishKid = set("sons daughters children kids son daughter child")
    static let trailing = set("هم وهم هن وهن كالتالي التالي التالية كالآتي الآتي are is follows had has have şunlar şöyle şunlardır")
    static let childless = phrases("عقيم|عاقر|çocukken ölmüş|çocukken öldü|küçükken ölmüş|küçükken öldü|bebekken ölmüş|bebekken öldü|genç yaşta öldü|genç yaşta ölmüş|çocukken vefat|çocukken vefat etti|çocukken vefat etmiş|küçükken vefat|küçükken vefat etti|bebekken vefat|bebekken vefat etti|genç yaşta vefat|genç yaşta vefat etti|genç yaşta vefat etmiş|توفي صغيرا|توفيت صغيرة|مات صغيرا|ماتت صغيرة|توفي طفلا|died young|died in childhood|died as a child|ما تزوج|ما تزوجت|لم تتزوج|لم يتزوج|أعزب|عزابي|عزباء|غير متزوج|لم ينجب|ما خلف|توفي ولم يعقب|bekar|hiç evlenmedi|evlenmedi|evlenmemiş|never married|unmarried|single|had no children|has no children|ليس عنده أبناء|ليس عنده أولاد|لا يوجد|لايوجد|لا أحد|لم يعقب|لا عقب له|بلا عقب|ليس له عقب|ليس له أبناء|ليس له أولاد|بدون أبناء|بلا أبناء|ليس له ذرية|لا يوجد له أبناء|çocuğu yok|çocukları yok|çocuksuz|yok|no children|none|without children|ما عنده عيال|ما عنده أولاد|ما عنده أبناء|ما له عيال|ماله عيال|ما عندها عيال|ما عنده أحد|فلم يعقب|ولم يعقب|لم يرزق بأبناء")
    static let fatherLabel = set("الأب الوالد والده أبوه baba babası father")
    static let generation = set("الجيل جيل kuşak kuşağı nesil generation gen")
    static let girlMark = set("بنت ابنة أنثى kız kızı daughter female f girl"), boyMark = set("ابن ولد ذكر erkek oğlu son male m boy")

    /// A line that starts with one of these is the title of the list.
    static let title = set("aile soy soyağacımız soyağacı sülalemiz ailemiz شجرة مشجرة عائلة أسرة قبيلة عشيرة آل نسب سلالة tree family genealogy")
    static let titleEnd = set("ailesi soyağacı şeceresi sülalesi sülale sülalemiz ailemiz soyumuz şeceremiz family tree ağacı")
    /// A line with one of these is a message, not a list.
    static let prose = set("حياك حياكم حياكم مرحبا مساء بسم جزاكم وجزاكم جزاك وجزاك بارك وبارك تحياتي سلمت olsun sağol sağolun eyvallah kolay السلام عليكم وعليكم ورحمة وبركاته هذه هذا هؤلاء هاذي هذي الأسماء شكرا مشكور يا إلى كيف متى أين هل ليش وش ايش اللي الذي التي عندنا عندكم أرجو أرسل ارسل ارسلوا نسيت تأكد تأكدوا يعطيك العافية الخير اخوي أخوي عمي خالي ابوي أبوي جدي تم مرفق صورة فيديو أضف ضيف اضافة تعديل القائمة قائمة لكم لك فيه فيها ناقص باقي الباقي merhaba selam selamün aleyküm teşekkürler bunlar bunu listesi liste isimleri isimler lütfen arkadaşlar abi abla unuttum ekle eksik var yok için nasıl hello hi thanks thank please here names list missing the this that these those you your my our add forgot")
    static let conj: Set<String> = ["و", "ve", "and", "ile"]
}
