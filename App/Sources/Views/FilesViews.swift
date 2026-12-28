import AroumaCore
import SwiftUI
import UIKit

extension AppModel {
    /// Hands the backup to the share sheet: Files, iCloud Drive, a chat.
    func keepBackup() { if let u = backupFile() { Share.show([u]) { sent in if sent { self.backupWasKept() } } } }
}
private struct Gear: View { @Environment(AppModel.self) private var app; var body: some View { Button { app.go(.settings) } label: { IconView(.gear, 23).foregroundStyle(Color.forest).frame(width: 48, height: 48).background(Color.action, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Pressed()).accessibilityLabel(Text(T.settings[app.language])).accessibilityIdentifier("settings") } }

// MARK: 18 the files
struct FilesPage: View {
    @Environment(AppModel.self) private var app
    @State private var choosing: Choice?
    @State private var asking = false
    /// What a chosen size is for: only the file, or the file with the message for the print shop.
    private enum Choice { case large, small, shop }
    var body: some View {
        let l = app.language, m = app.files
        Page(spacing: 9, bottom: 10) { EmptyView() } content: {
            if let a = m.shownArt { full(a, m, l) } else { empty(l) }
        }
        .lowSheet($asking) { sizes(l) }
        .onAppear { let b = UIScreen.main.nativeBounds; m.screen = (Int(min(b.width, b.height)), Int(max(b.width, b.height))) }
        .overlay { if let w = m.making { working(w.progress, l) } }
        .onChange(of: m.failed) { _, f in if f { app.alert = .message(T.makingFailed[l]) } }
    }
    @ViewBuilder private func empty(_ l: Language) -> some View {
        HStack(alignment: .top, spacing: 8) { Heading(T.files[l], 32); Gear() }.padding(.top, 11)
        Spacer(minLength: 10)
        VStack(spacing: 16) {
            IconView(.leaf, 52, width: 1.1).foregroundStyle(Color(hex: 0xC3B48F)).frame(width: 134, height: 198).background(Color(hex: 0xF3ECDB)).padding(8).background(Color.wood).shadow(color: Color.ink.opacity(0.24), radius: 14, y: 14).accessibilityHidden(true)
            VStack(spacing: 2) { Heading(T.filesEmpty[l], 28, side: .middle); Para(T.filesEmptyText[l], 16, color: .ink, side: .middle) }.padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
        Spacer(minLength: 10)
        VStack(spacing: 2) {
            if let t = app.shop.message { Para(t[l], 15, color: .bronze, weight: .bold, side: .middle) }
            BigButton(T.chooseYours[l]) { app.tab = .collection }.accessibilityIdentifier("choose")
            LinkButton(T.restore[l]) { Task { await app.shop.restore() } }.accessibilityIdentifier("restore")
        }
    }
    @ViewBuilder private func full(_ a: ArtID, _ m: FilesModel, _ l: Language) -> some View {
        let owned = app.shop.owned, shown = m.sized(app.family?.artworks[a]?.paper.map(Paper.of) ?? .majlis)
        HStack(alignment: .top, spacing: 8) { Heading(T.filesReady[l], 25); Gear() }.padding(.top, 11)
        if owned.count > 1 { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(owned, id: \.self) { x in Chip(Artwork.of(x).name[l], on: x == a) { m.art = x } } } }.accessibilityElement(children: .contain).accessibilityLabel(Text(T.otherArtworks[l])) }
        if m.hasTwoCopies {
            VStack(alignment: .leading, spacing: 5) { Segments([(ArtRequest.Copy.majlis, ArtRequest.Copy.majlis.title[l]), (.home, ArtRequest.Copy.home.title[l])], Binding(get: { m.copy }, set: { m.copy = $0 }), label: T.whichCopy[l], size: 15.5); Para((m.copy == .majlis ? T.copyMajlisText : T.copyHomeText)[l], 14.5, color: .ink).padding(.horizontal, 4) }
        }
        Card {
            RowButton(T.filePrint[l], T.filePrintText(shown.measure(l), l), icon: .print, end: .share, height: 56, tint: .forest) { choosing = .large; asking = true }.accessibilityIdentifier("file-print")
            RowButton(T.fileSmall[l], T.fileSmallText[l], icon: .file, end: .share, height: 56, tint: .forest) { choosing = .small; asking = true }.accessibilityIdentifier("file-small")
            RowButton(T.fileChat[l], T.fileChatText[l], icon: .chat, end: .share, height: 56, tint: .forest) { send(.chat) }.accessibilityIdentifier("file-chat")
            RowButton(T.fileWallpaper[l], T.fileWallpaperText[l], icon: .phone, end: .share, height: 56, tint: .forest) { send(.wallpaper) }.accessibilityIdentifier("file-wallpaper")
            RowButton(T.fileAgain[l], T.fileAgainText[l], icon: .plus, height: 56, tint: .forest) { app.go(.names(nil)) }.accessibilityIdentifier("file-again")
            RowButton((l == .ar && app.family?.hasDaughters == true ? T.fileChangeAr : T.fileChange)[l], icon: .pen, height: 56, last: true, tint: .forest) { app.order.choose(a); app.go(app.order.steps[0]) }.accessibilityIdentifier("file-change")
        }
        Spacer(minLength: 4)
        VStack(alignment: .leading, spacing: 8) {
            Heading(T.shopMessage[l], 21, color: .gold, lineHeight: 1.3); Para(m.message(m.order(shown)), 15, color: .light)
            Button { choosing = .shop; asking = true } label: { HStack(spacing: 8) { Text(T.paperNow(shown.measure(l), l)).plex(15, .bold); Text(T.change[l]).plex(15, .bold).underline().foregroundStyle(Color.gold) }.foregroundStyle(Color.light).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Pressed()).accessibilityIdentifier("file-size")
            Button { send(.page(shown), message: true) } label: { HStack(spacing: 10) { IconView(.share, 20); Text((!m.hasTwoCopies ? T.sendShop : m.copy == .majlis ? T.sendMajlis : T.sendHome)[l]).plex(16.5, .bold).multilineTextAlignment(.center) }.foregroundStyle(Color.ink).padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 50).background(Color.gold, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Pressed()).accessibilityIdentifier("send-shop")
        }
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 16).background(Color.forest, in: RoundedRectangle(cornerRadius: 20))
    }
    @ViewBuilder private func sizes(_ l: Language) -> some View {
        Heading(T.whichSize[l], 27)
        ForEach(choosing == .small ? FilesModel.small : choosing == .large ? FilesModel.large : FilesModel.large + FilesModel.small) { p in RowButton(app.files.sized(p).measure(l), p.place[l], icon: .print, end: choosing == .shop ? .fwd : .share, height: 58, tint: .forest) { asking = false; if choosing == .shop { if let a = app.files.shownArt { app.edit { $0.setPaper(p.id, of: a) } } } else { send(.page(p)) } } }
    }
    private func working(_ f: Double, _ l: Language) -> some View {
        ZStack {
            Color(hex: 0x0C1C16).opacity(0.5).ignoresSafeArea()
            VStack(spacing: 14) { Text(T.making[l]).plex(16, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center); ProgressView(value: min(max(f, 0), 1)).tint(Color.forest); LinkButton(T.cancel[l], height: 44) { app.files.cancel() } }.padding(22).frame(maxWidth: 300).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
        }
    }
    private func send(_ k: FilesModel.Kind, message: Bool = false) {
        // daughters were added after the purchase, or the app speaks Arabic since: first their question, then the file
        if let a = app.files.shownArt, let f = app.family, DaughterRule.mustAsk(f, app: app.language) { app.order.choose(a); app.go(.daughters); return }
        Task { @MainActor in
            UIApplication.shared.isIdleTimerDisabled = true; defer { UIApplication.shared.isIdleTimerDisabled = false }
            guard let u = await app.files.make(k) else { return }
            if message, case .page(let p) = k { Share.show([app.files.message(app.files.order(p)), u]) } else { Share.show([u]) }
        }
    }
}

