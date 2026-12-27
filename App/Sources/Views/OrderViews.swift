import AroumaCore
import PhotosUI
import SwiftUI
import UIKit

extension AppModel { func sample(_ a: ArtID) -> String { "art_\(a.rawValue)" + T.ofPicture[language] } }
/// «2 من 5»
private struct StepHeader: View { let route: Route; @Environment(AppModel.self) private var app; var body: some View { Header(app.order.step(route).map { T.step($0.number, of: $0.of, app.language) } ?? "") } }

// MARK: 11 the six artworks
struct CollectionPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language, few = (app.family?.count ?? 0) < 12
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) { Heading(T.collection[l], 34); Para((few ? T.sampleNames : T.collectionText)[l], 15.5, color: .ink); if let p = app.shop.onePrice { Para(T.eachPrice(p, l), 15.5, color: .bronze, weight: .bold) } }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 18, alignment: .top), GridItem(.flexible(), alignment: .top)], spacing: 16) {
                    ForEach(Artwork.all) { a in
                        Button { app.order.choose(a.id); app.go(.artwork(a.id)) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtPicture(job(a.id), sample: app.sample(a.id), lane: .back, showsProgress: false, label: T.artworkLabel(a.name, l)).aspectRatio(0.7, contentMode: .fit).hung()
                                Text(a.name[l]).amiri(20, bold: true).foregroundStyle(Color.ink)
                                if app.shop.owns(a.id) { HStack(spacing: 5) { IconView(.check, 14, width: 2.4); Text(T.bought[l]).plex(13.5, .bold) }.foregroundStyle(Color.forest) }
                            }
                        }
                        .buttonStyle(Pressed()).accessibilityElement(children: .ignore).accessibilityLabel(Text(T.artworkLabel(a.name, l) + (app.shop.owns(a.id) ? ". " + T.bought[l] : ""))).accessibilityAddTraits(.isButton).accessibilityIdentifier("art-\(a.id.rawValue)")
                    }
                }
            }
            .padding(.horizontal, 20).padding(.top, 15).padding(.bottom, 20)
        }
        .background(Color.page.ignoresSafeArea())
    }
    /// A tree with a few names only is shown with sample names; it would look poor.
    private func job(_ a: ArtID) -> ArtJob? { (app.family?.count ?? 0) >= 12 ? app.order.job(a) : nil }
}
struct ArtworkPage: View {
    let art: ArtID
    @Environment(AppModel.self) private var app
    @State private var large = false
    var body: some View {
        let l = app.language, a = Artwork.of(art), many = (app.family?.count ?? 0) >= 12, job = many ? app.order.job(art) : nil
        Page { Header() } content: {
            Button { large = true } label: { ArtPicture(job, sample: app.sample(art), label: T.artworkLabel(a.name, l)).frame(width: 196, height: 280).shadow(color: Color.ink.opacity(0.26), radius: 13, y: 12) }.buttonStyle(Pressed()).frame(maxWidth: .infinity).padding(.top, 12).accessibilityHint(Text(T.enlarge[l])).accessibilityIdentifier("enlarge")
            VStack(spacing: 2) { Heading(a.name[l], 32, side: .middle); Para(a.about[l], 16, color: .ink, side: .middle); if job == nil { Para(T.sampleNames[l], 14.5, color: .bronze, side: .middle).padding(.top, 4) } }
            VStack(spacing: 6) { CloseUp(job: job, fallback: "strip" + T.ofPicture[l]).frame(height: 150).clipShape(RoundedRectangle(cornerRadius: 16)); Para(T.closeUp[l], 14.5, color: .ink, side: .middle) }
        } foot: {
            VStack(spacing: 10) {
                if app.shop.owns(art) { HStack(spacing: 8) { IconView(.check, 18, width: 2.4); Text(T.bought[l]).plex(16, .bold) }.foregroundStyle(Color.forest).frame(maxWidth: .infinity) } else if let p = app.shop.price(art) { Beside(alignment: .firstTextBaseline) { Text(Shop.promise[l]).plex(15).foregroundStyle(Color.ink); Spacer(minLength: 4); Text(p).plex(23, .bold).foregroundStyle(Color.ink) } }
                BigButton(T.chooseArtwork[l]) { app.order.choose(art); if (app.family?.count ?? 0) < 2 { app.alert = .message(T.needNames[l]) } else { app.go(app.order.next(after: .artwork(art))) } }.accessibilityIdentifier("choose-art")
            }
        }
        .fullScreenCover(isPresented: $large) { if let job { FullPicture(job: job, title: T.artworkLabel(a.name, l)) } else { FullSample(name: app.sample(art), title: T.artworkLabel(a.name, l)) } }
    }
}
/// One name from near by, cut out of the family's own sheet.
private struct CloseUp: View {
    let job: ArtJob?, fallback: String
    @Environment(AppModel.self) private var app
    @State private var image: UIImage?
    var body: some View {
        GeometryReader { g in
            Group { if let image { Image(uiImage: image).resizable() } else { Image(fallback).resizable() } }.scaledToFill().frame(width: g.size.width, height: g.size.height).clipped().accessibilityHidden(true)
                .task(id: job.map { $0.key + app.shop.look($0.art, app.language).tag }) {
                    guard let job, let s = try? await app.studio.sheet(job) else { return }
                    guard let (p, w, h) = s.piece(tall: g.size.height / max(g.size.width, 1)) else { return }
                    let r = try? await app.studio.region(job, x: min(max(p.x - w / 2, 0), s.width - w), y: min(max(p.y - h / 2, 0), s.height - h), width: w, height: h, scale: 12, look: app.shop.look(job.art, app.language))
                    if let c = r?.cgImage, !Task.isCancelled { image = UIImage(cgImage: c) }
                }
        }
    }
}

