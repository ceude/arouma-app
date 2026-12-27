import AroumaCore
import SwiftUI
import UIKit

// MARK: 1 welcome
struct WelcomePage: View {
    @Environment(AppModel.self) private var app
    @State private var menu = false
    @State private var opening = false
    @State private var explaining = false
    @State private var trees: [FamilyStore.Entry] = []
    var body: some View {
        let l = app.language
        // the picture gives way on a small phone, so that the words and the buttons fit below it
        GeometryReader { s in ZStack(alignment: .topLeading) {
            Page(ground: .night, spacing: 8, side: 26, bottom: 8) { EmptyView() } content: {
                Image("welcome" + T.ofPicture[l]).resizable().scaledToFill().frame(height: min(440, max(250, s.size.height + s.safeAreaInsets.top - 340 - 56 * CGFloat(min(trees.count, 3)))), alignment: .top).clipped()
                    .overlay(alignment: .bottom) { LinearGradient(colors: [Color.night.opacity(0), .night], startPoint: .top, endPoint: .bottom).frame(height: 72) }
                    .padding(.horizontal, -26).accessibilityLabel(Text(T.welcomePicture[l]))
                Heading(T.welcomeTitle[l], l == .ar ? 46 : 38, color: .gold, lineHeight: 1.3, side: .middle).padding(.top, 10)
                Para(T.welcomeText[l], 17, color: Color(hex: 0xE9E6DA), side: .middle)
            } foot: {
                VStack(spacing: 2) {
                    ForEach(trees.prefix(3)) { e in BigButton(e.title.isEmpty ? T.otherTrees[l] : e.title, .outline, size: 16, height: 48, color: .gold) { app.open(e.id) }.padding(.bottom, 8) }
                    BigButton(T.welcomeStart[l], .gold) { app.go(.start) }.accessibilityIdentifier("start")
                    BigButton(T.welcomeBranch[l], .plain, size: 16, height: 48, color: .gold) { explaining = true }.accessibilityIdentifier("welcome-branch")
                    BigButton(T.welcomeBackup[l], .plain, size: 15, height: 46, color: Color(hex: 0xE9E6DA)) { opening = true }
                    Para(T.welcomeFree[l], 13.5, color: Color(hex: 0xB9C4BB), side: .middle)
                }
            }
            .ignoresSafeArea(edges: .top)
            HStack(alignment: .top) {
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Button { withAnimation(.easeOut(duration: 0.15)) { menu.toggle() } } label: { IconView(.globe, 23).foregroundStyle(Color.gold).frame(width: 48, height: 48).background(Color.night, in: Circle()).overlay { Circle().strokeBorder(Color(hex: 0xA98A4C), lineWidth: 1) } }
                        .accessibilityLabel(Text(T.language[l])).accessibilityIdentifier("language")
                    if menu {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(LanguageName.all, id: \.0) { x, name in
                                Button { menu = false; app.setLanguage(x) } label: { Text(name).font(.custom(x == .ar ? "IBMPlexSansArabic-" + (x == l ? "SemiBold" : "Medium") : "IBMPlexSans-" + (x == l ? "SemiBold" : "Medium"), size: 16, relativeTo: .body)).foregroundStyle(Color.ink).padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle()) }
                                    .buttonStyle(.plain).accessibilityAddTraits(x == l ? .isSelected : []).accessibilityIdentifier("language-\(x.rawValue)")
                            }
                        }
                        .padding(.vertical, 6).frame(width: 160).background(Color.surface, in: RoundedRectangle(cornerRadius: 16)).shadow(color: .black.opacity(0.4), radius: 15, y: 12)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 8)
        } }
        .background(Color.night.ignoresSafeArea())
        .onAppear { trees = app.others }
        .lowSheet($explaining) { HowToOpen { explaining = false; Task { @MainActor in _ = await Share.nothingAbove(within: 1.5); opening = true } } }
        .fileImporter(isPresented: $opening, allowedContentTypes: [FileKinds.backup, .data]) { r in FileKinds.read(r, in: app) { d, _ in app.receive(d, name: "x." + FamilyFile.fileExtension) } }
    }
}
/// A relative was sent a file and does not know what to do with it.
private struct HowToOpen: View {
    let choose: () -> Void
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language
        Heading(T.howToOpen[l], 27)
        step(1, T.howToOpen1[l]); step(2, T.howToOpen2[l])
        Para(T.howToOpen3[l], 15.5, color: .ink).padding(.top, 8)
        BigButton(T.howToOpenSaved[l], .outline, icon: .file, size: 16, action: choose)
    }
    private func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 12) { Text("\(n)").plex(15, .bold).foregroundStyle(Color.light).frame(width: 28, height: 28).background(Color.forest, in: Circle()); Text(t).plex(16.5, loose: true).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
    }
}
enum LanguageName { static let all: [(Language, String)] = [(.ar, "العربية"), (.tr, "Türkçe"), (.en, "English")] }