// MARK: 19 settings
struct SettingsPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.locale) private var locale
    @State private var opening = false
    @State private var deleting = false
    @State private var history: [Family] = []
    @State private var earlier = false
    var body: some View {
        let l = app.language
        Page(spacing: l == .ar ? 14 : 12) { Header() } content: {
            Heading(T.settings[l], 32)
            // first of all, so that nobody has to go through the steps of an artwork to find what can be bought
            Card {
                if !app.isBranch, app.family != nil, app.shop.owned.count < ArtID.allCases.count { RowButton(T.shopRow[l], prices(l), icon: .frame, height: 62, tint: .forest) { app.show(.shop) }.accessibilityIdentifier("shop") }
                RowButton(T.restore[l], app.shop.message?[l] ?? bought(l), height: 56, last: true) { Task { await app.shop.restore() } }.accessibilityIdentifier("restore")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(T.appLanguage[l]).plex(15, .bold).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                languages(l); Para(T.duaStays[l], 14.5, color: .ink)
                if l != .ar, let f = app.family { Card { RowButton(T.scriptOfNames[l], (f.script == .arab ? T.scriptNowArabic : T.scriptNowLatin)[l], height: 54, last: true) { app.go(.editTitle) } } }
            }
            Card(pad: 4) {
                Text(T.onlyHere[l]).plex(17, .bold).foregroundStyle(Color.ink).padding(.top, 10).accessibilityAddTraits(.isHeader); Para(T.onlyHereText[l], 14.5, color: .ink).padding(.vertical, 4)
                if let f = app.family { RowButton(T.backup[l], FamilyStore.backupLine(app.store.lastBackup(f.id), l), height: 58) { app.keepBackup() }.id(app.edition).accessibilityIdentifier("backup") }
                RowButton(T.openBackup[l], T.openBackupText[l], height: 58, last: app.family == nil) { opening = true }
                if app.family != nil {
                    RowButton(T.exportExcel[l], T.exportExcelText[l], height: 58, last: history.count < 2) { if let u = app.workbookFile() { Share.show([u]) } }
                    if history.count > 1 { RowButton(T.earlier[l], height: 58, last: true) { earlier = true } }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(T.fontSize[l]).plex(15, .bold).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                Segments([(LetterSize.phone, T.fontNormal[l]), (.large, T.fontLarge[l]), (.largest, T.fontLargest[l])], Binding(get: { app.letters }, set: { app.setLetters($0) }), label: T.fontSize[l])
            }
            if let c = app.lastChange { Card { RowButton(T.lastChange[l], c, end: .undo, height: 58, last: true, tint: .forest) { app.undo() }.accessibilityIdentifier("undo-last") } }
            if !app.others.isEmpty || app.family != nil {
                Card {
                    ForEach(app.others) { o in RowButton(o.title.isEmpty ? o.founder : o.title, Grammar.count(o.count, .name, l), height: 54) { app.flush(); app.open(o.id); app.home() } }
                    RowButton(T.newTree[l], app.others.isEmpty ? nil : T.otherTrees[l], end: .plus, height: 54, last: true, tint: .forest) { app.go(.start) }
                }
            }
            Card { RowButton(T.privacy[l], T.privacyText[l], icon: .globe, height: 58, last: true, tint: .forest) { UIApplication.shared.open(T.privacyPage(l)) }.accessibilityIdentifier("privacy") }
            Spacer(minLength: 4)
            if app.family != nil { LinkButton(T.deleteTree[l], height: 46, color: .danger) { deleting = true } }
        }
        .onAppear { if let id = app.family?.id { history = app.store.history(id) } }
        .task { await app.shop.loadPrices() }.onDisappear { app.shop.message = nil }
        .fileImporter(isPresented: $opening, allowedContentTypes: [FileKinds.backup, .data]) { r in FileKinds.read(r, in: app) { d, _ in app.receive(d, name: "x." + FamilyFile.fileExtension) } }
        .lowSheet($deleting) { Heading(T.deleteTree[l], 26); Para(T.deleteTreeAsk[l], 16, color: .ink); BigButton(T.delete[l], .outline, color: .danger) { deleting = false; app.deleteFamily() }; LinkButton(T.cancel[l]) { deleting = false } }
        .lowSheet($earlier) {
            Heading(T.earlier[l], 26)
            ForEach(Array(history.prefix(20).enumerated()), id: \.offset) { _, f in RowButton(f.changed.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale)), Grammar.count(f.count, .name, l), height: 54) { earlier = false; app.restore(f, replacing: true) } }
        }
    }
    private func prices(_ l: Language) -> String { if let one = app.shop.onePrice, let all = app.shop.allPrice { return T.shopRowText(one, all, l) }; return T.buyOnce[l] }
    private func bought(_ l: Language) -> String? { let a = app.shop.owned; return a.isEmpty ? nil : a.count == ArtID.allCases.count ? Shop.storeText(Shop.allProduct, l)?.name : Grammar.list(a.map { T.artworkLabel(Artwork.of($0).name, l) }, l) }
    private func languages(_ l: Language) -> some View {
        HStack(spacing: 4) {
            ForEach(LanguageName.all, id: \.0) { x, name in
                Button { app.setLanguage(x) } label: { Text(name).font(.custom((x == .ar ? "IBMPlexSansArabic-" : "IBMPlexSans-") + (x == l ? "SemiBold" : "Medium"), size: 15.5, relativeTo: .body)).minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(Color.ink).frame(maxWidth: .infinity, minHeight: 46).background(x == l ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 11)).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(x == l ? .isSelected : []).accessibilityIdentifier("language-\(x.rawValue)")
            }
        }
        .padding(4).background(Color.groove, in: RoundedRectangle(cornerRadius: 14))
    }
}