// MARK: 12 daughters (asked in the Arabic app only)
struct DaughtersPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        // asked before a file of a bought artwork: one answer, then back to the files
        let l = app.language, now = app.family?.daughters, alone = app.path.count <= 1
        Page(spacing: 11) { if alone { Header() } else { StepHeader(route: .daughters) } } content: {
            Heading(T.daughtersTitle[l], 29); Para(T.daughtersText[l], 16, color: .ink)
            VStack(spacing: 10) { option(.names, "sp_all", now, l); option(.count, "sp_count", now, l); option(.hidden, "sp_sons", now, l) }
            LeftOff()
            Card(pad: 12, ground: .calm) { Text(T.twoCopies[l]).plex(16.5, .bold).foregroundStyle(Color.ink); Para(T.twoCopiesText[l], 14.5, color: Color(hex: 0x2F3B34)) }
            Para(T.daughtersKept[l], 14.5, color: .ink, weight: .bold)
        } foot: {
            BigButton((alone ? T.done : T.next)[l], enabled: now != nil) { if alone { app.back() } else { app.go(app.order.next(after: .daughters)) } }.accessibilityIdentifier("next")
        }
    }
    private func option(_ d: DaughterChoice, _ picture: String, _ now: DaughterChoice?, _ l: Language) -> some View {
        let on = now == d
        return Button { app.edit { $0.setDaughters(d) } } label: {
            HStack(spacing: 14) { Radio(on: on, size: 24); Text(d.title[l]).plex(16.5, .bold, loose: true).foregroundStyle(Color.ink).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); Image(picture).resizable().scaledToFill().frame(width: 147).frame(minHeight: 108).clipped() }
                .padding(.leading, 16).frame(minHeight: 108).background(Color.surface).clipShape(RoundedRectangle(cornerRadius: 18)).overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(on ? Color.forest : Color.line, lineWidth: 2) }.contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .ignore).accessibilityLabel(Text(d.title[l])).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton).accessibilityIdentifier("daughters-\(d.rawValue)")
    }
}

/// Whoever is left off the sheet is named before it is printed.
private struct LeftOff: View {
    @Environment(AppModel.self) private var app
    var body: some View { let l = app.language, n = app.family.map { DaughterRule.leftOff($0, app: l) } ?? []; if !n.isEmpty { Para(T.childrenOfDaughters(n.map(\.name), l), 15, color: .ink).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Color.question, in: RoundedRectangle(cornerRadius: 14)) } }
}

