import AroumaCore
import Foundation

/// An invented family: for the pictures of the pages, for tests, and as the sample on the page that offers the artworks to somebody who has typed no names yet.
enum Demo {
    static func family(_ l: Language, script: Script? = nil) -> Family {
        let ar = l == .ar
        let lines = ar ? """
        حمد: ناصر، علي، عمر، سليمان، يوسف
        ناصر بن حمد: خالد، راشد، سعد، منيرة
        خالد بن ناصر: عبدالله، زايد، سلطان، حصة
        راشد بن ناصر: فهد، نورة، ناصر، سارة، عبدالعزيز
        سعد بن ناصر: عبدالله، بدر، لطيفة
        علي بن حمد: جابر، محمد، صالح
        جابر بن علي: ماجد، تركي، هند
        محمد بن علي: نايف، مشعل، ريم
        عمر بن حمد: عبدالله، خالد، محمد، عثمان
        عبدالله بن عمر: مازن، طلال، أمل
        محمد بن عمر: فيصل، سعود
        سليمان بن حمد: سعد، عبدالعزيز، موضي
        سعد بن سليمان: هزاع، بندر
        عبدالعزيز بن سليمان: وليد، سامي، دانة
        يوسف بن حمد: إبراهيم، أحمد
        إبراهيم بن يوسف: يوسف، حمد، جواهر
        """ : l == .tr ? """
        Hamdi: Nasuh, Ali, Ömer, Selman, Yusuf
        Hamdi oğlu Nasuh: Halit, Raşit, Sadık, Münire
        Nasuh oğlu Halit: Abdullah, Ziya, Sultan, Hafize
        Nasuh oğlu Raşit: Fatih, Nur, Kemal, Sare, Aziz
        Nasuh oğlu Sadık: Emin, Bedir, Latife
        Hamdi oğlu Ali: Cabir, Mehmet, Salih
        Ali oğlu Cabir: Macit, Turgut, Hande
        Ali oğlu Mehmet: Nail, Mesut, Reyhan
        Hamdi oğlu Ömer: İlhan, Hasan, Murat, Osman
        Ömer oğlu İlhan: Mazhar, Talat, Emel
        Ömer oğlu Murat: Faysal, Suat
        Hamdi oğlu Selman: Saim, Azmi, Müge
        Selman oğlu Saim: Hazım, Bülent
        Selman oğlu Azmi: Velit, Sami, Dilara
        Hamdi oğlu Yusuf: İbrahim, Ahmet
        Yusuf oğlu İbrahim: Vedat, Haldun, Cevahir
        """ : """
        Hamad: Nasir, Ali, Omar, Sulayman, Yusuf
        Nasir son of Hamad: Khalid, Rashid, Saad, Munira
        Khalid son of Nasir: Abdullah, Zayid, Sultan, Hessa
        Rashid son of Nasir: Fahd, Noura, Majid, Sarah, Aziz
        Saad son of Nasir: Karim, Badr, Latifa
        Ali son of Hamad: Jabir, Muhammad, Salih
        Jabir son of Ali: Amir, Turki, Hind
        Muhammad son of Ali: Nayif, Mishal, Reem
        Omar son of Hamad: Idris, Hasan, Mahmoud, Uthman
        Idris son of Omar: Mazin, Talal, Amal
        Mahmoud son of Omar: Faisal, Saud
        Sulayman son of Hamad: Said, Tariq, Maha
        Said son of Sulayman: Hazza, Bandar
        Tariq son of Sulayman: Walid, Sami, Dana
        Yusuf son of Hamad: Ibrahim, Ahmad
        Ibrahim son of Yusuf: Zaki, Hamdan, Jawahir
        """
        let girls: Set<String> = ["منيرة", "حصة", "نورة", "سارة", "لطيفة", "هند", "ريم", "أمل", "موضي", "دانة", "جواهر", "Münire", "Hafize", "Nur", "Sare", "Latife", "Hande", "Reyhan", "Emel", "Müge", "Dilara", "Cevahir", "Munira", "Hessa", "Noura", "Sarah", "Latifa", "Hind", "Reem", "Amal", "Maha", "Dana", "Jawahir"]
        var e = FamilyEditor(Family(title: T.familyNameSample[l], founder: T.founderSample[l], language: l, script: script, founderPassedAway: true, now: Date(timeIntervalSince1970: 1_790_000_000)))
        guard let root = e.family.rootID else { return e.family }
        var at: [String: Person.ID] = [:]
        for (i, line) in lines.split(separator: "\n").map(String.init).enumerated() {
            let p = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }; guard p.count == 2 else { continue }
            let father = i == 0 ? root : at[p[0]] ?? root
            let fatherName = i == 0 ? p[0] : e.family[father]?.name ?? ""
            for n in p[1].split(whereSeparator: { "،,".contains($0) }).map({ $0.trimmingCharacters(in: .whitespaces) }) {
                let late = i == 0 || (i < 5 && ["ناصر", "عمر", "Nasuh", "Hamdi"].contains(fatherName) && ["خالد", "محمد", "Halit"].contains(n))
                if let id = try? e.add(n, sex: girls.contains(n) ? .female : .male, to: father, passedAway: late && i != 0 || i == 0 && ["ناصر", "علي", "عمر", "Nasuh", "Ali", "Ömer", "Nasir", "Omar"].contains(n)) {
                    let key = ar ? "\(n) بن \(fatherName)" : l == .tr ? "\(fatherName) oğlu \(n)" : "\(n) son of \(fatherName)"
                    if at[key] == nil { at[key] = id }
                }
            }
        }
        if let k = e.family.allPeople.first(where: { ["عبدالله", "Abdullah"].contains($0.name) }) { e.setMe(k.id) }
        if let r = e.family.allPeople.first(where: { ["راشد", "Raşit", "Rashid"].contains($0.name) }) { try? e.change(r.id) { $0.birth = LifeDate(.hijri, 1372); $0.passedAway = true; $0.death = LifeDate(.hijri, 1445) } }
        if script == .arab { e.confirmSpellings(Dictionary(uniqueKeysWithValues: SpellingItem.open(in: e.family).flatMap { s in s.people.map { ($0, s.proposals.first ?? s.name) } })) }
        return e.family
    }
}
