/// Turkish names and their spelling in Arabic letters. "/" separates equally common spellings; the family always confirms.
enum TurkishNames {
    static let male = """
    Muhammet محمد|Alperen آلپ أرن|Poyraz پويراز|Doruk دوروق|Göktuğ گوكتوغ|Atlas أطلس|Aras آراس|Rüzgar روزگار|Ayaz آياز|Tuna طونا|Toprak طوپراق|Kuzey قوزاي|Güney گوناي|Batuhan باتوخان|Orkun أورقون|Tolga طولغا|Teoman تئومان|Fehmi فهمي|Durmuş دورموش|Işık إيشيق|Ömür عمر
    Abbas عباس|Abdullah عبدالله|Abdurrahman عبدالرحمن|Abdurrahim عبدالرحيم|Abdülaziz عبدالعزيز|Abdülbaki عبدالباقي|Abdülhamit عبدالحميد|Abdülkadir عبدالقادر|Abdülkerim عبدالكريم|Abdüllatif عبداللطيف
    Abdülmecit عبدالمجيد|Abdülvahap عبدالوهاب|Abdülhalim عبدالحليم|Abdülgani عبدالغني|Abdülhalik عبدالخالق|Abdülmuttalip عبدالمطلب|Abdülhak عبدالحق|Abdülcelil عبدالجليل|Abdülcabbar عبدالجبار|Abdülfettah عبدالفتاح
    Abdülmenaf عبدالمناف|Abdürrezzak عبدالرزاق|Abdurrezzak عبدالرزاق|Abdüssamet عبدالصمد|Abdüsselam عبدالسلام|Abdi عبدي|Abidin عابدين|Adem آدم|Adil عادل|Adnan عدنان|Affan عفان|Agah آگاه|Ahmet أحمد|Akif عاكف|Akın آقين
    Alaattin علاء الدين|Alaaddin علاء الدين|Ali علي|Alp آلپ|Alper آلپر|Alparslan آلپ أرسلان|Altan آلتان|Arif عارف|Arda آردا|Arslan أرسلان|Aslan أصلان|Asım عاصم|Asaf آصف|Ata عطا|Atilla آتيلا|Atıf عاطف|Avni عوني
    Aydın آيدين|Ayhan آيخان|Aykut آيقوت|Aziz عزيز|Azmi عزمي|Baha بهاء|Bahattin بهاء الدين|Bahaddin بهاء الدين|Bahri بحري|Bahadır بهادر|Baki باقي|Barış باريش|Basri بصري|Battal بطال|Bayram بيرام|Bedir بدر|Bedri بدري
    Bedrettin بدر الدين|Behçet بهجت|Behlül بهلول|Behram بهرام|Behzat بهزاد|Bekir بكر|Berat برات|Berk برك|Besim بسيم|Bilal بلال|Bilgin بيلگين|Bora بورا|Bulut بولوت|Burak براق|Burhan برهان|Burhanettin برهان الدين
    Bünyamin بنيامين|Bülent بلند|Cabbar جبار|Cabir جابر|Cafer جعفر|Cahit جاهد|Can جان|Celal جلال|Celalettin جلال الدين|Celil جليل|Cem جم|Cemal جمال|Cemalettin جمال الدين|Cemil جميل|Cengiz جنكيز/چنگيز|Cenk جنك
    Cevat جواد|Cevdet جودت|Cevher جوهر|Cezmi جزمي|Cihan جهان|Cihat جهاد|Cihangir جهانگير|Coşkun جوشقون|Cuma جمعة|Cumhur جمهور|Cüneyt جنيد|Çağrı چاغري|Çetin چتين|Çınar چنار|Dağhan داغخان|Davut داود|Demir دمير|Deniz دنيز
    Dinçer دينچر|Doğan دوغان|Dursun دورسون|Duran دوران|Ebubekir أبو بكر|Ebu أبو|Ecevit أجويد|Edip أديب|Edhem أدهم|Ethem أدهم|Efe أفه|Ekrem أكرم|Emin أمين|Emir أمير|Emirhan أميرخان|Emrah أمراه|Emre أمره|Emrullah أمر الله
    Enes أنس|Engin أنگين|Ensar أنصار|Enver أنور|Erbil أربيل|Ercan أرجان|Erdal أردال|Erdem أردم|Erdoğan أردوغان|Ergün أرگون|Erhan أرخان|Erkan أركان|Erol أرول|Ersin أرسين|Ertan أرتان|Ertuğrul أرطغرل|Eren أرن
    Esat أسعد/أسد|Eşref أشرف|Evliya أوليا|Evren أورن|Eymen أيمن|Eyüp أيوب|Fadıl فاضل|Fahrettin فخر الدين|Fahri فخري|Faik فائق|Faruk فاروق|Fatih فاتح|Fatin فطين|Fazıl فاضل|Fazlı فضلي|Ferdi فردي|Ferhat فرهاد|Ferit فريد
    Feridun فريدون|Ferruh فرخ|Fethi فتحي|Fethullah فتح الله|Fettah فتاح|Fevzi فوزي|Feyyaz فياض|Feyzi فيضي|Feyzullah فيض الله|Fikret فكرت|Fikri فكري|Fuat فؤاد|Furkan فرقان|Galip غالب|Gani غني|Gazi غازي|Gaffar غفار
    Gıyasettin غياث الدين|Gökhan گوكخان|Güngör گونگور|Gürsel گورسل|Güven گوون|Habib حبيب|Habil هابيل|Hacı حاجي|Hadi هادي|Hafız حافظ|Hakan خاقان|Hakkı حقي|Haldun خلدون|Halil خليل|Halim حليم|Halis خالص|Halit خالد
    Halife خليفة|Haluk خلوق|Hamdi حمدي|Hamdullah حمد الله|Hami حامي|Hamit حامد/حميد|Hamza حمزة|Hanefi حنفي|Harun هارون|Hasan حسن|Hasip حسيب|Hasbi حسبي|Haşim هاشم|Haşmet حشمت|Hatem حاتم|Haydar حيدر|Hayati حياتي
    Hayrettin خير الدين|Hayrullah خير الله|Hayri خيري|Hazım حازم|Hıfzı حفظي|Hızır خضر|Hidayet هدايت|Hikmet حكمت|Hilmi حلمي|Himmet همت|Hulusi خلوصي|Hurşit خورشيد|Hüdaverdi خداويردي|Hüdai هدائي|Hüsamettin حسام الدين
    Hüsam حسام|Hüseyin حسين|Hüsnü حسني|Hüsrev خسرو|İbrahim إبراهيم|İdris إدريس|İhsan إحسان|İlhami إلهامي|İlhan إيلخان|İlkay إيلقاي|İlker إيلكر|İlyas إلياس|İmdat إمداد|İmran عمران|İrfan عرفان|İsa عيسى|İshak إسحاق
    İskender إسكندر|İslam إسلام|İsmail إسماعيل|İsmet عصمت|İsrafil إسرافيل|İzzet عزت|İzzettin عز الدين|Kaan قاآن|Kadir قادر/قدير|Kadri قدري|Kahraman قهرمان|Kamil كامل|Kamuran كامران|Kasım قاسم|Kaya قايا|Kazım كاظم
    Kemal كمال|Kemalettin كمال الدين|Kenan كنعان|Kerem كرم|Kerim كريم|Korkut قورقود|Kudret قدرت|Kutbettin قطب الدين|Kürşat كورشاد|Levent لوند|Latif لطيف|Lokman لقمان|Lütfi لطفي|Lütfullah لطف الله|Macit ماجد
    Mahir ماهر|Mahmut محمود|Mahsun محسون|Malik مالك|Mansur منصور|Mazhar مظهر|Mazlum مظلوم|Mecit مجيد/ماجد|Mecnun مجنون|Medeni مدني|Mehdi مهدي|Mehmet محمد|Melih مليح|Melik ملك|Memduh ممدوح|Menderes مندرس
    Mert مرد|Mesut مسعود|Mete مته|Metin متين|Mevlüt مولود|Mikail ميكائيل|Mirza ميرزا|Mithat مدحت|Muammer معمر|Muaz معاذ|Muhammed محمد|Muharrem محرم|Muhittin محيي الدين|Muhyiddin محيي الدين|Muhlis مخلص|Muhsin محسن
    Muhtar مختار|Murat مراد|Murtaza مرتضى|Musa موسى|Mustafa مصطفى|Muzaffer مظفر|Mübarek مبارك|Mücahit مجاهد|Müfit مفيد|Mümin مؤمن|Mümtaz ممتاز|Münir منير|Müslüm مسلم|Müslim مسلم|Müştak مشتاق|Naci ناجي
    Nadir نادر|Nafiz نافذ|Nafi نافع|Nahit ناهد|Nail نائل|Naim نعيم|Namık نامق|Nasır ناصر|Nasrettin ناصر الدين|Nasuh نصوح|Naşit ناشد|Nazım ناظم|Nazif نظيف|Nazmi نظمي|Necat نجات|Necati نجاتي|Necdet نجدت|Necip نجيب
    Necmettin نجم الدين|Necmi نجمي|Nedim نديم|Nejat نجات/نژاد|Neşet نشأت|Nevzat نوزاد|Nihat نهاد|Nizam نظام|Nizamettin نظام الدين|Niyazi نيازي|Nuh نوح|Numan نعمان|Nurettin نور الدين|Nureddin نور الدين|Nuri نوري
    Nurullah نور الله|Nusret نصرت|Oğuz أوغوز|Oğuzhan أوغوزخان|Okan أوقان|Oktay أوقطاي|Onur أونور|Orhan أورخان|Osman عثمان|Ömer عمر|Özcan أوزجان|Özgür أوزگور|Polat پولاد|Rafet رأفت|Ragıp راغب|Rahim رحيم|Rahmi رحمي
    Rahman رحمن|Raif رائف|Rakım راقم|Ramazan رمضان|Ramiz رامز|Rasim راسم|Raşit راشد/رشيد|Rauf رؤوف|Recai رجائي|Recep رجب|Refet رأفت|Refik رفيق|Remzi رمزي|Resul رسول|Reşat رشاد|Reşit رشيد|Rıdvan رضوان|Rıfat رفعت
    Rıfkı رفقي|Rıza رضا|Ruhi روحي|Ruşen روشن|Rüstem رستم|Rüştü رشدي|Sabahattin صباح الدين|Sabit ثابت|Sabri صبري|Sacit ساجد|Sadettin سعد الدين|Sadi سعدي|Sadık صادق|Sadullah سعد الله|Safa صفا|Saffet صفوت|Sait سعيد
    Saim صائم|Sakıp ثاقب|Salih صالح|Salim سالم|Sami سامي|Samet صمد|Samim صميم|Satılmış صاتلمش|Sedat سداد|Sefa صفا|Sefer سفر|Selahattin صلاح الدين|Selahaddin صلاح الدين|Selami سلامي|Selçuk سلجوق|Selim سليم
    Selman سلمان|Semih سميح|Serdar سردار|Serhat سرحد|Serkan سركان|Sermet سرمد|Server سرور|Settar ستار|Seyfettin سيف الدين|Seyfi سيفي|Seyfullah سيف الله|Seyit سيد|Sezai سزائي|Sıddık صديق|Sıtkı صدقي|Sırrı سري
    Sinan سنان|Suat سعاد|Subhi صبحي|Suphi صبحي|Süheyl سهيل|Süleyman سليمان|Süreyya ثريا|Şaban شعبان|Şadi شادي|Şahin شاهين|Şakir شاكر|Şamil شامل|Şefik شفيق|Şemsettin شمس الدين|Şemsi شمسي|Şenol شنول
    Şerafettin شرف الدين|Şeref شرف|Şerif شريف|Şevket شوكت|Şevki شوقي|Şinasi شناسي|Şuayip شعيب|Şükrü شكري|Tacettin تاج الدين|Taha طه|Tahir طاهر|Tahsin تحسين|Talat طلعت|Talha طلحة|Talip طالب|Tamer تامر|Taner تانر
    Tarık طارق|Tayfun طيفون|Tayfur طيفور|Tayyar طيار|Tayyip طيب|Tekin تكين|Temel تمل|Tevfik توفيق|Timur تيمور|Tuncay تونجاي|Tuncer تونجر|Turan طوران|Turgay طورغاي|Turgut طورغود/طورغوت|Turhan طورخان|Tufan طوفان
    Tuğrul طغرل|Ufuk أفق|Uğur أوغور|Umut أمود|Ümit أميد|Ünal أونال|Ümmet أمت|Vahap وهاب|Vahdettin وحيد الدين|Vahit وحيد/واحد|Vakkas وقاص|Vasfi وصفي|Vecdi وجدي|Vecihi وجيهي|Vedat وداد|Vefa وفاء|Vehbi وهبي
    Veli ولي|Veysel ويسل|Veysi ويسي|Volkan وولقان|Yahya يحيى|Yakup يعقوب|Yalçın يالچين|Yaşar يشار|Yasin ياسين|Yasir ياسر|Yavuz ياووز|Yekta يكتا|Yılmaz يلماز|Yiğit يگيت|Yunus يونس|Yusuf يوسف|Yücel يوجل|Yüksel يوكسل
    Zafer ظفر|Zahit زاهد|Zekai ذكائي|Zekeriya زكريا|Zeki زكي|Zeyd زيد|Zeynel زينل|Zeynelabidin زين العابدين|Zihni ذهني|Ziya ضياء|Zübeyir زبير|Zühtü زهدي|Zülfikar ذو الفقار|Zülküf ذو الكفل
    """
    static let female = """
    Özlem أوزلم|Aysel آيسل|Sevgi سوگي|Yeliz يليز|Kader قدر|Ceren جرن|İrem إرم|Tülay تولاي|Satı صاتي|Buse بوسه|Damla داملا|Selin سلين|Şengül شنگول|Döndü دوندو|Ümmü أم|Aysun آيسون|Burcu بورجو|Gizem گيزم|Pelin پلين|Ülkü أولكو|Asel عسل|Ecrin أجرين|Eylül أيلول|Miray ميراي|Hiranur حراء نور|Zümra زمرة|Hira حراء|Ela إيلا|Ada آدا|Duru دورو|Mira ميرا|Öykü أويكو|Işıl إيشيل|Belgin بلگين|Aylin آيلين|Aycan آيجان|Zuhal زحل|İpek إيپك|Şahsenem شاه صنم
    Adile عادلة|Afife عفيفة|Ahu آهو|Aliye عالية|Amine آمنة|Arife عارفة|Arzu آرزو|Asiye آسية|Aslı أصلي|Asuman آسمان|Asude آسودة|Atiye عطية|Ayla آيلا|Aynur آينور|Ayşe عائشة|Ayşegül عائشة گل|Ayşenur عائشة نور|Ayten آيتن
    Azize عزيزة|Azra عذراء|Bahar بهار|Banu بانو|Bedia بديعة|Bedriye بدرية|Behice بهيجة|Behiye بهية|Belkıs بلقيس|Benan بنان|Berna برنا|Berrin برين|Besime بسيمة|Betül بتول|Beyhan بيخان|Beyza بيضاء|Büşra بشرى
    Cahide جاهدة|Canan جانان|Celile جليلة|Cemile جميلة|Cennet جنت|Cevriye جورية|Ceyda جيداء|Ceylan جيلان|Çiğdem چيدم|Defne دفنة|Derya دريا|Didar ديدار|Dilara دلآرا|Dilek ديلك|Dilruba دلربا|Dilşat دلشاد|Dudu دودو|Döne دونة
    Ebrar أبرار|Ebru أبرو|Ece أجه|Eda أدا|Edibe أديبة|Elif ألف|Elmas ألماس|Emel أمل|Emine أمينة|Enise أنيسة|Esma أسماء|Esra إسراء|Eslem أسلم|Fadime فاطمة|Fahriye فخرية|Fatma فاطمة|Fatıma فاطمة|Fazilet فضيلت
    Ferah فرح|Ferda فردا|Feride فريدة|Feriha فريحة|Fevziye فوزية|Feyza فيضاء|Fidan فدان|Fikriye فكرية|Filiz فيليز|Firdevs فردوس|Gamze غمزة|Gonca غنچه|Gönül گونل|Gül گل|Gülay گلآي|Gülbahar گلبهار|Gülcan گلجان
    Güler گولر|Gülfem گلفم|Gülhan گلخان|Gülizar گلعذار|Güllü گللو|Gülnaz گلناز|Gülnur گلنور|Gülsüm كلثوم|Gülşen گلشن|Gülten گلتن|Güzin گزين|Habibe حبيبة|Hacer هاجر|Hafize حفيظة|Hafsa حفصة|Hale هالة|Halide خالدة
    Halime حليمة|Hamide حميدة|Hamiyet حميت|Handan خندان|Hande خنده|Hanife حنيفة|Hasibe حسيبة|Hasene حسنة|Hasret حسرت|Hatice خديجة|Hatun خاتون|Havva حواء|Hayat حياة|Hayriye خيرية|Hayrünnisa خير النساء|Hediye هدية
    Hicran هجران|Hilal هلال|Huriye حورية|Hülya خوليا|Hümeyra حميراء|Hüma هما|Hüsniye حسنية|İclal إجلال|İffet عفت|İkbal إقبال|İkra اقرأ|İlknur إيلكنور|İnci إينجي|Jale ژالة|Kadriye قدرية|Kamile كاملة|Kevser كوثر
    Kezban كزبان|Kübra كبرى|Lale لالة|Lamia لمياء|Latife لطيفة|Leman لمعان|Leyla ليلى|Lütfiye لطفية|Macide ماجدة|Mahinur ماه نور|Makbule مقبولة|Maide مائدة|Mebrure مبرورة|Medine مدينة|Mediha مديحة|Mehtap مهتاب
    Mekiye مكية|Melahat ملاحت|Melek ملك|Meliha مليحة|Melike مليكة|Meral مرال|Merve مروة|Meryem مريم|Mesude مسعودة|Mihriban مهربان|Mine مينا|Miraç معراج|Mualla معلى|Muazzez معزز|Muhterem محترم|Mukaddes مقدس
    Munise مؤنسة|Müberra مبرأ|Müjde مژده|Müjgan مژگان|Münevver منور|Münire منيرة|Mürüvvet مروت|Müşerref مشرف|Müzeyyen مزين|Naciye ناجية|Nadide ناديدة|Nadire نادرة|Nagihan ناگهان|Nahide ناهدة|Naile نائلة
    Naime نعيمة|Nalan نالان|Narin نارين|Naz ناز|Nazan نازان|Nazife نظيفة|Nazire نظيرة|Nazlı نازلي|Nazmiye نظمية|Nebahat نباهت|Necla نجلاء|Necmiye نجمية|Nedime نديمة|Nefise نفيسة|Nehir نهر|Nergis نرجس|Neriman نريمان
    Nermin نرمين|Neslihan نسليخان|Neslişah نسل شاه|Nesrin نسرين|Neşe نشئة|Nevin نوين|Neval نوال|Nezahat نزاهت|Nezihe نزيهة|Nida نداء|Nigar نگار|Nihal نهال|Nihan نهان|Nilgün نيلگون|Nilüfer نيلوفر|Nimet نعمت|Nisa نساء
    Nur نور|Nuran نوران|Nuray نورآي|Nurcan نورجان|Nurdan نوردان|Nurgül نورگل|Nurhan نورخان|Nurhayat نورحياة|Nuriye نورية|Nursel نورسل|Nurten نورتن|Oya أويا|Perihan پريخان|Pınar پينار|Rabia رابعة|Rahime رحيمة
    Rahmiye رحمية|Raziye راضية|Refia رفيعة|Remziye رمزية|Reyhan ريحان|Rukiye رقية|Rümeysa رميصاء|Saadet سعادت|Sabahat صباحت|Sabiha صبيحة|Sabriye صبرية|Sacide ساجدة|Sadiye سعدية|Safiye صفية|Saide سعيدة|Saime صائمة
    Saliha صالحة|Samiye سامية|Saniye ثانية|Sara سارة|Seda صدى|Sedef صدف|Selma سلمى|Sema سماء|Semiha سميحة|Semra سمراء|Sena ثناء/سناء|Serap سراب|Servet ثروت|Sevda سودا|Sevim سويم|Sevinç سوينچ|Seyhan سيحان|Seher سحر
    Sıdıka صديقة|Sibel سيبل|Songül صونگل|Suna صونا|Suzan سوزان|Sümbül سنبل|Sümeyye سمية|Süheyla سهيلة|Şadiye شادية|Şahika شاهقة|Şaziye شاذية|Şefika شفيقة|Şehnaz شهناز|Şerife شريفة|Şermin شرمين
    Şeyda شيدا|Şeyma شيماء|Şule شعلة|Şükran شكران|Şükriye شكرية|Tuba طوبى|Tuğba طوبى|Tülin تولين|Türkan تركان|Ulviye علوية|Ümmühan أم خان|Ümmügülsüm أم كلثوم|Ümran عمران|Vahide وحيدة|Vecihe وجيهة|Vesile وسيلة
    Vildan ولدان|Yasemin ياسمين|Yıldız يلدز|Zahide زاهدة|Zarife ظريفة|Zehra زهراء|Zekiye زكية|Zeliha زليخا|Zerrin زرين|Zeynep زينب|Ziynet زينت|Zübeyde زبيدة|Züleyha زليخا|Zühal زحل|Zühre زهرة|Zümrüt زمرد|Zülal زلال
    """
    /// Arabic names as they are written in English.
    static let english = """
    Mohammed محمد|Mohammad محمد|Muhammad محمد|Mohamed محمد|Ahmed أحمد|Ahmad أحمد|Rashid راشد|Rashed راشد|Nasser ناصر|Nasir ناصر|Naser ناصر|Khaled خالد|Khalid خالد|Saad سعد|Saud سعود|Fahad فهد|Fahd فهد|Abdulaziz عبدالعزيز|Abdullah عبدالله
    Abdulrahman عبدالرحمن|Abdulmohsen عبدالمحسن|Abdulmalik عبدالملك|Abdulkarim عبدالكريم|Omar عمر|Umar عمر|Othman عثمان|Uthman عثمان|Yousef يوسف|Youssef يوسف|Yusuf يوسف|Ibrahim إبراهيم|Sulaiman سليمان|Suleiman سليمان|Salem سالم|Salim سالم
    Sultan سلطان|Salman سلمان|Faisal فيصل|Turki تركي|Bandar بندر|Nawaf نواف|Mishal مشعل|Majid ماجد|Majed ماجد|Hamad حمد|Hamed حامد|Hamid حميد|Mubarak مبارك|Zayed زايد|Saif سيف|Saeed سعيد|Mansour منصور|Ali علي|Hassan حسن|Hasan حسن|Hussein حسين
    Hussain حسين|Jaber جابر|Jassim جاسم|Khalifa خليفة|Tariq طارق|Waleed وليد|Walid وليد|Yasser ياسر|Ziad زياد|Hisham هشام|Badr بدر|Sami سامي|Adel عادل|Talal طلال|Mishari مشاري|Musaed مساعد|Saleh صالح|Ayman أيمن|Osama أسامة|Anas أنس
    """
    static let englishFemale = """
    Fatima فاطمة|Maryam مريم|Mariam مريم|Aisha عائشة|Aysha عائشة|Khadija خديجة|Noura نورة|Nora نورة|Nura نورة|Sarah سارة|Sara سارة|Hessa حصة|Mona منى|Muna منى|Reem ريم|Latifa لطيفة|Haya هيا|Moza موزة|Sheikha شيخة|Amna آمنة|Hind هند|Huda هدى
    Layla ليلى|Leila ليلى|Zainab زينب|Salma سلمى|Asma أسماء|Maha مها|Amal أمل|Hala هالة|Dana دانة|Lulwa لولوة|Munira منيرة|Jawaher جواهر|Abeer عبير|Rania رانيا|Lina لينا|Yasmin ياسمين|Ghada غادة|Najla نجلاء|Wafa وفاء|Samira سميرة
    """
}