// MARK: 13 the words
struct PhrasePage: View {
    @Environment(AppModel.self) private var app
    @State private var first = ""
    @State private var second = ""
    /// The family these lines were typed for.
    @State private var owner: UUID?
    @Environment(\.scenePhase) private var phase
    @ScaledMetric(relativeTo: .body) private var verseWidth: CGFloat = 276
    var body: some View {
        let l = app.language, p = app.family?.phrase ?? .standard
        Page(spacing: l == .ar ? 14 : 11) { StepHeader(route: .phrase) } content: {
            Heading(T.phraseTitle[l], l == .ar ? 30 : 28)
            WordsPicture(verse: p.kind == .verse, empty: p.kind == .poem && Letters.clean(first + second).isEmpty)
            Flow { ForEach(PhraseKind.allCases, id: \.self) { k in Chip(k.title[l], on: p.kind == k, pad: l == .ar ? 15 : 12) { choose(k) }.accessibilityIdentifier("phrase-\(k.rawValue)") } }.accessibilityElement(children: .contain).accessibilityLabel(Text(T.phraseKind[l]))
            let texts = Phrase.choices(p.kind)
            if !texts.isEmpty { Card(pad: 4) { ForEach(texts) { t in text(t, on: p.text?.id == t.id, last: t.id == texts.last?.id, l) } } }
            if p.kind == .poem {
                Field(T.ownFirst[l], $first, sample: T.ownFirstHint[l]).accessibilityIdentifier("own-first"); Field(T.ownSecond[l], $second).accessibilityIdentifier("own-second")
            }
            switch p.kind {
            case .dua: Para(T.phraseVerseNote[l], 14.5, color: .ink)
            case .hadith: Para(T.phraseHadithNote[l], 14.5, color: .ink)
            case .verse: Para(T.phraseVerseNote2[l], 14.5, color: .ink)
            case .none: Para(T.phraseNone[l], 16, color: .ink)
            case .poem: EmptyView()
            }
        } foot: {
            BigButton(T.next[l]) { keepPoem(); app.go(app.order.next(after: .phrase)) }.accessibilityIdentifier("next")
        }
        .onAppear { owner = app.family?.id; if p.kind == .poem { first = p.first; second = p.second } }
        // the artwork is drawn anew when the fingers rest, not with every letter
        .task(id: first + "\n" + second) { try? await Task.sleep(nanoseconds: 700_000_000); if !Task.isCancelled { keepPoem() } }
        .onDisappear { keepPoem() }.onChange(of: phase) { _, _ in keepPoem() }
    }
    private func choose(_ k: PhraseKind) { app.order.write(k == .poem ? Phrase(kind: .poem, first: first, second: second) : Phrase(kind: k, id: Phrase.choices(k).first?.id)) }
    private func keepPoem() { guard let p = app.family?.phrase, p.kind == .poem, app.family?.id == owner else { return }; let n = Phrase(kind: .poem, first: first, second: second); if n != p { app.order.write(n) } }
    private func text(_ t: PhraseText, on: Bool, last: Bool, _ l: Language) -> some View {
        Button { app.order.write(Phrase(kind: t.kind, id: t.id)) } label: {
            HStack(spacing: 12) {
                Radio(on: on, size: 22)
                VStack(alignment: .leading, spacing: 3) {
                    // a verse keeps the letters of the Mushaf: drawn like on the artwork, because iOS puts some of its signs in the wrong place (scripts/verses.py)
                    if t.kind == .verse { Image("verse_" + t.id).resizable().scaledToFit().foregroundStyle(Color.ink).frame(maxWidth: verseWidth).frame(maxWidth: .infinity, alignment: l == .ar ? .leading : .trailing).padding(.vertical, 2).accessibilityLabel(Text(t.arabic)) } else { Text(t.arabic).font(.custom("Amiri-Regular", size: 19.5, relativeTo: .body)).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft) }
                    if l == .ar, !t.source.isEmpty { Text(t.source).plex(14).foregroundStyle(Color.muted) }
                    if l != .ar { Text(t.meaning[l]).plex(14).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                }
            }
            .padding(.vertical, 8).frame(minHeight: 62).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).overlay(alignment: .bottom) { if !last { Rule() } }.accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The piece of the family's own artwork on which the chosen words stand.
private struct WordsPicture: View {
    let verse: Bool, empty: Bool
    @Environment(AppModel.self) private var app
    @State private var image: UIImage?
    @State private var shown = ""
    @State private var failed = false
    var body: some View {
        let l = app.language, job = app.order.previewJob, id = job.map { $0.key + app.shop.wordsLook($0.art, l).tag } ?? ""
        ZStack {
            Color.paper
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            if failed { note(app.order.sorry(l)) } else if shown != id { HStack(spacing: 10) { ProgressView().tint(Color.forest); if image == nil { Text(T.drawingArt[l]).plex(14, .bold).foregroundStyle(Color.ink) } }.padding(.horizontal, 14).padding(.vertical, 8).background(Color.surface.opacity(0.92), in: Capsule()) } else if empty { note(T.ownHere[l]) }
        }
        .aspectRatio(OrderModel.wordsShape, contentMode: .fit).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.softBorder, lineWidth: 1) }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(T.phrasePreview[l])).accessibilityAddTraits(.isImage)
        .task(id: id) {
            failed = false; guard let job else { return }
            do {
                let s = try await app.studio.sheet(job), r = OrderModel.words(job.art, verse: verse, sheet: s.width, s.height)
                let p = try await app.studio.region(job, x: r.x, y: r.y, width: r.width, height: r.height, scale: 1100 / r.width, look: app.shop.wordsLook(job.art, app.language))
                if !Task.isCancelled, let c = p.cgImage { image = UIImage(cgImage: c); shown = id }
            } catch { if !Task.isCancelled { await app.order.measure(); failed = true } }
        }
    }
    private func note(_ t: String) -> some View { Text(t).plex(14, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 7).background(Color.surface.opacity(0.92), in: Capsule()) }
}