// MARK: 2 the family's name and the oldest ancestor
struct StartPage: View {
    let editing: Bool
    @Environment(AppModel.self) private var app
    @State private var title = ""
    @State private var founder = ""
    @State private var script = Script.latn
    @State private var older = ""
    /// The oldest ancestor has passed away. Ticked for a new tree, because it is nearly always so, but in sight and never without being seen.
    @State private var late = true
    @State private var loaded = false
    @State private var began = false
    var body: some View {
        let l = app.language, empty = app.family?.count == 0
        Page(spacing: l == .ar ? 18 : 12) { Header(back: editing && app.path.isEmpty ? { app.closeFamily() } : nil) } content: {
            Heading((editing && !empty ? T.editTitle : T.startTitle)[l], l == .ar ? 32 : 29)
            VStack(spacing: 8) {
                TitlePlate(title: title, founder: founder, language: l, script: l == .ar ? .arab : script)
                if l == .ar, !title.isEmpty { Text(T.treeLine(title.replacingOccurrences(of: "شجرة ", with: ""), founder, l)).plex(14.5).foregroundStyle(Color.ink).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
            }
            Field(T.familyName[l], $title, sample: T.familyNameSample[l], hint: T.familyNameHint[l], height: 56, ground: .surface).accessibilityIdentifier("family")
            Field(T.founder[l], $founder, sample: T.founderSample[l], hint: editing && !empty ? nil : T.founderHint[l], height: 56, ground: .surface).accessibilityIdentifier("founder")
            LateBox(on: $late, sex: .male, wide: true)
            if editing && !empty {
                Field(T.addAncestor[l], $older, hint: T.addAncestorHint[l], height: 56, ground: .surface)
            }
            if l != .ar { scriptChoice(l) }
        } foot: {
            if editing && !empty { BigButton(T.save[l]) { if save() { app.back() } }.accessibilityIdentifier("save") } else {
                VStack(spacing: 8) {
                    BigButton(T.startTree[l]) { if ready { start() }; if ready, let r = app.family?.rootID { app.proceed(to: [.addNames(r)]) } else { app.alert = .message(T.nameMissing[l]) } }.accessibilityIdentifier("begin")
                    BigButton(T.haveList[l], .outline, size: 16) { start(); app.proceed(to: [.paste(nil)]) }
                }
            }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if editing, let f = app.family { title = f.title; founder = f.founder; script = f.script; late = f.root?.passedAway ?? true } else { let b = app.begun; title = b.title; founder = b.founder; late = b.late; if let s = b.script { script = s } }
        }
        // the first artwork with this name is drawn while the finger is still on its way to the button
        .task(id: [title, founder, script.rawValue, late ? "1" : ""]) {
            guard ready, !editing || empty else { return }
            try? await Task.sleep(nanoseconds: 700_000_000); if Task.isCancelled { return }
            if let j = app.sampleJob(.mahtut, title: title, founder: founder, script: l == .ar ? .arab : script, late: late) { _ = try? await app.studio.picture(j, longest: OfferPage.pixels, look: app.shop.look(.mahtut, l), lane: .back) }
        }
        // left with the arrow or a swipe: what was typed is kept, and a line offers to take it back
        .onDisappear { if editing { save(leaving: true) } else if !began { app.begun = (title, founder, late, script) } }
    }
    private var ready: Bool { !Letters.clean(title).isEmpty && !Letters.clean(founder).isEmpty }
    private func start() {
        began = true; app.begun = ("", "", true, nil); let on = late
        if app.family?.count == 0 { let t = title, f = founder, s = script, l = app.language; app.edit { e in e.setTitle(t); e.setFounder(f, passedAway: on); if l != .ar { e.setScript(s) } }; if app.family?.rootID != nil || f.isEmpty { return } }
        app.begin(title: title, founder: founder, script: app.language == .ar ? nil : script, late: on)
    }
    /// Keeps what was changed on this page. `leaving`: without the button "save", so a line says it and offers to take it back.
    @discardableResult private func save(leaving: Bool = false) -> Bool {
        guard let was = app.family, was.count > 0 else { return true }
        let t = Letters.clean(title), f = Letters.clean(founder), s = script, o = Letters.clean(older), l = app.language, on = late
        guard (!t.isEmpty && t != was.title) || (!f.isEmpty && f != was.founder) || !o.isEmpty || (l != .ar && s != was.script) || on != was.root?.passedAway else { return true }
        let ok: Void? = app.edit(announce: leaving) { e in
            if let r = e.family.root, r.passedAway != on { try e.setPassedAway(r.id, on) }
            if !t.isEmpty, e.family.title != t { e.setTitle(t) }; if !f.isEmpty, e.family.founder != f { e.setFounder(f) }; if l != .ar, e.family.script != s { e.setScript(s) }
            if !o.isEmpty { try e.addAncestor(o) }
        }
        if ok != nil, let n = app.family { title = n.title; founder = n.founder; older = ""; late = n.root?.passedAway ?? on }
        return ok != nil
    }
    @ViewBuilder private func scriptChoice(_ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(T.whichScript[l]).plex(15, .bold, loose: true).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) { letters(.latn, l == .en ? "script_latn_en" : "script_latn", T.scriptLatin[l]); letters(.arab, l == .en ? "script_arab_en" : "script_arab", T.scriptArabic[l]) }
            if script == .arab, editing, let f = app.family, f.count > 0 {
                Button { if save() { app.go(.script) } } label: { HStack(spacing: 10) { Text(T.scriptNote[l]).plex(14.5, .bold).multilineTextAlignment(.leading); Spacer(minLength: 4); IconView(.fwd, 18) }.foregroundStyle(Color.forest).frame(minHeight: 44) }.buttonStyle(Pressed())
            } else if script == .arab { Para(T.spellText[l], 14, color: .ink) }
        }
    }
    private func letters(_ s: Script, _ picture: String, _ name: String) -> some View {
        Button { script = s } label: {
            VStack(spacing: 0) { Image(picture).resizable().scaledToFill().frame(height: 60).clipped(); Text(name).plex(14.5, .bold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, minHeight: 38) }
                .background(Color.surface).clipShape(RoundedRectangle(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(script == s ? Color.forest : Color(hex: 0xC9CCC3), lineWidth: 2) }
        }
        .buttonStyle(.plain).accessibilityLabel(Text(name)).accessibilityAddTraits(script == s ? .isSelected : [])
    }
}
/// The plate at the head of the artwork with the name that is being typed.
struct TitlePlate: View {
    let title: String, founder: String, language: Language, script: Script
    @Environment(AppModel.self) private var app
    @State private var image: UIImage?
    var body: some View {
        ZStack { Color(hex: 0xF0E6CF); if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .aspectRatio(407.0 / 98, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 14)).accessibilityElement(children: .ignore).accessibilityLabel(Text(T.titlePreview[language] + ": " + title)).accessibilityAddTraits(.isImage)
            .task(id: "\(title)|\(script)|\(language)") {
                try? await Task.sleep(nanoseconds: 350_000_000); if Task.isCancelled { return }
                let t = title.isEmpty ? T.familyNameSample[language] : title
                guard let j = try? ArtJob(titleOf: t, founder: T.founderSample[language], language: language, script: script), let r = try? await app.studio.region(j, x: 146.5, y: 61, width: 407, height: 98, scale: 2.6, look: .clean), !Task.isCancelled, let c = r.cgImage else { return }
                image = UIImage(cgImage: c)
            }
    }
}

