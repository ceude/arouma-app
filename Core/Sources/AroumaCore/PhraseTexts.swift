import Foundation

/// Texts that can stand beside the tree. The Arabic of the verses and hadith comes from checked sources and must not be edited by hand.
enum PhraseTexts {
    static let duas: [PhraseText] = [
        PhraseText(id: "dua1", kind: .dua, arabic: "رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا", source: "", meaning: Text3(ar: "", tr: "Allah ölmüşlerimize rahmet etsin, hayatta olanlarımızı korusun, neslimize bereket versin.", en: "May God have mercy on our dead, protect our living, and bless our descendants.")),
        PhraseText(id: "dua2", kind: .dua, arabic: "اللهم ارحم من رحل من آبائنا، وبارك في أبنائنا، وألِّف بين قلوبنا", source: "", meaning: Text3(ar: "", tr: "Allah’ım, göçüp giden atalarımıza rahmet eyle, evlatlarımıza bereket ver, kalplerimizi birleştir.", en: "O God, have mercy on our forefathers who have departed, bless our children, and join our hearts.")),
        PhraseText(id: "dua3", kind: .dua, arabic: "رحم الله من مضى منّا، وبارك فيمن بقي", source: "", meaning: Text3(ar: "", tr: "Allah gidenlerimize rahmet etsin, kalanlarımıza bereket versin.", en: "May God have mercy on those of us who have gone, and bless those who remain.")),
    ]
    static let hadiths: [PhraseText] = [
        PhraseText(id: "hadith1", kind: .hadith, arabic: "تَعَلَّمُوا مِنْ أَنْسَابِكُمْ مَا تَصِلُونَ بِهِ أَرْحَامَكُمْ", source: "رواه الترمذي", meaning: Text3(ar: "", tr: "Akrabalarınızı gözetecek kadar soyunuzu öğrenin. (Tirmizî)", en: "Learn enough of your lineage to keep your ties of kinship. (al-Tirmidhi)")),
        PhraseText(id: "hadith2", kind: .hadith, arabic: "مَنْ أَحَبَّ أَنْ يُبْسَطَ لَهُ فِي رِزْقِهِ، وَيُنْسَأَ لَهُ فِي أَثَرِهِ، فَلْيَصِلْ رَحِمَهُ", source: "رواه البخاري", meaning: Text3(ar: "", tr: "Rızkının bol, ömrünün uzun olmasını isteyen, akrabasını gözetsin. (Buhârî)", en: "Whoever wishes for ample provision and a long life, let him keep his ties of kinship. (al-Bukhari)")),
    ]
    static let verses: [PhraseText] = [
        PhraseText(id: "furqan74", kind: .verse, arabic: "رَبَّنَا هَبْ لَنَا مِنْ أَزْوَٰجِنَا وَذُرِّيَّـٰتِنَا قُرَّةَ أَعْيُنٍ وَٱجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا", source: "الفرقان، من الآية 74", meaning: Text3(ar: "", tr: "Rabbimiz, bize eşlerimizden ve çocuklarımızdan göz aydınlığı ver, bizi takva sahiplerine önder kıl. (Furkân 74. ayetten)", en: "Our Lord, grant us joy in our spouses and our offspring, and make us a good example for the righteous. (from al-Furqan 74)")),
        PhraseText(id: "hujurat13", kind: .verse, arabic: "يَـٰٓأَيُّهَا ٱلنَّاسُ إِنَّا خَلَقْنَـٰكُم مِّن ذَكَرٍ وَأُنثَىٰ وَجَعَلْنَـٰكُمْ شُعُوبًا وَقَبَآئِلَ لِتَعَارَفُوٓا۟ۚ إِنَّ أَكْرَمَكُمْ عِندَ ٱللَّهِ أَتْقَىٰكُمْۚ إِنَّ ٱللَّهَ عَلِيمٌ خَبِيرٌ", source: "الحجرات 13", meaning: Text3(ar: "", tr: "Ey insanlar, sizi bir erkekle bir dişiden yarattık. Tanışasınız diye sizi milletlere ve kabilelere ayırdık. Allah katında en üstününüz, O’na karşı gelmekten en çok sakınanınızdır. Allah bilendir, her şeyden haberdardır. (Hucurât 13)", en: "O people, We created you from a male and a female and made you peoples and tribes so that you may know one another. The most honoured of you before God is the most mindful of Him. God is all-knowing, all-aware. (al-Hujurat 13)")),
    ]
    /// The line of poetry that belongs to the palm.
    static let palm = (first: "وَهَل يُنبِتُ الخَطِّيَّ إِلّا وَشيجُهُ", second: "وَتُغرَسُ إِلّا في مَنابِتِها النَّخلُ", poet: "زهير بن أبي سلمى")
}