// MARK: 14 ornaments
struct OrnamentsPage: View {
    @Environment(AppModel.self) private var app
    @State private var large = false
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let l = app.language, a = Artwork.of(app.order.art), off = app.family?.artworks[a.id]?.off ?? [], on = Set(a.ornaments.map(\.id)).subtracting(off), job = app.order.previewJob
        Page(spacing: 9, side: 18) { StepHeader(route: .ornaments) } content: {
            VStack(spacing: 0) { Heading(T.ornamentsTitle[l], 27, side: .middle); Para(T.ornamentsText[l], 15, color: .ink, side: .middle) }
            Button { large = true } label: { ArtPicture(job, sample: nil, label: T.preview[l]).frame(width: 214, height: 306).shadow(color: Color.ink.opacity(0.24), radius: 12, y: 10) }.buttonStyle(Pressed()).frame(maxWidth: .infinity).accessibilityHint(Text(T.enlarge[l]))
            Segments(a.presets.map { ($0.id, $0.title[l]) }, Binding(get: { a.presets.first { $0.on == on }?.id ?? "" }, set: { id in if let p = a.presets.first(where: { $0.id == id }) { app.edit { $0.setPreset(p, of: a.id) } } }), label: T.quickChoice[l], size: 14.5, light: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: type.isAccessibilitySize ? 1 : 2), spacing: 6) {
                ForEach(a.ornaments) { o in
                    SwitchRow(o.title[l], Binding(get: { on.contains(o.id) }, set: { v in app.edit { $0.setOrnament(o.id, of: a.id, on: v) } }), size: 14.5, knob: 40, height: 46).padding(.horizontal, 12).background(Color.surface, in: RoundedRectangle(cornerRadius: 12)).accessibilityIdentifier("ornament-\(o.id)")
                }
            }
        } foot: {
            BigButton(T.tryOnWall[l]) { app.go(app.order.next(after: .ornaments)) }.accessibilityIdentifier("next")
        }
        .fullScreenCover(isPresented: $large) { if let job { FullPicture(job: job, title: T.artworkLabel(a.name, l)) } }
    }
}

