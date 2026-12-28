import AroumaCore
import Foundation

private func t(_ ar: String, _ tr: String, _ en: String) -> Text3 { Text3(ar: ar, tr: tr, en: en) }

/// Every text of the app that does not come from the core, in Arabic, Turkish and English side by side.
/// The language is chosen inside the app and changes at once, so the texts are read from here and not from the system's language.
enum T {
    /// End of the name of the sample pictures of a language.
    static let ofPicture = t("", "_tr", "_en")
    // general
    static let back = t("رجوع", "Geri", "Back")
    static let edit = t("تعديل", "Düzelt", "Edit")
    static let save = t("حفظ", "Kaydet", "Save")
    static let done = t("تم", "Bitti", "Done")
    static let close = t("إغلاق", "Kapat", "Close")
    static let next = t("التالي", "Sonraki", "Next")
    static let add = t("إضافة", "Ekle", "Add")
    static let undo = t("تراجع", "Geri al", "Undo")
    static let delete = t("حذف", "Sil", "Delete")
    static let cancel = t("إلغاء", "Vazgeç", "Cancel")
    static let ok = t("حسنًا", "Tamam", "OK")
    static let retry = t("حاول مرة أخرى", "Tekrar deneyin", "Try again")
    static let settings = t("الإعدادات", "Ayarlar", "Settings")
    static let language = t("اللغة", "Dil", "Language")
    static let brand = t("أرومة", "Arouma", "Arouma")
    static let notNow = t("لاحقًا", "Sonra", "Later")

    // welcome
    static let welcomePicture = t("شجرة عائلة مذهّبة على أخضر داكن", "Koyu yeşil üzerine altınla işlenmiş aile ağacı", "A family tree in gold on deep green")
    static let welcomeTitle = t("أصلٌ يجمعكم", "Kökünüz bir", "One root, one family")
    static let welcomeText = t("اكتب أسماء عائلتك، لتصير مشجّرةً تليق بمجلسكم.", "Ailenizin isimlerini yazın, evinizin en değerli tablosu olsun.", "Write your family’s names, and they become a tree worthy of your home.")
    static let welcomeStart = t("ابدأ شجرة عائلتك", "Aile ağacınıza başlayın", "Start your family tree")
    static let welcomeBranch = t("وصلني فرعٌ من قريبٍ لأكمله", "Akrabamın gönderdiği dalı tamamla", "Complete a branch a relative sent me")
    static let welcomeBackup = t("لديّ نسخة محفوظة", "Yedekten geri yükle", "I have a saved copy")
    static let welcomeFree = t("جرّب كل شيء مجانًا، ولا تدفع إلا إذا أعجبتك اللوحة.", "Her şeyi ücretsiz deneyin, tabloyu beğenirseniz ödeyin.", "Try everything for free. Pay only if you like the artwork.")
    static let howToOpen = t("كيف تفتح ما وصلك؟", "Gelen dosyayı nasıl açarsınız?", "How to open what you received")
    static let howToOpen1 = t("افتح رسالة قريبك في الواتساب، واضغط الملف المرفق.", "Akrabanızın WhatsApp mesajındaki dosyaya dokunun.", "Tap the file in your relative’s WhatsApp message.")
    static let howToOpen2 = t("اضغط زر المشاركة، واختر أرومة. يُفتح الفرع هنا.", "Paylaş düğmesine basın, Arouma’yı seçin. Dal burada açılır.", "Tap the share button and choose Arouma. The branch opens here.")
    static let howToOpen3 = t("إن كنت حفظت الملف في جوالك، فاختره من هنا:", "Dosyayı telefonunuza kaydettiyseniz buradan seçin:", "If you saved the file on your phone, choose it here:")
    static let howToOpenSaved = t("اختر الملف المحفوظ", "Kayıtlı dosyayı seç", "Choose the saved file")

    // start
    static let startTitle = t("من أين تبدأ شجرتكم؟", "Ağacınız kiminle başlıyor?", "Where does your tree begin?")
    static let editTitle = t("تعديل العائلة", "Aileyi düzenle", "Edit the family")
    static let familyName = t("اسم العائلة", "Aile adı", "Family name")
    static let familyNameHint = t("اكتبه كما تحب أن يظهر على اللوحة.", "Tabloda nasıl görünmesini istiyorsanız öyle yazın.", "Write it as you would like it to appear on the artwork.")
    static let familyNameSample = t("آل وارف", "Çınar Ailesi", "The Al Warif Family")
    static let founder = t("أقدم جدّ تعرفونه", "Bildiğiniz en eski dede", "The oldest ancestor you know")
    static let founderHint = t("وإن عرفتم لاحقًا جدًّا أقدم منه، فأضيفوه فوقه.", "Sonradan daha eskisini öğrenirseniz üstüne eklersiniz.", "If you learn of an older one later, you can add him above.")
    static let founderSample = t("حمد بن راشد", "Hamdi Çınar", "Hamad bin Rashid")
    static let startTree = t("ابدأ الشجرة", "Ağacı başlat", "Start the tree")
    static let haveList = t("عندي قائمة جاهزة: Excel أو واتساب", "Hazır listem var: Excel ya da WhatsApp", "I have a list: Excel or WhatsApp")
    static let whichScript = t("بأي حروف تُكتب الأسماء على اللوحة؟", "Tablodaki isimler hangi yazıyla yazılsın?", "In which letters should the names on the artwork be written?")
    static let scriptLatin = t("بالحروف اللاتينية", "Türkçe", "Latin letters")
    static let scriptArabic = t("بالحروف العربية", "Arap harfleriyle", "Arabic letters")
    static let scriptNote = t("أنت تعتمد كتابة كل اسم بالعربية. انظر القائمة", "Her ismin Arapça yazılışını siz onaylarsınız. Listeyi görün", "You confirm how each name is written in Arabic. See the list")
    static let titlePreview = t("معاينة اسم العائلة على اللوحة", "Tabloda aile adı önizlemesi", "Preview of the family name on the artwork")
    static let addAncestor = t("أضيفوا جدًّا أقدم منه", "Daha eski bir dede ekle", "Add an older ancestor")
    static let addAncestorHint = t("يصير هو أصل الشجرة، وتبقى كل الأسماء تحته.", "Ağacın kökü o olur, bütün isimler altında kalır.", "He becomes the root of the tree, and every name stays below him.")
    static let nameMissing = t("اكتب اسم العائلة واسم أقدم جدّ أولًا.", "Önce aile adını ve en eski dedeyi yazın.", "First write the family name and the oldest ancestor.")
    static let addHisFather = t("إضافة أبيه", "Babasını ekle", "Add his father")