// MARK: 3 names, one after the other
struct AddNamesPage: View {
    @State private var model: Adding
    @State private var speaking = false
    @State private var choosing = false
    @Environment(AppModel.self) private var app
    @FocusState private var typing: Bool
    init(app: AppModel, father: Person.ID) { _model = State(initialValue: Adding(app, father: father)) }
    var body: some View {
        let l = app.language, f = app.family, kids = model.children, father = f?[model.father], next = model.next.flatMap { n in f.map { Lineage.childrenHeading(of: n.id, in: $0, l) } }
        VStack(spacing: 0) {
            if kids.isEmpty {
                Header(T.treeOf(f?.title ?? "", l), back: leave)
                Sprout(name: father?.name(in: f?.script ?? .arab) ?? "", late: father?.passedAway ?? false).frame(height: typing ? 150 : 215)
            } else {
                Header(f.map { Lineage.childrenHeading(of: model.father, in: $0, l) } ?? "", sub: Grammar.children(sons: kids.filter { $0.sex == .male }.count, daughters: kids.filter { $0.sex == .female }.count, l), back: leave) { Button { leave() } label: { Text(T.done[l]).plex(17, .bold).foregroundStyle(Color.forest).frame(minWidth: 48, minHeight: 48) }.accessibilityIdentifier("done") }
                Bough(father: father?.name(in: f?.script ?? .arab) ?? "", late: father?.passedAway ?? false, kids: kids.map { ($0.name(in: f?.script ?? .arab), $0.passedAway) }).frame(height: 94)
            }
            Shelf {
                ScrollView {
                    VStack(alignment: .leading, spacing: kids.isEmpty ? 14 : 10) {
                        if kids.isEmpty { VStack(alignment: .leading, spacing: 2) { Heading(f.map { Lineage.childrenHeading(of: model.father, in: $0, l) } ?? "", 29); Para(T.eldestHint[l], 16, color: .ink) } }
                        entry(l, first: kids.isEmpty)
                        if let a = model.apart { LinkButton(T.apart(a.count, l), height: 40) { model.setApart() }.accessibilityIdentifier("apart") }
                        kind(l)
                        // directly below the field: at the end of a long list it would lie under the keyboard
                        if !kids.isEmpty, let next { LinkButton(T.nextKids(next, l), height: 44) { goOn() }.accessibilityIdentifier("next-father") }
                        if kids.isEmpty {
                            // a father without children is no dead end, and he is not asked about again
                            if model.father != f?.rootID { LinkButton(father?.sex == .female ? T.noKidsF(next, l) : T.noKids(next, l), height: 44) { model.setNoChildren(); goOn() }.accessibilityIdentifier("no-children") }
                            ways(l).padding(.top, 16)
                        } else { list(kids, l); ways(l).padding(.top, 6) }
                    }
                    .padding(.horizontal, 20).padding(.top, kids.isEmpty ? 20 : 14).padding(.bottom, 16)
                }
                .scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
            }
        }
        .background(Color.page.ignoresSafeArea()).toolbar(.hidden, for: .navigationBar)
        .onAppear { if !kids.isEmpty { typing = true } }
        .onDisappear { model.add(leaving: true) }                           // also after a swipe, and before a list is pasted
        .lowSheet($speaking) { VoiceSheet(sex: model.sex) { n, s in model.add(n, s) } }
        .fileImporter(isPresented: $choosing, allowedContentTypes: FileKinds.lists) { r in FileKinds.read(r, in: app) { d, n in if app.startImport(d, name: n, father: model.father) { app.go(.importFile) } } }
    }
    private func leave() { model.add(leaving: true); app.back() }
    private func goOn() { if model.canAdd, !model.names.isEmpty, !model.add() { return }; if let n = model.next { app.swap(.addNames(n.id)) } else { app.back() } }
    private func entry(_ l: Language, first: Bool) -> some View {
        HStack(spacing: 8) {
            NameField((model.sex == .female ? T.nextDaughterField : first ? T.eldestField : T.nextField)[l], $model.text, label: T.writeName[l], strong: typing) { model.add(); typing = true }.focused($typing).submitLabel(.next).accessibilityIdentifier("name")
            Button { model.add(); typing = true } label: { Text(T.addName[l]).plex(16, .bold).foregroundStyle(Color.light).frame(minWidth: 86, minHeight: 54).background(Color.forest, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Pressed()).accessibilityIdentifier("add")
        }
    }
    private func kind(_ l: Language) -> some View {
        Beside {
            Segments([(Sex.male, T.son[l]), (Sex.female, T.daughter[l])], $model.sex, label: T.sonOrDaughter[l])
            LateBox(on: $model.late, sex: model.sex)
        }
    }
    private func ways(_ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Para(T.allAtOnce[l], 14.5, color: .ink)
            Beside { way(T.wayPaste[l], .paste) { app.go(.paste(model.father)) }; way(T.wayExcel[l], .sheet) { choosing = true }; way(T.wayVoice[l], .mic) { typing = false; speaking = true } }
        }
    }
    private func way(_ t: String, _ i: Icon, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { VStack(spacing: 4) { IconView(i, 20); Text(t).plex(13.5, .bold).multilineTextAlignment(.center) }.foregroundStyle(Color.forest).frame(maxWidth: .infinity, minHeight: 58).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.softBorder, lineWidth: 1.5) }.contentShape(Rectangle()) }.buttonStyle(Pressed())
    }
    private func list(_ kids: [Person], _ l: Language) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(kids.enumerated()), id: \.element.id) { i, p in
                HStack(spacing: 12) {
                    Button { app.go(.editPerson(p.id)) } label: {
                        HStack(spacing: 12) { Text("\(i + 1)").plex(14).foregroundStyle(Color.muted).frame(minWidth: 18); Text(p.name).amiri(21).foregroundStyle(Color.ink); Spacer(minLength: 4); Text((p.sex == .male ? T.son : T.daughter)[l] + (p.passedAway ? " · " + (p.sex == .male ? T.lateM : T.lateF)[l] : "")).plex(14).foregroundStyle(Color.muted) }.contentShape(Rectangle())
                    }
                    .buttonStyle(Pressed())
                    Menu { Button(T.moveUp[l]) { model.shift(p.id, by: -1) }.disabled(i == 0); Button(T.moveDown[l]) { model.shift(p.id, by: 1) }.disabled(i == kids.count - 1) } label: { IconView(.grip, 20).foregroundStyle(Color.chevron).frame(width: 44, height: 42) }.accessibilityLabel(Text(T.changePlace[l]))
                }
                .frame(minHeight: 42).overlay(alignment: .bottom) { Rule() }
                .draggable(String(p.id)).dropDestination(for: String.self) { s, _ in drop(s.first, at: i, kids) }
            }
        }
    }
    private func drop(_ s: String?, at i: Int, _ kids: [Person]) -> Bool {
        guard let s, let id = Int(s), let from = kids.firstIndex(where: { $0.id == id }), from != i else { return false }
        model.moved(from: IndexSet(integer: from), to: i > from ? i + 1 : i); return true
    }
}
/// «متوفّى»: the box to tick for somebody who has passed away.
struct LateBox: View {
    @Binding var on: Bool
    let sex: Sex; var wide = false
    @Environment(AppModel.self) private var app
    var body: some View {
        Button { on.toggle() } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Color(hex: 0xA98A4C) : Color.softBorder, lineWidth: 1.5).frame(width: 20, height: 20).overlay { if on { IconView(.check, 15, width: 2.6).foregroundStyle(Color(hex: 0x6B471A)) } }
                Text((sex == .male ? T.lateM : T.lateF)[app.language]).plex(15, .bold).foregroundStyle(Color.ink)
            }
            .padding(.horizontal, wide ? 16 : 12).frame(minWidth: 116, maxWidth: wide ? .infinity : nil, minHeight: 50, alignment: wide ? .leading : .center).background(on ? Color.question : Color.clear, in: RoundedRectangle(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(on ? Color(hex: 0xA98A4C) : Color.softBorder, lineWidth: 1.5) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("late")
    }
}
/// The names that are spoken appear one after the other.
struct VoiceSheet: View {
    @State var sex: Sex
    let take: ([String], Sex) -> Void
    init(sex: Sex, take: @escaping ([String], Sex) -> Void) { _sex = State(initialValue: sex); self.take = take }
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var voice = Voice()
    var body: some View {
        let l = app.language
        Heading(T.wayVoice[l], 27)
        switch voice.state {
        case .noAccess: Para(T.voiceNoAccess[l], 16, color: .ink); BigButton(T.phoneSettings[l]) { Share.openSettings() }
        case .notHere: Para(T.voiceNotHere[l], 16, color: .ink); BigButton(T.close[l]) { dismiss() }
        default:
            Para((voice.names.isEmpty ? T.speakNow : T.heard)[l], 16, color: .ink)
            Segments([(Sex.male, T.sons[l]), (Sex.female, T.daughters[l])], $sex, label: T.voiceWho[l])
            if voice.state == .listening { HStack(spacing: 8) { Circle().fill(Color.danger).frame(width: 10, height: 10); Text(T.voiceListening[l]).plex(15, .bold).foregroundStyle(Color.ink) } }
            Flow { ForEach(Array(voice.names.enumerated()), id: \.offset) { i, n in Chip(action: { voice.stop(); voice.remove(i) }) { Text(n).amiri(20) }.accessibilityHint(Text(T.delete[l])) } }
            BigButton(voice.names.isEmpty ? T.voiceStop[l] : T.addCount(voice.names.count, l)) { let n = voice.names; voice.stop(); if !n.isEmpty { take(n, sex) }; dismiss() }
        }
        Color.clear.frame(height: 0).task { await voice.start(l) }.onDisappear { voice.stop() }
    }
}