// MARK: 15 on the wall
struct WallPage: View {
    @Environment(AppModel.self) private var app
    @State private var shelf: CGFloat = 330
    @State private var own: WallPhoto?
    /// Metres between the camera and the wall: with them the artwork gets its true size on the photo.
    @State private var distance = 2.5
    @State private var asking = false
    @State private var camera = false
    @State private var item: PhotosPickerItem?
    private static let sizes: [Paper] = [.a4, .salon, .majlis, .large, .wall]
    var body: some View {
        let l = app.language, o = app.order, list = WallPage.sizes.map { OrderModel.sized($0, o.art) }, now = list.first { $0.id == o.paper.id } ?? list[0], job = o.job(paper: now)
        GeometryReader { g in
            ZStack(alignment: .top) {
                Color.page.ignoresSafeArea()
                Group { if let own { OwnWall(photo: own, job: job, paper: now, distance: distance) } else { RoomPicture(job: job, room: OrderModel.room(o.art, now)) } }
                    .frame(width: g.size.width, height: max(g.size.height + g.safeAreaInsets.top - shelf + 26, 260)).clipped().ignoresSafeArea(edges: .top)
                VStack(spacing: 0) {
                    HStack {
                        Button { app.back() } label: { IconView(.back, 24).foregroundStyle(Color.ink).frame(width: 48, height: 48).background(Color.surface, in: Circle()).lifted() }.buttonStyle(Pressed()).accessibilityLabel(Text(T.back[l])).accessibilityIdentifier("back")
                        Spacer(); if let s = o.step(.wall) { Text(T.step(s.number, of: s.of, l)).plex(16, .bold).foregroundStyle(Color.ink).padding(.horizontal, 16).frame(minHeight: 36).background(Color.surface, in: Capsule()).lifted() }      // aside, so that nothing covers the artwork, on a small phone either
                    }
                    .padding(.horizontal, 12).padding(.top, 6)
                    Spacer(minLength: 0)
                    Shelf(ground: .page) { Fitting {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) { Heading(T.tryOnWall[l], 28); Para((own != nil ? T.dragHint : now.id == "a4" ? T.deskText : T.wallText)[l], 15.5, color: .ink) }
                            ScrollViewReader { r in ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 7) { ForEach(list) { p in size(p, on: p.id == now.id, l).id(p.id) } } }.onAppear { r.scrollTo(now.id, anchor: .center) } }.accessibilityElement(children: .contain).accessibilityLabel(Text(T.size[l]))
                            if own != nil { howFar(l) } else if let c = o.check(for: now) { Para(c.advice(now, l), 15, color: .ink) }
                            VStack(spacing: 8) {
                                BigButton(T.chooseSize(now.measure(l), l)) { o.setPaper(now); app.go(o.next(after: .wall)) }.accessibilityIdentifier("next")
                                BigButton((own == nil ? T.photoWall : T.backToRoom)[l], .outline, icon: own == nil ? .cam : nil, size: 16, height: 50) { if own == nil { asking = true } else { own = nil } }
                            }
                        }
                        .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 8)
                    } }
                    .layoutPriority(1).background { GeometryReader { s in Color.clear.onAppear { shelf = s.size.height }.onChange(of: s.size.height) { _, h in if abs(h - shelf) > 0.5 { shelf = h } } } }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar).task(id: (o.previewJob?.layoutKey ?? "") + now.id) { await o.measure() }
        #if DEBUG
        .onAppear { if let n = TestStart.photo, own == nil, let u = Rooms.file(n, "jpg"), let i = UIImage(contentsOfFile: u.path) { own = WallPhoto(image: i, lens: nil) } }
        #endif
        .lowSheet($asking) {
            Heading(T.photoWall[l], 27)
            if Camera.isThere, Camera.isRefused {
                // asked once and refused: the phone does not ask again, so the way to its settings is shown
                Para(T.cameraNoAccess[l], 16, color: .ink); BigButton(T.phoneSettings[l]) { Share.openSettings() }; Para(T.orChoosePhoto[l], 15, color: .ink)
            } else if Camera.isThere { BigButton(T.takePhoto[l], icon: .cam) { asking = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { camera = true } } }
            PhotosPicker(selection: $item, matching: .images) { Text(T.choosePhoto[l]).plex(17, .bold).foregroundStyle(Color.forest).frame(maxWidth: .infinity, minHeight: 54).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.forest, lineWidth: 1.5) } }
        }
        .fullScreenCover(isPresented: $camera) { Camera { i, lens in camera = false; if let i { own = WallPhoto(image: i, lens: lens) } }.ignoresSafeArea() }
        .onChange(of: item) { _, i in guard let i else { return }; Task {
            // a photo of 48 million pixels would fill 200 MB; it is made smaller while it is read
            let file = try? app.temporary("wall"), d = try? await i.loadTransferable(type: Data.self)
            let p = await Task.detached(priority: .userInitiated) { () -> WallPhoto? in
                guard let file, let d, (try? d.write(to: file)) != nil else { return nil }
                defer { try? FileManager.default.removeItem(at: file) }
                return Raster(file: file, longest: 2600)?.cgImage.map { WallPhoto(image: UIImage(cgImage: $0), lens: Raster.lens(file: file)) }
            }.value
            if let p { own = p } else { app.alert = .message(FileProblem.damaged.text(app.language)) }
            asking = false; item = nil
        } }
    }
    private func howFar(_ l: Language) -> some View {
        HStack(spacing: 8) {
            Text(T.howFar[l]).plex(15, .bold).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            step("−", T.nearer[l], -0.5); Text(T.metres(distance, l)).plex(16, .bold).foregroundStyle(Color.ink).frame(minWidth: 52); step("+", T.farther[l], 0.5)
        }
    }
    private func step(_ sign: String, _ label: String, _ by: Double) -> some View {
        let next = distance + by, can = WallPhoto.distances.contains(next)
        return Button { distance = next } label: { Text(sign).plex(22, .bold).foregroundStyle(can ? Color.forest : Color.muted).frame(width: 46, height: 46).background(Color.surface, in: Circle()).overlay { Circle().strokeBorder(Color.softBorder, lineWidth: 1.5) } }.buttonStyle(Pressed()).disabled(!can).accessibilityLabel(Text(label)).accessibilityIdentifier(by < 0 ? "nearer" : "farther")
    }
    private func size(_ p: Paper, on: Bool, _ l: Language) -> some View {
        Button { app.order.setPaper(p) } label: { VStack(spacing: 1) { Text(p.title).plex(14.5, .bold).environment(\.layoutDirection, .leftToRight); Text(p.place[l]).plex(13) }.lineLimit(1).foregroundStyle(on ? Color.light : Color.ink).padding(.horizontal, 9).frame(minWidth: 72, minHeight: 58).background(on ? Color.forest : Color.surface, in: RoundedRectangle(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(on ? Color.forest : Color.softBorder, lineWidth: 1.5) } }
            .buttonStyle(Pressed()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("size-\(p.id)")
    }
}
/// The family's own sheet in one of the approved rooms, in the light of that room; an empty frame hangs there until it is drawn.
private struct RoomPicture: View {
    let job: ArtJob?, room: String
    @Environment(AppModel.self) private var app
    @State private var image: UIImage?
    @State private var shown = ""
    @State private var failed = false
    var body: some View {
        ZStack {
            if let image { Image(uiImage: image).resizable().scaledToFill() } else if let u = Rooms.file(room, "jpg"), let i = UIImage(contentsOfFile: u.path) { Image(uiImage: i).resizable().scaledToFill() }
            if failed { Text(app.order.sorry(app.language)).plex(14, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center).padding(12).background(Color.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 12)).padding(8) } else if shown != id { HStack(spacing: 10) { ProgressView().tint(Color.forest); Text(T.drawingArt[app.language]).plex(14, .bold).foregroundStyle(Color.ink) }.padding(.horizontal, 16).padding(.vertical, 10).background(Color.surface.opacity(0.94), in: Capsule()) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(T.wallPicture[app.language])).accessibilityAddTraits(.isImage)
        .task(id: id) {
            failed = false; var art: Raster?; if let job { art = try? await app.studio.whole(job, width: 1100, look: app.shop.look(job.art, app.language)) }
            let name = room, i = await Task.detached(priority: .userInitiated) { [art] in art.flatMap { Rooms.hang($0, name) } }.value
            if Task.isCancelled { return }
            if let i { image = i; shown = id } else { failed = true }
        }
    }
    private var id: String { (job.map { $0.key + app.shop.look($0.art, app.language).tag } ?? "") + room }
}
enum Rooms {
    static func file(_ n: String, _ e: String) -> URL? { Bundle.main.url(forResource: n, withExtension: e, subdirectory: "Rooms") }
    static func hang(_ art: Raster, _ name: String) -> UIImage? {
        guard let list = file("rooms", "json").flatMap({ try? Data(contentsOf: $0) }).flatMap({ try? Room.all($0) }), let r = list[name], let p = file(name, "jpg").flatMap({ Raster(file: $0) }), let l = file(name + "_light", "png").flatMap({ Raster(file: $0) }) else { return nil }
        return r.hang(art, in: p, light: l).cgImage.map { UIImage(cgImage: $0) }
    }
}
/// A photo of the user's wall. `lens`: focal length of the camera as on 35 mm film.
struct WallPhoto { let image: UIImage, lens: Double?; static let distances = 1.0...10.0 }
/// The user's own wall: the artwork hangs there in the size that is chosen below, with its measures on two edges. It is moved with a finger; only the size and the distance make it larger or smaller.
private struct OwnWall: View {
    let photo: WallPhoto, job: ArtJob?, paper: Paper, distance: Double
    @Environment(AppModel.self) private var app
    @State private var place = CGSize.zero
    @GestureState private var move = CGSize.zero
    var body: some View {
        GeometryReader { g in
            let k = TrueSize.pointsPerMetre(photo: photo.image.size.width, photo.image.size.height, view: g.size.width, g.size.height, metres: distance, lens: photo.lens), w = max(paper.width / 1000 * k, 12), h = w * paper.height / paper.width
            ZStack {
                Image(uiImage: photo.image).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped().accessibilityHidden(true)
                ArtPicture(job, sample: nil, longest: 1400, label: T.preview[app.language]).frame(width: w, height: h).padding(max(w * 0.022, 1)).background(Color.wood).shadow(color: .black.opacity(0.45), radius: 10, y: 8)
                    .overlay(alignment: .top) { measure(paper.width).offset(y: -11) }
                    .overlay(alignment: .leading) { measure(paper.height).rotationEffect(.degrees(-90)).frame(width: 22).offset(x: -11) }
                    .offset(x: place.width + move.width, y: place.height + move.height)
                    .gesture(DragGesture().updating($move) { v, s, _ in s = v.translation }.onEnded { v in place.width += v.translation.width; place.height += v.translation.height })
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
    private func measure(_ mm: Double) -> some View { Text(T.centimetres(mm, app.language)).plex(12.5, .bold).foregroundStyle(Color.ink).padding(.horizontal, 8).frame(height: 22).background(Color.surface, in: Capsule()).fixedSize() }
}

// MARK: 16 the last look
struct CheckPage: View {
    @Environment(AppModel.self) private var app
    @State private var piece: UIImage?
    @State private var name = ""
    @State private var failed = false
    var body: some View {
        let l = app.language, o = app.order, p = o.paper, job = o.job(paper: p), f = app.present, open = SpellingItem.open(in: f)
        Page(spacing: 10) { StepHeader(route: .check) } content: {
            Heading(T.checkTitle[l], 30)
            GeometryReader { g in
                ZStack { Color.paper; if let piece { Image(uiImage: piece).resizable() } else if failed { Text(o.sorry(l)).plex(14, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center).padding(20) } else { ProgressView().tint(Color.forest) } }.accessibilityElement(children: .ignore).accessibilityLabel(Text(name.isEmpty ? T.checkPicture[l] : T.aroundName(name, l))).accessibilityAddTraits(.isImage)
                    .task(id: (job.map { $0.key + app.shop.look($0.art, app.language).tag } ?? "") + p.id) { await cut(job, p, g.size, f) }
            }
            .frame(height: 262).padding(.horizontal, -22)
            VStack(alignment: .leading, spacing: 6) {
                Para(T.realSize(p.measure(l), l), 15, color: .ink)
                if let c = o.check(for: p) { CheckLine(c.line(p, l)) }
                CheckLine((DaughterRule.hasTwoCopies(f, app: l) ? T.allInPlaceMajlis : T.allInPlace)[l])
                LeftOff(); Waiting(count: f.waitingNames)
                VStack(spacing: 0) {
                    if !open.isEmpty { RowButton(T.spellFirst[l], Grammar.count(open.count, .name, l), icon: .pen, height: 60) { app.go(.script) } }
                    RowButton(T.checkNames[l], T.checkNamesText[l], icon: .list, height: 60) { app.go(.names(nil)) }.accessibilityIdentifier("check-names")
                    RowButton(T.checkElders[l], T.checkEldersText[l], icon: .chat, height: 60, last: true) { elders(job, f, l) }
                }
            }
        } foot: {
            BigButton(T.checkedGoOn[l], enabled: !o.cannotBeMade || app.shop.owns(o.art)) { if app.shop.owns(o.art) { app.files.art = o.art; app.home(.files) } else { app.go(.buy) } }.accessibilityIdentifier("next")
        }
        .task(id: o.previewJob?.layoutKey) { await o.measure() }
    }
    /// The piece around the smallest name, as large on the glass as it will be on paper.
    private func cut(_ job: ArtJob?, _ p: Paper, _ size: CGSize, _ f: Family) async {
        guard size.width > 0 else { return }
        failed = false; guard let job else { failed = true; return }
        await app.order.measure(); guard let s = try? await app.studio.sheet(job) else { failed = !Task.isCancelled; return }
        let spot = app.order.closest(in: s) ?? s.spots.first, page = PrintPage(p), scale = Double(UIScreen.main.scale), k = page.picture(sheet: s.width, s.height).width / s.width
        let w = TrueSize.window(width: size.width, height: size.height, pointsPerMM: TrueSize.pointsPerMM(screenScale: scale), paperScale: k, around: spot.map { ($0.x, $0.y) } ?? (s.width / 2, s.height / 2), sheet: s.width, s.height)
        let r = try? await app.studio.region(job, x: w.x, y: w.y, width: w.width, height: w.height, scale: size.width * scale / w.width, look: app.shop.look(job.art, app.language))
        if Task.isCancelled { return }
        failed = r == nil
        if let c = r?.cgImage { piece = UIImage(cgImage: c); name = spot.flatMap(job.person).flatMap { f[$0]?.name } ?? "" }
    }
    private func elders(_ job: ArtJob?, _ f: Family, _ l: Language) {
        Task { @MainActor in
            var items: [Any] = [NameList.message(f, l)]
            if let job, let u = try? await app.studio.picture(job, longest: 1400, look: .marked(T.watermark[l], strength: 1)) { items.append(u) }
            Share.show(items)
        }
    }
}

// MARK: 17 buying
struct BuyPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language, o = app.order, a = Artwork.of(o.art), shop = app.shop, f = app.present, pale = Color(hex: 0xE9E6DA)
        Page(ground: .forest, spacing: 13, side: 24, bottom: 6) { EmptyView() } content: {
            ZStack(alignment: .topLeading) {
                Color(hex: 0x0B1D16)
                ArtPicture(o.previewJob, sample: app.sample(a.id), label: T.artworkLabel(a.name, l)).frame(width: 162, height: 231).padding(7).background(Color.wood).shadow(color: .black.opacity(0.6), radius: 17, y: 18).padding(.bottom, 10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                IconButton(.back, T.back[l], size: 24, color: .light) { app.back() }.accessibilityIdentifier("back").padding(.leading, 12).padding(.top, 52)
            }
            .frame(height: 316).padding(.horizontal, -24)
            VStack(spacing: 2) { Heading(T.buyTitle[l], 31, color: .gold, side: .middle); Para([a.name[l], f.title, Grammar.count(f.count, .name, l)].filter { !$0.isEmpty }.joined(separator: " · "), 15.5, color: pale, side: .middle) }.padding(.top, 4)
            VStack(alignment: .leading, spacing: 7) { promise(T.buySizes[l]); promise((app.order.steps.first == .daughters ? T.buyCopies : T.buyPictures)[l]); promise(T.buyLater[l]) }
        } foot: {
            VStack(spacing: 8) {
                Para(Shop.digitalOnly[l], 14.5, color: .light, weight: .medium).padding(.horizontal, 16).padding(.vertical, 11).background(Color(hex: 0x1B4636), in: RoundedRectangle(cornerRadius: 14))
                if let m = shop.message { Para(m[l], 15, color: .gold, weight: .bold, side: .middle) }
                if shop.owns(a.id) { BigButton(T.buyToFiles[l], .gold) { done(a.id) }.accessibilityIdentifier("open-files") } else {
                    Beside(alignment: .firstTextBaseline) { Text(T.buyOnce[l]).plex(14.5).foregroundStyle(Color(hex: 0xD5DDD6)); Spacer(minLength: 4); Text(shop.price(a.id) ?? "").plex(26, .bold).foregroundStyle(Color.light) }
                    if shop.lacksPrice(a.id) { Para(T.pricesMissing[l], 14.5, color: .gold, side: .middle); BigButton(T.retry[l], .gold) { Task { await shop.loadPrices() } } } else {
                        BigButton(T.buyButton[l], .gold, enabled: shop.price(a.id) != nil, busy: shop.buying == Shop.product(a.id)) { Task { if await shop.buy(Shop.product(a.id)) { done(a.id) } } }.waiting(shop, Shop.product(a.id)).accessibilityIdentifier("buy")
                    }
                    Beside {
                        if let p = shop.allPrice { Button { Task { if await shop.buy(Shop.allProduct) { done(a.id) } } } label: { HStack(spacing: 8) { if shop.buying == Shop.allProduct { ProgressView().tint(Color.gold) }; Text(T.allSix(p, l)).plex(14.5).underline().foregroundStyle(pale).multilineTextAlignment(.leading) }.frame(minHeight: 44) }.waiting(shop, Shop.allProduct).accessibilityIdentifier("buy-all") }
                        Spacer(minLength: 4)
                        Button { Task { await shop.restore() } } label: { Text(T.restoreShort[l]).plex(14.5).foregroundStyle(Color(hex: 0xC9D2CA)).frame(minHeight: 44) }.disabled(shop.busy).accessibilityIdentifier("restore")
                    }
                }
            }
        }
        .ignoresSafeArea(edges: .top).background(Color.forest.ignoresSafeArea()).task { await shop.loadPrices() }.onDisappear { shop.message = nil }
    }
    private func promise(_ t: String) -> some View { HStack(alignment: .top, spacing: 12) { IconView(.check, 19, width: 2.2).foregroundStyle(Color.gold).padding(.top, 2); Text(t).plex(15.5).foregroundStyle(Color.light).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }.accessibilityElement(children: .combine) }
    private func done(_ a: ArtID) { app.files.art = a; app.home(.files) }
}