    // adding names
    static let eldestHint = t("ابدأ بالابن الأكبر، ثم الذي يليه.", "En büyük çocuktan başlayın, sırayla yazın.", "Begin with the eldest, then the next in age.")
    static let eldestField = t("اسم الابن الأكبر", "En büyük çocuğun ismi", "Name of the eldest child")
    static let nextField = t("الاسم التالي", "Sıradaki isim", "Next name")
    static let nextDaughterField = t("اسم الابنة", "Kızının ismi", "Name of the daughter")
    static let writeName = t("اكتب الاسم", "İsmi yazın", "Write the name")
    static let addName = t("أضف", "Ekle", "Add")
    static let son = t("ابن", "Erkek", "Son")
    static let daughter = t("ابنة", "Kız", "Daughter")
    static let sonOrDaughter = t("ابن أم ابنة", "Erkek mi kız mı", "Son or daughter")
    static let lateM = t("متوفّى", "Vefat etti", "Deceased")
    static let lateF = t("متوفّاة", "Vefat etti", "Deceased")
    static let allAtOnce = t("أو أدخل الأسماء كلها مرة واحدة:", "Ya da bütün isimleri bir seferde ekleyin:", "Or enter all the names at once:")
    static let wayPaste = t("لصق قائمة", "Liste yapıştır", "Paste a list")
    static let wayExcel = t("ملف Excel", "Excel dosyası", "Excel file")
    static let wayVoice = t("إملاء بالصوت", "Sesle yaz", "Dictate")
    static let changePlace = t("غيّر ترتيبه بين إخوته", "Kardeşler arasındaki sırasını değiştir", "Change the order among siblings")
    static let moveUp = t("إلى الأعلى", "Yukarı", "Move up")
    static let moveDown = t("إلى الأسفل", "Aşağı", "Move down")
    static let speakNow = t("قل الأسماء واحدًا بعد الآخر، وتوقف قليلًا بعد كل اسم.", "İsimleri sırayla söyleyin, her isimden sonra biraz bekleyin.", "Say the names one after the other, with a short pause after each.")
    static let heard = t("سمعنا هذه الأسماء. اضغط اسمًا لحذفه.", "Şu isimleri duyduk. Çıkarmak için isme dokunun.", "We heard these names. Tap a name to leave it out.")
    static let voiceStop = t("انتهيت", "Bitirdim", "I am finished")
    static let voiceWho = t("أبناء أم بنات؟", "Erkek mi, kız mı?", "Sons or daughters?")
    static let sons = t("أبناء", "Erkek", "Sons")
    static let daughters = t("بنات", "Kız", "Daughters")
    static let voiceListening = t("نسمعك الآن", "Dinliyoruz", "Listening")
    static let voiceNoAccess = t("اسمح للتطبيق باستخدام الميكروفون والتعرّف على الكلام من إعدادات الجوال.", "Telefon ayarlarından mikrofona ve konuşma tanımaya izin verin.", "Allow the microphone and speech recognition in the phone’s settings.")
    static let voiceNotHere = t("لا يستطيع جوالك كتابة الكلام بهذه اللغة دون إنترنت، ونحن لا نرسل صوتك إلى الإنترنت. استخدم زر الميكروفون في لوحة المفاتيح.", "Telefonunuz bu dili kendi başına yazıya çeviremiyor, biz de sesinizi internete göndermiyoruz. Klavyedeki mikrofon tuşunu kullanabilirsiniz.", "Your phone cannot write down speech in this language by itself, and we do not send your voice to the internet. Use the microphone key on the keyboard.")
    static let phoneSettings = t("إعدادات الجوال", "Telefon ayarları", "Phone settings")

    // spelling in Arabic letters
    static let spellTitle = t("كتابة الأسماء بالعربية", "İsimlerin Arapça yazılışı", "The names in Arabic letters")
    static let spellText = t("صحّحوها كما تكتبها عائلتكم. وهكذا تُكتب على اللوحة.", "Aileniz nasıl yazıyorsa öyle düzeltin. Tabloya bu haliyle yazılır.", "Correct them to the way your family writes them. This is how they appear on the artwork.")
    static let confirm = t("اعتماد", "Onayla", "Confirm")
    static let inArabic = t("بالحروف العربية", "Arap harfleriyle", "in Arabic letters")
    static let spellDone = t("كل الأسماء معتمدة.", "Bütün isimler onaylandı.", "Every name is confirmed.")

    // pasting and files
    static let pasteTitle = t("الصق الأسماء كما هي عندك", "İsimleri yapıştırın", "Paste the names as you have them")
    static let pasteText = t("من الواتساب أو الملاحظات: اسمٌ في كل سطر، أو نسبٌ كامل. ونفهم أيضًا: رحمه الله، ت 1445هـ.", "WhatsApp’tan ya da notlardan, her satıra bir baba ve çocukları. “Rahmetli” ve “ö. 2023” yazabilirsiniz.", "From WhatsApp or your notes: one name on each line, or a full lineage. We also understand “deceased” and “d. 2023”.")
    static let pasteSample = t("عبدالله بن خالد بن ناصر\nزايد بن خالد\nسليمان بن سعد: فهد، هزاع", "Nasuh oğlu Halit: Abdullah, Ziya, Nasuh\nSadık oğlu Selman: Hasan, Fatih", "Khalid son of Nasir: Abdullah, Zayid\nSulayman son of Saad: Fahad")
    static let pasteAdd = t("صحيح، أضفهم", "Doğru, ekle", "Correct, add them")
    static let haveExcel = t("عندي ملف Excel", "Excel dosyam var", "I have an Excel file")
    static let other = t("غيره", "Başkası", "Someone else")
    static let chooseFather = t("اختر الأب", "Babasını seçin", "Choose the father")
    static let answerLater = t("يمكنك الإجابة الآن أو لاحقًا. لا يضيع أي سطر.", "Şimdi ya da sonra cevaplayabilirsiniz. Hiçbir satır kaybolmaz.", "You can answer now or later. No line is lost.")
    static let keepForLater = t("احفظها وأجيب لاحقًا", "Sakla, sonra cevaplarım", "Keep them, I will answer later")
    static let readWithRest = t("لا يحتاج شيء جوابك. في الأسفل أسطر لم نضفها، فانظر فيها.", "Cevap bekleyen soru yok. Eklemediğimiz satırlar aşağıda, bir göz atın.", "Nothing needs your answer. The lines we left out are below, please have a look.")
    static let unreadLines = t("كُتب في الرد أيضًا", "Cevapta ayrıca yazılanlar", "Also written in the answer")
    static let allRead = t("كل الأسطر مفهومة.", "Bütün satırlar anlaşıldı.", "Every line was understood.")
    static let knownColumns = t("عرفنا الأعمدة: ", "Sütunları tanıdık: ", "Columns found: ")
    static let chooseFile = t("اختر ملفًا", "Dosya seçin", "Choose a file")
    static let chooseFileText = t("ملف Excel أو CSV فيه اسم كل فرد واسم أبيه.", "İçinde her kişinin ve babasının ismi olan bir Excel ya da CSV dosyası.", "An Excel or CSV file with each person’s name and the father’s name.")
    static let skippedLines = t("أسطر لم نضفها", "Eklemediğimiz satırlar", "Lines we left out")
    static let takenAsDaughters = t("حسبناهن بنات من أسمائهن: ", "İsminden kız saydıklarımız: ", "Read as daughters, from their names: ")
    static let takenAsSons = t("حسبناهم أبناء، فراجعهم: ", "Erkek saydık, bir bakın: ", "Read as sons, please check: ")
    static let knownAlready = t("موجودون في الشجرة من قبل: ", "Ağaçta zaten olanlar: ", "Already in the tree: ")
    static let changeAnswer = t("غيّر الجواب", "Cevabı değiştir", "Change the answer")
    static let thrownOut = t("حذفنا: ", "Çıkarılanlar: ", "Left out: ")
    static let openQuestions = t("أسماء تنتظر جوابك", "Cevabınızı bekleyen isimler", "Names waiting for your answer")
    static let fatherName = t("اسم الأب", "Babasının ismi", "The father’s name")