// MARK: the small branch above the list
/// A name in the engine's manner on one of its plates or leaves. Pictures of the plates come from the engine; the letters are set here.
struct Plate: View {
    let name: String, late: Bool, height: CGFloat
    var body: some View {
        let size = height * 0.42, w = PlateSize.width(name, size), kind = w < height * 0.9 ? "plate_s" : w < height * 1.35 ? "plate_m" : "plate_l"
        Text(name).font(.custom("Amiri-Bold", fixedSize: size)).lineLimit(1).fixedSize().foregroundStyle(late ? Color(hex: 0x2B160C) : Color(hex: 0xF7EED6)).padding(.horizontal, height * 0.42).frame(height: height)
            .background { Image(late ? kind + "_late" : kind).resizable() }
    }
}
struct Leaf: View {
    let name: String?, late: Bool, height: CGFloat
    var body: some View {
        if let name {
            let size = height * 0.44, w = PlateSize.width(name, size), kind = w < height * 0.9 ? "leaf_s" : w < height * 1.5 ? "leaf_m" : "leaf_l"
            Text(name).font(.custom("Amiri-Bold", fixedSize: size)).lineLimit(1).fixedSize().foregroundStyle(Color(hex: 0xF7EED6)).padding(.horizontal, height * 0.62).frame(height: height).background { Image(kind).resizable().saturation(late ? 0.35 : 1).colorMultiply(late ? Color(hex: 0xF0D9A0) : .white) }
        } else { Image("leaf_wait").resizable().frame(width: height * 2.45, height: height) }
    }
}
enum PlateSize { static func width(_ t: String, _ size: CGFloat) -> CGFloat { NSString(string: t).size(withAttributes: [.font: UIFont(name: "Amiri-Bold", size: size) ?? .boldSystemFont(ofSize: size)]).width } }
private let bark = Color(hex: 0x5B3A20)