    // branches
    static let branchTitle = t("إرسال فرع لقريب", "Akrabaya dal gönder", "Send a branch to a relative")
    static let branchHead = t("لكل فرعٍ من يعرفه", "Her dalı bilen yazsın", "Each branch has someone who knows it")
    static let branchText = t("أرسل الفرع لأحد أبناء العم في الواتساب، يكمله ويعيده إليك، وأنت تعتمده.", "Dalı WhatsApp’tan bir akrabanıza gönderin. Tamamlayıp geri yollar, siz onaylarsınız.", "Send the branch to a relative on WhatsApp. They complete it and send it back, and you approve it.")
    static let branchSafe = t("لا يصله إلا فرعه، ولا يتغير شيء في شجرتكم قبل موافقتك.", "Ona yalnız kendi dalı gider. Siz onaylamadan ağaç değişmez.", "Only that branch is sent. Nothing in your tree changes before you approve.")
    static let branchHow = t("كيف يكمله قريبك؟", "Akrabanız nasıl tamamlasın?", "How will your relative complete it?")
    static let hasIPhone = t("معه آيفون", "iPhone’u var", "They have an iPhone")
    static let hasIPhoneText = t("يكمله في التطبيق", "Uygulamada tamamlar", "They complete it in the app")
    static let hasOther = t("معه جوال آخر", "Başka telefonu var", "They have another phone")
    static let hasOtherText = t("تصله قائمة مكتوبة، يصححها ويعيدها", "Yazılı bir liste gider, düzeltip geri yollar", "They receive a written list, correct it and send it back")
    static let sendTo = t("لمن ترسله؟", "Kime gönderiyorsunuz?", "Who are you sending it to?")
    static let branchOwn = t("أكملته بنفسي", "Bu dalı kendim tamamladım", "I completed it myself")
    static let branchNotOwn = t("لم يكتمل بعد", "Henüz tamam değil", "Not complete yet")
    static let branchCancel = t("ألغِ الإرسال", "Gönderimi iptal et", "Cancel sending")
    static let branchAgain = t("أرسله مرة أخرى", "Tekrar gönder", "Send it again")
    static let branchAnswer = t("وصلني الرد في رسالة", "Cevap mesajla geldi", "The answer came as a message")
    static let branchNone = t("أضف أبناء الجد الأول، فيصير لكل واحدٍ منهم فرع.", "Önce en eski dedenin çocuklarını ekleyin. Her biri bir dal olur.", "First add the children of the oldest ancestor. Each of them becomes a branch.")
    static let branchFileNote = t("هذا فرعكم من شجرة العائلة. حمّل تطبيق «أرومة» من App Store، ثم اضغط الملف المرفق، فزر المشاركة، واختر أرومة. أكمل الأسماء وأعده إليّ.", "Aile ağacımızın sizin dalınız. App Store’dan “Arouma” uygulamasını indirin, ekteki dosyaya dokunup paylaş düğmesinden Arouma’yı seçin. İsimleri tamamlayıp bana geri yollayın.", "This is your branch of our family tree. Get the app “Arouma” from the App Store, tap the attached file, then the share button, and choose Arouma. Complete the names and send it back to me.")
    static let branchBackNote = t("هذا الفرع بعد إكماله. اضغط الملف، ثم زر المشاركة، واختر أرومة لتعتمده.", "Dal tamamlandı. Dosyaya dokunup paylaş düğmesinden Arouma’yı seçin, onaylayın.", "The branch is complete. Tap the file, then the share button, and choose Arouma to approve it.")
    static let noKidsYet = t("بلا أبناء بعد", "Henüz çocuk yok", "No children yet")
    static let addHisKids = t("أضف أبناءه", "Çocuk ekle", "Add children")
    static let addHerKids = t("أضف أبناءها", "Çocuk ekle", "Add children")
    static let onlyThisBranch = t("لا ترى إلا هذا الفرع، ولا تحتاج إلى حساب.", "Yalnız bu dalı görürsünüz. Hesap açmanız gerekmez.", "You see only this branch. No account is needed.")
    static let sendBackTo = t("أعده إلى المُرسل", "Gönderene geri yolla", "Send it back")
    static let yourName = t("اسمك", "İsminiz", "Your name")
    static let yourNameHint = t("ليعرف المُرسل من أكمله.", "Gönderen, kimin tamamladığını bilsin.", "So that the sender knows who completed it.")
    static let approveBranch = t("اعتماد الفرع", "Dalı onayla", "Approve the branch")
    static let backWithNote = t("أعده إليه بملاحظة", "Notla geri yolla", "Send it back with a note")
    static let allChanges = t("كل التغييرات", "Bütün değişiklikler", "All changes")
    static let accept = t("اقبل هذا التغيير", "Bu değişikliği kabul et", "Accept this change")
    static let leave = t("اتركه كما كان", "Eskisi gibi bırak", "Leave it as it was")
    static let leftAsWas = t("بقي كما كان", "Eskisi gibi kaldı", "Left as it was")
    static let noteField = t("ملاحظتك", "Notunuz", "Your note")

    // the tree
    static let whoAreYou = t("من أنت في الشجرة؟", "Ağaçta hangisi sizsiniz?", "Who are you in the tree?")
    static let whoAreYouText = t("اختر اسمك مرةً واحدة، فنخبرك بصلتك بكل اسم.", "İsminizi seçin, kim neyiniz olur söyleyelim.", "Choose your name once, and we tell you how everyone is related to you.")
    static let chooseMe = t("اختيار اسمي", "İsmimi seç", "Choose my name")
    static let whoLater = t("لاحقًا، أو لستُ في الشجرة", "Sonra ya da ağaçta yokum", "Later, or I am not in the tree")
    static let keepCopy = t("احفظ نسخة من الأسماء", "Ağacı yedekle", "Save a copy of the names")
    static let nameList = t("قائمة الأسماء", "İsim listesi", "List of names")
    static let searchLabel = t("ابحث بالاسم أو النسب", "İsimle ya da babasıyla arayın", "Search by name or lineage")
    static let relationTo = t("صلتك به", "Akrabalık", "Relation")
    static let relationToHer = t("صلتك بها", "Akrabalık", "Relation")
    static let addKids = t("إضافة أبناء", "Çocuk ekle", "Add children")
    static let hisPage = t("بياناته", "Bilgileri", "Details")
    static let herPage = t("بياناتها", "Bilgileri", "Details")
    static let editDetails = t("تعديل بياناته", "Bilgilerini düzelt", "Edit details")
    static let editDetailsF = t("تعديل بياناتها", "Bilgilerini düzelt", "Edit details")
    static let closeCard = t("إغلاق البطاقة", "Kartı kapat", "Close the card")
    static let sendHisBranch = t("إرسال فرعه", "Dalını gönder", "Send branch")
    static let sendHerBranch = t("إرسال فرعها", "Dalını gönder", "Send branch")
    static let tabTree = t("الشجرة", "Ağaç", "Tree")
    static let tabCollection = t("اللوحات", "Tablolar", "Artworks")
    static let tabFiles = t("ملفاتي", "Dosyalarım", "My files")
    static let navigation = t("التنقل", "Gezinme", "Navigation")
    static let drawing = t("نرسم شجرتكم", "Ağacınız çiziliyor", "Drawing your tree")
    static let drawingArt = t("نرسم لوحتكم", "Tablonuz çiziliyor", "Drawing your artwork")
    static let tooManyNames = t("أسماء عائلتكم أكثر مما تتسع له هذه اللوحة. اختر لوحة أخرى.", "Aileniz bu tabloya sığmayacak kadar kalabalık. Başka bir tablo seçin.", "Your family has more names than this artwork can hold. Please choose another one.")
    static let drawFailed = t("لم نتمكن من الرسم هذه المرة.", "Bu sefer çizilemedi.", "The drawing did not work this time.")
    static let treePicture = t("شجرة العائلة مرسومة. اضغط اسمًا لتفتح بطاقته.", "Çizilmiş aile ağacı. Kartını açmak için bir isme dokunun.", "The drawn family tree. Tap a name to open its card.")
    static let nextStep = t("أكمل الأسماء، أو اختر لوحتك من «اللوحات».", "İsimleri tamamlayın ya da “Tablolar”dan tablonuzu seçin.", "Complete the names, or choose your artwork under “Artworks”.")
    static let tapName = t("اضغط أي اسم في الشجرة", "Ağaçta bir isme dokunun", "Tap any name in the tree")
    static let continueNames = t("متابعة إدخال الأسماء", "İsim eklemeye devam", "Continue adding names")
    static let nobodyLeft = t("أدخلتم أبناء الجميع. اضغط أي اسم في الشجرة لتضيف تحته.", "Herkesin çocukları girildi. Eklemek için ağaçta bir isme dokunun.", "Everyone’s children have been entered. Tap a name in the tree to add below it.")

    // names
    static let tapToCorrect = t("اضغط أي اسم لتصحيحه.", "Düzeltmek istediğiniz isme dokunun.", "Tap any name to correct it.")
    static let branches = t("الفروع", "Dallar", "Branches")
    static let founderAndKids = t("الجد وأبناؤه", "Dede ve çocukları", "The ancestor and his children")
    static let headOfBranch = t("صاحب الفرع", "Dalın başı", "Head of the branch")
    static let headOfTree = t("أقدم جدّ في الشجرة", "Ağacın en eski dedesi", "Oldest ancestor of the tree")
    static let you = t("أنت", "Siz", "You")
    static let sendToElders = t("أرسل القائمة إلى كبار العائلة", "Listeyi aile büyüklerine gönder", "Send the list to the elders of the family")
    static let checkedNext = t("راجعتُ هذه الأسماء، التالي", "Bu isimler tamam, sıradaki", "These names are checked, next")
    static let allChecked = t("راجعتُ كل الأسماء", "Bütün isimlere baktım", "I have checked every name")
    static let duplicates = t("أسماء قد تكون مكررة", "Tekrar edilmiş olabilir", "Possible duplicates")

    // search
    static let nearestFirst = t("الأقرب إليك أولًا", "Önce size en yakın olan", "Nearest to you first")
    static let searchTip = t("اكتب النسب لتصل أسرع، مثل: ناصر بن راشد.", "Daha hızlı bulmak için babasıyla yazın: Raşit oğlu Nasuh.", "Write the lineage to find it faster, for example: Nasir son of Rashid.")
    static let searchMe = t("ابحث عن اسمك واختره.", "İsminizi bulup seçin.", "Find your name and choose it.")
    static let searchFather = t("اختر أباه الصحيح.", "Doğru babayı seçin.", "Choose the right father.")
    static let searchSame = t("اختر الاسم المكرر، فيصير الاسمان شخصًا واحدًا يجمع أبناءهما.", "Tekrar eden ismi seçin. İkisi, bütün çocuklarıyla tek kişi olur.", "Choose the duplicate. The two become one person with all their children.")

    // relation
    static let threadPicture = t("خيط ذهبي يصل بينكما على الشجرة", "Ağaçta ikinizi birleştiren altın ip", "A gold thread joining you both on the tree")
    static let change = t("غيّر", "Değiştir", "Change")
    static let yourMeeting = t("يجمعكما", "Ortak atanız", "Shared ancestor")
    static let threadText = t("يصل الخيط الذهبي كل واحدٍ منكما بالجد الذي يجمعكما.", "Altın ip ikinizi de ortak atanıza bağlar.", "The gold thread joins each of you to the ancestor you share.")
    static let sendRelation = t("إرسال الصلة صورةً", "Görsel olarak gönder", "Send as a picture")

    // person
    static let mercyM = t("رحمه الله وغفر له", "Allah rahmet eylesin", "May God have mercy on him")
    static let mercyF = t("رحمها الله وغفر لها", "Allah rahmet eylesin", "May God have mercy on her")
    static let lateOnArt = t("يظهر اسمه على اللوحة باللون المخصّص لمن انتقل إلى رحمة الله.", "İsmi tabloda, rahmete kavuşanlara ayrılan renkle yazılır.", "The name appears on the artwork in the colour kept for those who have passed away.")
    static let lateOnArtF = t("يظهر اسمها على اللوحة باللون المخصّص لمن انتقل إلى رحمة الله.", "İsmi tabloda, rahmete kavuşanlara ayrılan renkle yazılır.", "The name appears on the artwork in the colour kept for those who have passed away.")
    static let birth = t("الميلاد", "Doğum", "Birth")
    static let death = t("الوفاة", "Vefat", "Death")
    static let kids = t("الأبناء والبنات", "Çocukları", "Children")
    static let mother = t("الأم (اختياري)", "Annesi (isteğe bağlı)", "Mother (optional)")
    static let motherNote = t("لا يُكتب اسم الأم على اللوحة إلا إذا اخترتم ذلك.", "Annenin ismi, siz istemedikçe tabloya yazılmaz.", "The mother’s name is not written on the artwork unless you choose to.")
    static let motherOnArt = t("إظهار أسماء الأمهات على اللوحة", "Annelerin isimleri tabloda yazılsın", "Write the mothers’ names on the artwork")
    static let notes = t("ملاحظات خاصة", "Özel notlar", "Private notes")
    static let notesHint = t("لك وحدك، ولا تُكتب على اللوحة.", "Yalnız size görünür, tabloya yazılmaz.", "Only for you. Never written on the artwork.")
    static let knowRelation = t("اعرف صلتك به", "Neyiniz olduğunu görün", "See how you are related")
    static let knowRelationF = t("اعرف صلتك بها", "Neyiniz olduğunu görün", "See how you are related")

    // editing a person
    static let name = t("الاسم", "İsim", "Name")
    static let birthDate = t("تاريخ الميلاد", "Doğum tarihi", "Date of birth")
    static let deathDate = t("تاريخ الوفاة", "Vefat tarihi", "Date of death")
    static let dateHint = t("تكفي السنة، أو اكتب: نحو 1340هـ.", "Yalnız yıl da yeter. Bilmiyorsanız “1920 civarı” yazın.", "The year is enough, or write: about 1920.")
    static let dateWrong = t("لم نفهم هذا التاريخ. اكتب مثلًا: 1402هـ أو 12 رجب 1402هـ.", "Bu tarihi anlayamadık. Örnek: 1982 ya da 24 Şubat 1982.", "We did not understand this date. For example: 1982 or 24 February 1982.")
    static let moveToFather = t("نقله مع أبنائه إلى أبٍ آخر", "Çocuklarıyla başka bir babaya taşı", "Move with children to another father")
    static let moveToFatherF = t("نقلها مع أبنائها إلى أبٍ آخر", "Çocuklarıyla başka bir babaya taşı", "Move with children to another father")
    static let fatherNow = t("أبوه الآن: ", "Şimdiki babası: ", "Father now: ")
    static let fatherNowF = t("أبوها الآن: ", "Şimdiki babası: ", "Father now: ")
    static let mergeSame = t("مكتوب مرتين، ادمجهما", "İki kez yazılmış, birleştir", "Written twice, join them")
    static let mergeSameF = t("مكتوبة مرتين، ادمجهما", "İki kez yazılmış, birleştir", "Written twice, join them")
    static let thisIsMe = t("هذا أنا", "Bu benim", "This is me")
    static let thisIsMeText = t("ليعرف التطبيق صلتك بالجميع", "Herkesin neyiniz olduğunu gösterebilelim", "So the app knows how everyone is related to you")
    static let thisIsMeAlready = t("هذا اسمك في الشجرة", "Ağaçta bu sizsiniz", "This is your name in the tree")
    static let deleteName = t("حذف الاسم", "İsmi sil", "Delete the name")
    static let deleteAsk = t("وماذا عن الأبناء؟", "Çocukları ne olacak?", "What about the children?")
    static let deleteOnly = t("احذف هذا الاسم وحده، ويبقى الأبناء في الشجرة", "Yalnız bu ismi sil, çocukları ağaçta kalsın", "Delete only this name; the children stay in the tree")
    static let deleteAll = t("احذف الاسم مع كل من تحته", "Altındaki herkesle birlikte sil", "Delete with everyone below")
    static let dateLeft = t("لم نفهم هذا التاريخ، فبقي كما كان: ", "Bu tarihi anlayamadık, eskisi gibi kaldı: ", "We did not understand this date and left it as it was: ")
    static let arabicSpelling = t("كتابته بالعربية", "Arapça yazılışı", "In Arabic letters")

    // collection
    static let collection = t("اللوحات", "Tablolar", "Artworks")
    static let collectionText = t("ست لوحات، لكلٍّ منها أصلٌ في تراثنا، وكلها باسم عائلتك.", "Altı tablo, her biri köklü bir gelenekten gelir. Hepsi ailenizin adıyla.", "Six artworks, each rooted in our heritage, all in your family’s name.")
    static let sampleNames = t("الصور هنا مثال بأسماء أخرى. تظهر أسماء عائلتك بعد إدخال 12 اسمًا، وعند تجربة اللوحة على الجدار.", "Buradaki görseller başka isimlerle bir örnektir. 12 isimden sonra ve tabloyu duvarda denerken kendi isimlerinizi görürsünüz.", "The pictures here are a sample with other names. You see your own names once there are 12, and when you try the artwork on a wall.")
    static func eachPrice(_ p: String, _ l: Language) -> String { t("كل لوحة \(p)، دفعة واحدة، مهما كثرت الأسماء", "Her tablo \(p). Tek ödeme, isim sınırı yok.", "Each artwork \(p). One payment, any number of names.")[l] }
    static func artworkLabel(_ name: Text3, _ l: Language) -> String { t("لوحة \(name.ar)", name.tr == "Tezhipli" ? "Tezhipli tablo" : "\(name.tr) tablosu", "\(name.en) artwork")[l] }      // an adjective, not the name of a thing
    static let bought = t("لديك هذه اللوحة", "Bu tablo sizin", "You own this artwork")
    static let closeUp = t("الاسم عن قرب، كأنه مكتوب باليد.", "İsim yakından böyle görünür, elle yazılmış gibi.", "A name up close, as if written by hand.")
    static let chooseArtwork = t("اختيار هذه اللوحة", "Bu tabloyu seç", "Choose this artwork")
    static let preview = t("معاينة اللوحة", "Tablo önizlemesi", "Preview of the artwork")
    static let enlarge = t("اضغط لتكبيرها", "Büyütmek için dokunun", "Tap to enlarge")
    static let watermark = t("معاينة · أرومة", "Önizleme · Arouma", "Preview · Arouma")
    static let needNames = t("أضف الأسماء أولًا، ثم اختر لوحتك.", "Önce isimleri ekleyin, sonra tablonuzu seçin.", "Add the names first, then choose your artwork.")