/// The first ancestor alone, with three leaves that wait for a name.
struct Sprout: View {
    let name: String, late: Bool
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, x = w / 2, y = h - 43, tips = [CGPoint(x: x - w * 0.13, y: y - h * 0.42), CGPoint(x: x + w * 0.13, y: y - h * 0.42), CGPoint(x: x, y: y - h * 0.40)]
            ZStack {
                Image("paper").resizable().scaledToFill().frame(width: w, height: h).clipped()
                Path { p in for t in tips { p.move(to: CGPoint(x: x + (t.x - x) * 0.05, y: y - 8)); p.addQuadCurve(to: t, control: CGPoint(x: x + (t.x - x) * 0.4, y: y - 18 + (t.y - y + 18) * 0.62)) } }.stroke(bark, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                Leaf(name: nil, late: false, height: 34).rotationEffect(.degrees(20), anchor: .trailing).position(x: tips[0].x - 40, y: tips[0].y)
                Leaf(name: nil, late: false, height: 34).scaleEffect(x: -1).rotationEffect(.degrees(-20), anchor: .leading).position(x: tips[1].x + 40, y: tips[1].y)
                Leaf(name: nil, late: false, height: 34).rotationEffect(.degrees(65), anchor: .trailing).position(x: tips[2].x - 40, y: tips[2].y)
                Plate(name: name, late: late, height: 54).position(x: x, y: y)
            }
        }
        .environment(\.layoutDirection, .leftToRight).clipped().accessibilityElement(children: .ignore).accessibilityLabel(Text(name))
    }
}
/// Father and children on one bough in order of age. The names stand in the list below as well.
struct Bough: View {
    let father: String, late: Bool, kids: [(String, Bool)]
    @Environment(\.layoutDirection) private var direction
    var body: some View {
        let rtl = direction == .rightToLeft
        ScrollViewReader { r in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    Plate(name: father, late: late, height: 40).padding(.leading, 10).zIndex(1)
                    HStack(alignment: .center, spacing: -8) {
                        ForEach(Array(kids.enumerated()), id: \.offset) { i, k in Leaf(name: k.0, late: k.1, height: 32).rotationEffect(.degrees(rtl ? (i % 2 == 0 ? 10 : -10) : (i % 2 == 0 ? -10 : 10))).offset(y: i % 2 == 0 ? -19 : 19).id(i) }
                    }
                    .padding(.horizontal, 14).background { Capsule().fill(bark).frame(height: 5).padding(.leading, -6) }
                }
                .frame(minHeight: 94)
            }
            .background { Image("paper").resizable().scaledToFill() }.clipped()
            .onChange(of: kids.count) { _, n in withAnimation { r.scrollTo(n - 1, anchor: .trailing) } }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(father + ": " + kids.map(\.0).joined(separator: "، ")))
    }
}