    // steps
    static func step(_ n: Int, of m: Int, _ l: Language) -> String { t("\(n) من \(m)", "\(n) / \(m)", "\(n) of \(m)")[l] }

    // daughters (Arabic app only; the other languages never show this page)
    static let daughtersTitle = t("بنات العائلة على اللوحة", "", "")
    static let daughtersText = t("كيف تظهر البنات في نسخة المجلس؟ لكل عائلة ما اعتادت عليه، ويمكن تغييره في أي وقت.", "", "")
    static let twoCopies = t("نسختان ضمن الشراء نفسه", "", "")
    static let twoCopiesText = t("نسخة المجلس كما تُعلَّق أمام الضيوف، ونسخة البيت بكل الأسماء.", "", "")
    static let daughtersKept = t("حتى إن لم تظهر أسماء البنات على اللوحة، فهي باقية في شجرتكم داخل التطبيق ولا تُحذف.", "", "")

    // phrase
    static let phraseTitle = t("ماذا يُكتب مع الشجرة؟", "Ağaçla birlikte ne yazılsın?", "What should be written with the tree?")
    static let phrasePreview = t("معاينة العبارة أسفل اللوحة", "Tablonun altındaki yazının önizlemesi", "Preview of the words below the artwork")
    static let phraseKind = t("نوع العبارة", "Söz türü", "Kind of words")
    static let phraseVerseNote = t("نصوص الأدعية ثابتة لا تُعدَّل. ولكتابة كلامٍ من عندكم اختاروا «نص خاص».", "Dua tabloya Arapça yazılır, değiştirilemez. Kendi sözünüzü yazmak için “Özel”i seçin.", "The prayer is written in Arabic and cannot be changed. To write words of your own, choose “Your own”.")
    static let phraseVerseNote2 = t("للآيات حرمتها: تُكتب بالرسم العثماني كما في المصحف، ومعها مصدرها، ولا يمكن تعديلها. نرجو تعليق اللوحة في مكانٍ لائق.", "Tabloya yalnız Arapçası yazılır, kaynağı yanında durur, değiştirilemez. Lütfen tabloyu saygın bir yere asın.", "Only the Arabic is written on the artwork, with its source, and it cannot be changed. Please hang it in a respectful place.")
    static let phraseHadithNote = t("يُكتب مصدر الحديث معه دائمًا.", "Hadisin yanına kaynağı da yazılır. Tabloya yalnız Arapçası yazılır.", "The source is always written beside the hadith. Only the Arabic is written on the artwork.")
    static let phraseNone = t("تبقى الشجرة واسم العائلة. ويمكنكم إخفاء التاريخ والعدد في الخطوة التالية.", "Yalnız ağaç ve aile adı kalır. Tarihi ve sayıyı da bir sonraki adımda kapatabilirsiniz.", "Only the tree and the family name remain. You can also hide the date and the number in the next step.")
    static let ownHere = t("يظهر نصكم هنا", "Yazınız burada görünür", "Your words appear here")
    static let ownFirst = t("السطر الأول", "Birinci satır", "First line")
    static let ownFirstHint = t("بيت شعر أو حكمة أو كلام من عندكم", "Bir söz, bir beyit ya da kendi cümleniz", "A saying, a line of poetry, your own words")
    static let ownSecond = t("السطر الثاني (اختياري)", "İkinci satır (isteğe bağlı)", "Second line (optional)")

    // ornaments
    static let ornamentsTitle = t("زيّنها كما تحب", "Süslemeleri seçin", "Ornament it as you like")
    static let ornamentsText = t("الزينة فقط تتغير، ولا يُحذف أي اسم.", "Yalnız süsler değişir, hiçbir isim silinmez.", "Only the ornaments change. No name is removed.")
    static let quickChoice = t("اختيار سريع", "Hızlı seçim", "Quick choice")
    static let on = t("ظاهر", "Açık", "On")
    static let off = t("مخفي", "Kapalı", "Off")

    // wall
    static let tryOnWall = t("جرّبها على جدارك", "Duvarınızda deneyin", "Try it on your wall")
    static let wallPicture = t("اللوحة معلّقة في صدر المجلس", "Tablo oturma odasının baş köşesinde", "The artwork hanging in the majlis")
    static let wallText = t("علّقها في صدر المجلس، أعلى من مستوى الجلوس.", "Baş köşeye, oturma hizasının üstüne asın.", "Hang it on the best wall, above the height of the seats.")
    static let deskText = t("ضعها على المكتب أو على رفّ.", "Masanıza ya da bir rafa koyun.", "Stand it on your desk or on a shelf.")
    static let size = t("المقاس", "Ölçü", "Size")
    static func chooseSize(_ p: String, _ l: Language) -> String { t("المتابعة بمقاس \(p)", "\(p) ile devam et", "Continue with \(p)")[l] }
    static let photoWall = t("صوّر جدارك", "Duvarınızın fotoğrafını çekin", "Photograph your wall")
    static let takePhoto = t("التقط صورة", "Fotoğraf çek", "Take a photo")
    static let choosePhoto = t("اختر من الصور", "Fotoğraflardan seç", "Choose from your photos")
    static let backToRoom = t("ارجع إلى صورة المجلس", "Oda görseline dön", "Back to the room picture")
    static let dragHint = t("حرّك اللوحة بإصبعك. ويُحسب حجمها على الصورة من بُعدك عن الجدار.", "Tabloyu parmağınızla taşıyın. Duvardaki boyu, çektiğiniz uzaklığa göre hesaplanır.", "Move the artwork with your finger. Its size on the wall follows from how far away you stood.")
    static let howFar = t("كم كان بُعدك عن الجدار؟", "Duvara ne kadar uzaktınız?", "How far were you from the wall?")
    /// «100 سم»
    static func centimetres(_ mm: Double, _ l: Language) -> String { "\(Int((mm / 10).rounded())) " + (l == .ar ? "سم" : "cm") }
    static let nearer = t("أقرب", "Daha yakın", "Nearer")
    static let farther = t("أبعد", "Daha uzak", "Farther")
    /// «2.5 م»
    static func metres(_ m: Double, _ l: Language) -> String { let n = m == m.rounded() ? String(Int(m)) : String(format: "%.1f", m); return "\u{2066}" + (l == .tr ? n.replacingOccurrences(of: ".", with: ",") : n) + "\u{2069} " + (l == .ar ? "م" : "m") }
    static let cameraNoAccess = t("اسمح للتطبيق باستخدام الكاميرا من إعدادات الجوال.", "Telefon ayarlarından kameraya izin verin.", "Allow the camera in the phone’s settings.")
    static let orChoosePhoto = t("أو اختر صورة لجدارك من صورك.", "Ya da fotoğraflarınızdan bir duvar seçin.", "Or choose a picture of your wall from your photos.")

    // check
    static let checkTitle = t("نظرة أخيرة قبل الطباعة", "Baskıdan önce son bakış", "One last look before printing")
    static let checkPicture = t("قطعة من اللوحة بحجمها الحقيقي على الورق", "Tablodan gerçek boyutunda bir parça", "A piece of the artwork in its true size on paper")
    static func realSize(_ p: String, _ l: Language) -> String { t("هكذا تُطبع بالحجم الحقيقي على مقاس \(p).", "Kâğıtta gerçek boyu bu. Ölçü: \(p).", "This is its true size when printed at \(p).")[l] }
    static let allInPlaceMajlis = t("نسخة المجلس: كل اسم في مكانه، بلا تداخل.", "Her isim yerinde, hiçbiri üst üste binmiyor.", "Every name in its place, none overlapping.")
    static let allInPlace = t("كل اسم في مكانه، بلا تداخل.", "Her isim yerinde, hiçbiri üst üste binmiyor.", "Every name in its place, none overlapping.")
    static let checkNames = t("راجع الأسماء فرعًا فرعًا", "İsimlere dal dal bakın", "Check the names branch by branch")
    static let checkNamesText = t("واضغط أي اسم لتصحيحه.", "Düzeltmek için isme dokunun.", "Tap any name to correct it.")
    static let checkElders = t("راجع الأسماء مع كبار العائلة", "Aile büyüklerine kontrol ettirin", "Check the names with the elders")
    static let checkEldersText = t("تُرسل قائمة الأسماء، ومعها معاينة صغيرة بعلامة مائية لا تصلح للطباعة.", "İsim listesi gider, yanında filigranlı küçük bir önizleme. Önizleme baskıya uygun değildir.", "The list of names is sent with a small watermarked preview that is not suitable for printing.")
    static let checkedGoOn = t("راجعتُ الأسماء، متابعة", "İsimlere baktım, devam", "I have checked the names, continue")
    static let spellFirst = t("أسماء لم تُعتمد كتابتها بالعربية", "Arapça yazılışı onaylanmamış isimler", "Names whose Arabic spelling is not confirmed")

    // buying
    static let buyTitle = t("اقتنِ لوحتك", "Tablonuzu alın", "Own your artwork")
    static let buySizes = t("كل المقاسات، من A4 إلى جداريةٍ كاملة.", "Bütün ölçüler, A4’ten tam duvara kadar.", "Every size, from A4 to a whole wall.")
    static let buyCopies = t("نسختا المجلس والبيت، وصورة للواتساب، وخلفية للجوال.", "WhatsApp görseli ve telefon duvar kâğıdı.", "A picture for WhatsApp and a wallpaper for your phone.")
    static let buyPictures = t("صورة للواتساب، وخلفية للجوال.", "WhatsApp görseli ve telefon duvar kâğıdı.", "A picture for WhatsApp and a wallpaper for your phone.")
    static let buyLater = t("أضيفوا المواليد لاحقًا وأعيدوا إصدار الملف مجانًا.", "Doğan çocukları sonradan ekleyip dosyayı ücretsiz yenileyebilirsiniz.", "Add new children later and make the file again for free.")
    static let buyOnce = t("دفعة واحدة، بلا اشتراك", "Tek ödeme, abonelik yok", "One payment, no subscription")
    static let buyButton = t("شراء الملف الرقمي", "Dijital dosyayı satın al", "Buy the digital file")
    static let buyToFiles = t("افتح ملفاتي", "Dosyalarımı aç", "Open my files")
    static func allSix(_ p: String, _ l: Language) -> String { t("اللوحات الست كلها: \(p)", "Altı tablonun hepsi: \(p)", "All six artworks: \(p)")[l] }
    // the artworks, offered with the family's name
    static func offerTitle(_ title: String, _ l: Language) -> String { let n = title.hasPrefix("شجرة ") ? String(title.dropFirst(5)) : title; return t("\(n)، لوحةٌ تليق بمجلسكم", "\(n), duvarınızda bir tablo", "\(n), a work of art for your wall")[l] }
    static let offerText = t("هكذا تبدو اللوحة باسم عائلتك. بقية الأسماء مثال، وتحلّ أسماؤكم محلّها.", "Tablo ailenizin adıyla böyle duruyor. Diğer isimler örnektir, yerlerine sizinkiler gelir.", "This is the artwork with your family’s name. The other names are samples; yours take their place.")
    static func offerGrown(_ n: Int, _ l: Language) -> String { let c = Grammar.count(n, .name, l); return t("في شجرتكم الآن \(c)", "Ağacınızda artık \(c) var", "Your tree now has \(c)")[l] }
    static let offerGrownText = t("وهكذا تبدو لوحتكم. وما تضيفونه لاحقًا يدخلها مجانًا.", "Tablonuz böyle duracak. Sonradan ekledikleriniz de ücretsiz tabloya girer.", "This is how your artwork will look. Names you add later join it for free.")
    static func offerOne(_ p: String, _ l: Language) -> String { t("هذه اللوحة فقط: \(p)", "Yalnız bu tablo: \(p)", "Only this artwork: \(p)")[l] }
    // the same page, opened from the settings
    static let shopRow = t("شراء اللوحات", "Tabloları satın al", "Buy the artworks")
    static func shopRowText(_ one: String, _ all: String, _ l: Language) -> String { t("لوحة واحدة: \(one)\nاللوحات الست كلها: \(all)", "Tek tablo: \(one)\nAltı tablonun hepsi: \(all)", "One artwork: \(one)\nAll six artworks: \(all)")[l] }
    static let shopTitle = t("اختر لوحة عائلتك", "Ailenizin tablosunu seçin", "Choose your family’s artwork")
    static let offerLater = t("أبني شجرتي أولًا", "Önce ağacımı kurayım", "I will build my tree first")
    static let offerNotNow = t("ليس الآن", "Şimdi değil", "Not now")
    static let offerBought = t("مبارك! أكمل الأسماء، وتجد ملفات الطباعة في «ملفاتي».", "Hayırlı olsun! İsimleri tamamlayın, baskı dosyaları “Dosyalarım”da.", "Congratulations! Complete the names; the print files are under “My files”.")
    static let restore = t("استعادة المشتريات", "Satın alımları geri yükle", "Restore purchases")
    static let restoreShort = t("استعادة المشتريات", "Geri yükle", "Restore")
    static let restoredNone = t("لم نجد مشتريات سابقة في حسابك.", "Hesabınızda önceki bir satın alım bulamadık.", "We found no earlier purchases in your account.")
    static let restoredSome = t("استُعيدت مشترياتك.", "Satın aldıklarınız geri yüklendi.", "Your purchases are back.")
    static let pricesMissing = t("تعذّر الوصول إلى المتجر. تأكد من الاتصال بالإنترنت ثم حاول مرة أخرى.", "Mağazaya şu an ulaşılamıyor. İnternet bağlantınızı kontrol edip tekrar deneyin.", "The store cannot be reached right now. Check your internet connection and try again.")
    static let buyPending = t("الشراء ينتظر الموافقة. تجد لوحتك هنا بعد اكتماله.", "Satın alma onay bekliyor. Tamamlanınca tablonuz burada olacak.", "The purchase is waiting for approval. Your artwork will be here once it is complete.")
    static let buyFailed = t("لم يكتمل الشراء، ولم يُخصم شيء.", "Satın alma tamamlanmadı, ücret alınmadı.", "The purchase was not completed, and nothing was charged.")