// MARK: names in Arabic letters
struct ScriptPage: View {
    @Environment(AppModel.self) private var app
    @State private var written: [String: String] = [:]
    var body: some View {
        let l = app.language, items = app.family.map(SpellingItem.open) ?? [], two = items.filter { $0.proposals.count > 1 }, clear = items.filter { $0.proposals.count <= 1 }
        Page(spacing: 12) { Header() } content: {
            Heading(T.spellTitle[l], 29); Para((items.isEmpty ? T.spellDone : T.spellText)[l], 15.5, color: .ink)
            ForEach(two.prefix(3)) { i in
                VStack(alignment: .leading, spacing: 10) {
                    Text(T.spellAsk(i.name, l)).plex(15, .bold).foregroundStyle(Color.ink)
                    HStack(spacing: 8) { ForEach(Array(zip(i.proposals, l == .ar ? i.proposals.map { _ in nil } : SpellingSound.hints(i.proposals, for: i.name))).prefix(3), id: \.0) { s, sound in Chip(wide: true, action: { app.edit { $0.confirmSpellings(i.confirmed(s)) } }) { VStack(spacing: 0) { Text(s).amiri(22); if let sound { Text(sound).plex(14) } } } } }
                    NameField("", Binding(get: { written[i.id] ?? "" }, set: { written[i.id] = $0 }), label: i.name + ", " + T.inArabic[l], size: 22, height: 46) { take(i) }.environment(\.layoutDirection, .rightToLeft)
                }
                .padding(.horizontal, 16).padding(.vertical, 13).background(Color.question, in: RoundedRectangle(cornerRadius: 16))
            }
            if !clear.isEmpty {
                Card {
                    LazyVStack(spacing: 0) {
                        ForEach(clear) { i in
                            HStack(spacing: 12) {
                                Text(i.name).plex(17, .medium).foregroundStyle(Color.ink); Spacer(minLength: 4)
                                TextField(text: Binding(get: { written[i.id] ?? i.proposals.first ?? "" }, set: { written[i.id] = $0 })) { Text(i.name + ", " + T.inArabic[l]) }.font(.custom("Amiri-Regular", size: 23, relativeTo: .body)).multilineTextAlignment(.center).foregroundStyle(Color.ink).autocorrectionDisabled().environment(\.layoutDirection, .rightToLeft)
                                    .frame(width: 164).frame(minHeight: 46).background(Color.white, in: RoundedRectangle(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.softBorder, lineWidth: 1.5) }
                            }
                            .frame(minHeight: 56).overlay(alignment: .bottom) { Rule() }
                        }
                    }
                }
            }
        } foot: {
            BigButton((clear.isEmpty ? T.done : T.confirm)[l]) {
                app.edit { e in var all: [Person.ID: String] = [:]; for i in clear { let s = written[i.id] ?? i.proposals.first ?? ""; if !s.isEmpty { all.merge(i.confirmed(s)) { a, _ in a } } }; e.confirmSpellings(all) }
                if two.isEmpty || clear.isEmpty { app.back() }         // names with two spellings may stay open
            }
        }
    }
    /// Typed in Latin letters: the spelling in Arabic letters is put into the field, to be looked at and confirmed.
    private func take(_ i: SpellingItem) {
        guard let s = written[i.id].map(Letters.clean), !s.isEmpty else { return }
        if Letters.hasArabic(s) { app.edit { $0.confirmSpellings(i.confirmed(s)) } } else if let a = ArabicSpelling.propose(s, app.language).first { written[i.id] = a }
    }
}