    // files
    static let files = t("ملفاتي", "Dosyalarım", "My files")
    static let filesEmpty = t("مكان لوحتكم محفوظ", "Tablonuzun yeri hazır", "A place is kept for your artwork")
    static let filesEmptyText = t("بعد الشراء تجدون هنا ملف المطبعة، وصورة الواتساب، وخلفية الجوال.", "Satın aldıktan sonra matbaa dosyasını, WhatsApp görselini ve telefon duvar kâğıdını burada bulursunuz.", "After the purchase you will find the print file, the WhatsApp picture and the wallpaper here.")
    static let chooseYours = t("اختر لوحتك", "Tablonuzu seçin", "Choose your artwork")
    static let filesReady = t("لوحتكم جاهزة، بارك الله في ذريتكم", "Tablonuz hazır, Allah neslinize bereket versin", "Your artwork is ready. May God bless your descendants")
    static let whichCopy = t("أي نسخة", "Hangi nüsha", "Which copy")
    static let copyMajlisText = t("أسماء البنات فيها كما اخترتم.", "", "")
    static let copyHomeText = t("فيها كل الأسماء، بنين وبنات.", "", "")
    static let filePrint = t("ملف المطبعة", "Matbaa dosyası", "Print file")
    static func filePrintText(_ p: String, _ l: Language) -> String { t("مقاس \(p) وكل المقاسات، PDF", "\(p) ve bütün ölçüler, PDF", "\(p) and every size, PDF")[l] }
    static let fileSmall = t("مقاسات صغيرة", "Küçük ölçüler", "Small sizes")
    static let fileSmallText = t("تُطبع في البيت أو المكتب: A4 وA3", "A4 ve A3, evde ya da ofiste basılır", "A4 and A3, to print at home or at the office")
    static let fileChat = t("صورة للواتساب", "WhatsApp görseli", "Picture for WhatsApp")
    static let fileChatText = t("للمشاركة فقط، ليست للطباعة", "Paylaşmak için, baskıya uygun değil", "For sharing only, not for printing")
    static let fileWallpaper = t("خلفية الجوال", "Telefon duvar kâğıdı", "Phone wallpaper")
    static let fileWallpaperText = t("بمقاس شاشتك", "Ekranınızın ölçüsünde", "In the size of your screen")
    static let fileAgain = t("أضف مولودًا أو صحّح اسمًا", "Yeni doğanı ekle ya da isim düzelt", "Add a newborn or correct a name")
    static let fileAgainText = t("ثم أصدر الملف من جديد، مجانًا", "Sonra dosyayı yeniden alın, ücretsiz", "Then make the file again, free of charge")
    static let fileChange = t("غيّر العبارة أو الزينة أو المقاس", "Yazıyı, süsleri ya da ölçüyü değiştir", "Change the words, the ornaments or the size")
    static let fileChangeAr = t("غيّر العبارة أو الزينة أو ظهور البنات", "Yazıyı, süsleri ya da ölçüyü değiştir", "Change the words, the ornaments or the size")
    static let shopMessage = t("رسالة جاهزة للمطبعة", "Matbaa için hazır mesaj", "A message for the print shop")
    static let sendMajlis = t("أرسل نسخة المجلس إلى المطبعة", "Matbaaya gönder", "Send to the print shop")
    static let sendHome = t("أرسل نسخة البيت إلى المطبعة", "Matbaaya gönder", "Send to the print shop")
    static let sendShop = t("أرسل إلى المطبعة", "Matbaaya gönder", "Send to the print shop")
    static let whichSize = t("اختر المقاس", "Ölçüyü seçin", "Choose the size")
    static let making = t("نُعدّ الملف، ابقَ في التطبيق قليلًا", "Dosya hazırlanıyor, lütfen uygulamadan çıkmayın", "Preparing the file, please stay in the app")
    static let makingFailed = t("لم نتمكن من إعداد الملف. تأكد من وجود مساحة في الجوال ثم حاول مرة أخرى.", "Dosya hazırlanamadı. Telefonda yer olduğundan emin olup tekrar deneyin.", "The file could not be made. Check that the phone has free space and try again.")
    static let otherArtworks = t("لوحاتك", "Tablolarınız", "Your artworks")

    // settings
    static let appLanguage = t("لغة التطبيق", "Uygulama dili", "Language of the app")
    static let duaStays = t("الدعاء يبقى بالعربية على اللوحة، مهما كانت لغة التطبيق.", "Tablodaki dua her dilde Arapça kalır.", "The prayer on the artwork stays in Arabic, whatever the language of the app.")
    static let scriptOfNames = t("حروف الأسماء على اللوحة", "Tablodaki isimlerin yazısı", "Letters of the names on the artwork")
    static let scriptNowLatin = t("الآن: الحروف اللاتينية", "Şimdi: Türkçe harfler", "Now: Latin letters")
    static let scriptNowArabic = t("الآن: الحروف العربية", "Şimdi: Arap harfleri", "Now: Arabic letters")
    static let onlyHere = t("أسماء عائلتك في جوالك فقط", "Ailenizin isimleri yalnız telefonunuzda", "Your family’s names stay on your phone")
    static let onlyHereText = t("لا تحتاج إلى حساب، ولا تُرفع الأسماء إلى الإنترنت. لا تخرج من جوالك إلا إذا أرسلتها أنت. احفظ نسخة منها لتبقى للأجيال.", "Hesap gerekmez, isimler internete yüklenmez. Siz göndermedikçe telefonunuzdan çıkmaz. Gelecek nesiller için bir kopyasını saklayın.", "No account is needed, and the names are never uploaded. They leave your phone only when you send them. Save a copy for the generations to come.")
    static let backup = t("حفظ نسخة من الشجرة", "Ağacı yedekle", "Save a copy of the tree")
    static let openBackup = t("استعادة من نسخة محفوظة", "Yedekten geri yükle", "Restore from a saved copy")
    static let openBackupText = t("من ملفات الجوال أو iCloud", "Telefondaki dosyalardan ya da iCloud’dan", "From the phone’s files or iCloud")
    static let exportExcel = t("تصدير الأسماء إلى Excel", "İsimleri Excel’e aktar", "Export the names to Excel")
    static let exportExcelText = t("ملف واحد بكل الأسماء", "Bütün isimler tek dosyada", "One file with every name")
    static let fontSize = t("حجم الخط داخل التطبيق", "Uygulamadaki yazı boyu", "Text size in the app")
    static let fontNormal = t("عادي", "Normal", "Normal")
    static let fontLarge = t("كبير", "Büyük", "Large")
    static let fontLargest = t("أكبر", "Çok büyük", "Largest")
    static let deleteTree = t("حذف الشجرة من هذا الجوال", "Ağacı bu telefondan sil", "Delete the tree from this phone")
    static let deleteTreeAsk = t("هل تريد حذف الشجرة بكل أسمائها من هذا الجوال؟ لا يمكن استعادتها إلا من نسخة محفوظة.", "Ağaç bütün isimleriyle bu telefondan silinsin mi? Yalnız bir yedekten geri getirilebilir.", "Delete the tree with all its names from this phone? It can only be brought back from a saved copy.")
    static let otherTrees = t("أشجار أخرى في هذا الجوال", "Bu telefondaki diğer ağaçlar", "Other trees on this phone")
    // the small menu below the family's name
    static let familyMenu = t("شجرة جديدة أو شجرة أخرى أو تعديل هذه", "Yeni ağaç, başka ağaca geçiş ya da bu ağacı düzenleme", "A new tree, another tree, or changes to this one")
    static let menuNew = t("شجرة لعائلة جديدة", "Yeni aile oluştur", "Create a new family")
    static let menuSwitch = t("الانتقال إلى شجرة أخرى", "Başka bir ağaca geç", "Switch to another tree")
    static let menuNoOther = t("لا توجد شجرة أخرى في هذا الجوال", "Bu telefonda başka ağaç yok", "There is no other tree on this phone")
    static let menuEdit = t("تعديل هذه العائلة", "Bu aileyi düzenle", "Edit this family")
    static let newTree = t("ابدأ شجرة جديدة", "Yeni bir ağaç başlat", "Start another tree")
    static let earlier = t("الرجوع إلى نسخة سابقة", "Önceki bir kayda dön", "Go back to an earlier version")
    static let lastChange = t("التراجع عن آخر تغيير", "Son değişikliği geri al", "Undo the last change")
    static let replaceAsk = t("هذه الشجرة موجودة في الجوال. هل تحل النسخة محلها؟", "Bu ağaç telefonda zaten var. Yedek onun yerine geçsin mi?", "This tree is already on the phone. Should the copy take its place?")
    static let replaceYes = t("نعم، استبدلها", "Evet, yerine geçsin", "Yes, replace it")
    static let replaceBoth = t("احتفظ بالاثنتين", "İkisi de kalsın", "Keep both")
    static let recovered = t("تعذّر فتح آخر ملف، فعدنا إلى آخر نسخة سليمة من الأسماء.", "Son kayıt açılamadı, isimlerin sağlam olan son kaydına döndük.", "The latest file could not be opened, so we went back to the last good copy of the names.")
    static let restoredTree = t("عادت شجرتك من النسخة المحفوظة.", "Ağacınız yedekten geri yüklendi.", "Your tree is back from the saved copy.")
    static let privacy = t("الخصوصية والمساعدة", "Gizlilik ve yardım", "Privacy and help")
    static let privacyText = t("لا نجمع أي معلومة عنك، ومن هنا تراسلنا.", "Hakkınızda hiçbir bilgi toplamayız. Bize de buradan yazabilirsiniz.", "We collect nothing about you. You can write to us from here too.")
    /// The page of the docs folder, on the website; it holds all three languages.
    static func privacyPage(_ l: Language) -> URL { URL(string: "https://cudlabs.com/arouma/privacy/#" + l.rawValue)! }

    static let wivesNotHere = t("الزوجات لا يُكتبن في الشجرة. اسم الأم يُكتب في صفحة كل ابن، تحت «الأم».", "Eşler ağaca yazılmaz. Annenin ismini, çocuğun kendi sayfasında “Annesi” satırına yazabilirsiniz.", "Wives are not written in the tree. The mother’s name goes on the page of each child, under “Mother”.")
    static let leaveEmpty = t("لا بأس، اتركه فارغًا. يمكنك إضافته متى عرفت.", "Sorun değil, boş bırakın. Öğrenince eklersiniz.", "That is fine, leave it empty. Add it whenever you find out.")

    // small sentences with numbers
    static func addCount(_ n: Int, _ l: Language) -> String { n == 0 ? save[l] : t("أضف \(Grammar.count(n, .name, .ar, role: .object))", "\(n) ismi ekle", "Add \(Grammar.count(n, .name, .en))")[l] }
    static func linesLeft(_ n: Int, _ l: Language) -> String { n == 0 ? allRead[l] : t(n == 2 ? "بقي سؤالان يحتاجان جوابك." : few(n) ? "بقيت \(Grammar.count(n, .question, .ar)) تحتاج جوابك." : "بقي \(Grammar.count(n, .question, .ar)) يحتاج جوابك.", "\(n) soru için cevabınız gerekiyor.", n == 1 ? "One question needs your answer." : "\(n) questions need your answer.")[l] }
    /// «3 أسئلة» to «10 أسئلة»: the verb before them is feminine.
    private static func few(_ n: Int) -> Bool { (3...10).contains(n % 100) }
    static func moreQuestions(_ n: Int, _ l: Language) -> String { t("\(few(n) ? "وبقيت" : "وبقي") \(Grammar.count(n, .question, .ar)) بعده.", "Bundan sonra \(n) soru daha var.", n == 1 ? "One more question after this." : "\(n) more questions after this.")[l] }
    static func showAll(_ n: Int, _ l: Language) -> String { t("اعرض الكل (\(n))", "Hepsini göster (\(n))", "Show all (\(n))")[l] }
    static func nextKids(_ who: String, _ l: Language) -> String { t("التالي: \(who)", "Sıradaki: \(who)", "Next: \(who)")[l] }
    /// On the page of a father without children: the way on to the next one, and the answer is remembered.
    static func noKids(_ who: String?, _ l: Language) -> String { let n = who.map { nextKids($0, l) }; return [t("ليس له أبناء", "Çocuğu yok", "He has no children")[l], n].compactMap { $0 }.joined(separator: l == .ar ? "، " : ". ") }
    static func noKidsF(_ who: String?, _ l: Language) -> String { let n = who.map { nextKids($0, l) }; return [t("ليس لها أبناء", "Çocuğu yok", "She has no children")[l], n].compactMap { $0 }.joined(separator: l == .ar ? "، " : ". ") }
    static func addedBelow(_ name: String, _ father: String, _ l: Language) -> String { t("أُضيف «\(name)» إلى أبناء \(father)", "\(name), \(Turkish.genitive(father)) çocuğu olarak eklendi", "\(name) was added as a child of \(father)")[l] }
    static func foreignChild(_ typed: String, _ father: String, _ l: Language) -> String { t("كتبت «\(typed)»، وهذه صفحة أبناء \(father). إن كان من أبنائه فاكتب اسمه وحده، وإلا فافتح صفحة أبيه.", "“\(typed)” yazdınız; burası \(Turkish.genitive(father)) çocukları. Onun çocuğuysa yalnız ismini yazın, değilse babasının sayfasını açın.", "You wrote “\(typed)”; this page is for the children of \(father). If this is one of them, write the first name only; otherwise open the page of the father.")[l] }
    static func childrenOfDaughters(_ names: [String], _ l: Language) -> String { let n = Grammar.list(Array(names.prefix(6)), l) + (names.count > 6 ? " +\(names.count - 6)" : ""); return t("أبناء البنات لا يظهرون أيضًا في نسخة المجلس: \(n). تجدونهم في نسخة البيت.", "Kızların çocukları da bu nüshada yer almaz: \(n).", "The children of daughters are left off this copy too: \(n).")[l] }
    static func paperNow(_ p: String, _ l: Language) -> String { t("المقاس: \(p)", "Ölçü: \(p)", "Size: \(p)")[l] }
    static func addKidsOf(_ name: String, _ l: Language) -> String { t("إضافة أبناء \(name)", "\(Turkish.dative(name)) çocuk ekle", "Add children of \(name)")[l] }
    /// Several names were typed without a comma: «سعد راشد ناصر».
    static func apart(_ n: Int, _ l: Language) -> String { t(n == 2 ? "هما شخصان، افصلهما" : n < 11 ? "هم \(n) أشخاص، افصلهم" : "هم \(n) شخصًا، افصلهم", "Bunlar \(n) ayrı kişi, ayır", "These are \(n) people, separate them")[l] }
    static func treeOf(_ title: String, _ l: Language) -> String { l == .ar && !title.isEmpty && !title.hasPrefix("شجرة") ? "شجرة \(title)" : title }
    static func treeLine(_ title: String, _ founder: String, _ l: Language) -> String { t("شجرة \(title) · ذرية \(Grammar.afterNoun(founder))", "\(title) · \(founder) soyu", "\(title) · descendants of \(founder)")[l] }
    static func sendBranchOf(_ name: String, _ l: Language) -> String { t("أرسل فرع \(name) عبر الواتساب", "\(Turkish.genitive(name)) dalını WhatsApp’tan gönder", "Send \(name)’s branch by WhatsApp")[l] }
    static func branchInTitle(_ name: String, _ title: String, _ l: Language) -> String { t("هذا فرع \(name) من \(treeOf(title, .ar))", "\(title) ağacından \(Turkish.genitive(name)) dalı", "\(name)’s branch of the \(Grammar.withoutThe(title)) tree")[l] }
    static func branchInText(_ sender: String, _ l: Language) -> String { sender.isEmpty ? t("أكمل من تعرفهم، ثم أعده إلى المُرسل.", "Bildiklerinizi ekleyin, sonra gönderene geri yollayın.", "Add those you know, then send it back.")[l] : t(Grammar.isWoman(sender) ? "أرسلته إليك \(sender). أكمل من تعرفهم، ثم أعده إليها." : "أرسله إليك \(sender). أكمل من تعرفهم، ثم أعده إليه.", "Size \(sender) gönderdi. Bildiklerinizi ekleyin, sonra ona geri yollayın.", "\(sender) sent it to you. Add those you know, then send it back.")[l] }
    static func addChildTo(_ name: String, _ l: Language) -> String { t("إضافة ابن أو ابنة \(Grammar.arabicTo(name))", "\(Turkish.dative(name)) bir çocuk daha ekle", "Add a son or daughter of \(name)")[l] }
    static func checkedBranch(_ name: String, _ l: Language) -> String { t("راجعتُ فرع \(name)، التالي", "\(Turkish.genitive(name)) dalı tamam, sıradaki", "\(name)’s branch is checked, next")[l] }
    /// "%45" in Turkish, "45%" in Arabic and English.
    static func drawingPercent(_ s: String, _ f: Double) -> String { let n = Int((min(max(f, 0), 1) * 100).rounded()); return s + (s == drawing.tr || s == drawingArt.tr ? " %\(n)" : " \(n)%") }
    static func pendingNames(_ n: Int, _ l: Language) -> String { t(n == 1 ? "اسم واحد ينتظر جوابك" : n == 2 ? "اسمان ينتظران جوابك" : "\(Grammar.count(n, .name, .ar)) تنتظر جوابك", "\(n) isim cevabınızı bekliyor", n == 1 ? "One name is waiting for your answer" : "\(n) names are waiting for your answer")[l] }
    static func spellAsk(_ name: String, _ l: Language) -> String { t("\u{200F}\(name) يُكتب بأكثر من صورة. أيها كتابتكم؟", "\(name) birkaç türlü yazılır. Sizinki hangisi?", "\(name) can be written in more than one way. Which is yours?")[l] }
    static func aroundName(_ name: String, _ l: Language) -> String { t("قطعة من اللوحة بحجمها الحقيقي على الورق: اسم \(name) وما حوله", "Tablodan gerçek boyutunda bir parça: \(name) ve çevresi", "A piece of the artwork in its true size: \(name) and what is around")[l] }
}
