import AroumaCore
import SwiftUI
import UIKit

// MARK: 6 the tree
struct TreePage: View {
    @Environment(AppModel.self) private var app
    @State private var shelf: CGFloat = 220
    @State private var older = false
    /// The small menu below the family's name.
    @State private var menu = false
    @State private var barHeight: CGFloat = 58
    var body: some View {
        let l = app.language, m = app.tree, f = app.present
        ZStack(alignment: .top) {
            Color(hex: 0xF0E6CF).ignoresSafeArea()
            if let s = m.shown {
                TreeMap(shown: s, studio: app.studio, selected: m.selected, leaf: m.selected.map { NameShape.isLeaf($0, in: f) } ?? false, bottom: shelf, label: T.treePicture[l]) { id in withAnimation(.easeOut(duration: 0.2)) { m.selected = id } }.ignoresSafeArea()
            } else {
                VStack(spacing: 14) {
                    if m.failed { Text(T.drawFailed[l]).plex(16, .bold); BigButton(T.retry[l], .outline) { m.retry() }.frame(width: 220) } else { ProgressView(value: min(m.progress ?? 0, 1)).tint(Color.forest).frame(width: 180); Text(T.drawing[l]).plex(15, .bold) }
                }
                .foregroundStyle(Color.ink).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, shelf)
            }
            VStack(spacing: 8) {
                bar(f, l).background { GeometryReader { g in Color.clear.onAppear { barHeight = g.size.height }.onChange(of: g.size.height) { _, h in barHeight = h } } }
                if m.shown != nil, m.progress != nil { HStack(spacing: 8) { ProgressView().controlSize(.small); Text(T.drawing[l]).plex(13.5, .bold) }.foregroundStyle(Color.ink).padding(.horizontal, 14).frame(minHeight: 34).background(Color.surface, in: Capsule()).lifted() }
                // the picture still shows the state before the last change
                if m.shown != nil, m.failed { Button { m.retry() } label: { Text(T.drawFailed[l] + " " + T.retry[l]).plex(13.5, .bold).multilineTextAlignment(.center).foregroundStyle(Color.ink).padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 44).background(Color.surface, in: RoundedRectangle(cornerRadius: 17)).lifted() }.buttonStyle(Pressed()) }
                Spacer(minLength: 0)
                Shelf { Fitting { card(f, l).padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 8) } }.layoutPriority(1).background { GeometryReader { g in Color.clear.onAppear { shelf = g.size.height }.onChange(of: g.size.height) { _, h in if abs(h - shelf) > 0.5 { shelf = h } } } }
            }
        }
        .overlay(alignment: .top) {
            if menu {
                ZStack(alignment: .topLeading) {
                    Button { close() } label: { Color.black.opacity(0.22).ignoresSafeArea().contentShape(Rectangle()) }.buttonStyle(.plain).ignoresSafeArea().accessibilityLabel(Text(T.close[l])).accessibilityIdentifier("menu-close")
                    FamilyMenu(close: close).padding(.top, barHeight + 8).padding(.horizontal, 14)
                }
                .transition(.opacity).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
            }
        }
        #if DEBUG
        .onAppear { if TestStart.menu { menu = true } }
        #endif
        .lowSheet($older) { OlderSheet { older = false } }
        .onAppear { m.refresh() }.onChange(of: app.edition) { m.refresh() }.onChange(of: app.shop.purchased) { m.refresh() }
    }
    private func close() { withAnimation(.easeOut(duration: 0.15)) { menu = false } }
    private func bar(_ f: Family, _ l: Language) -> some View {
        HStack(spacing: 8) {
            Button { withAnimation(.easeOut(duration: 0.15)) { menu.toggle() } } label: {
                VStack(alignment: .leading, spacing: 0) { HStack(spacing: 6) { Text(T.treeOf(f.title.isEmpty ? f.founder : f.title, l)).plex(16, .bold).lineLimit(1); IconView(.down, 14, width: 2.4) }.foregroundStyle(Color.ink); Text(NameList.headline(f, l)).plex(13.5).lineLimit(1).foregroundStyle(Color.muted) }
                    .minimumScaleFactor(0.7).padding(.horizontal, 14).padding(.vertical, 5).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).background(Color.surface, in: RoundedRectangle(cornerRadius: 16)).lifted()
            }
            .buttonStyle(Pressed()).accessibilityHint(Text(T.familyMenu[l])).accessibilityIdentifier("family-menu")
            square(.list, T.nameList[l], .surface, .forest, 2) { app.go(.names(nil)) }.accessibilityIdentifier("names")
            square(.search, T.searchLabel[l], .forest, .light, 1.7) { app.go(.search(.browse)) }.accessibilityIdentifier("search")
            square(.gear, T.settings[l], .surface, .forest, 1.7) { app.go(.settings) }.accessibilityIdentifier("settings")
        }
        .padding(.horizontal, 14).padding(.top, 8).dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
    private func square(_ i: Icon, _ t: String, _ ground: Color, _ c: Color, _ w: CGFloat, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { IconView(i, 23, width: w).foregroundStyle(c).frame(width: 50, height: 50).background(ground, in: RoundedRectangle(cornerRadius: 16)).lifted() }.buttonStyle(Pressed()).accessibilityLabel(Text(t))
    }
    @ViewBuilder private func card(_ f: Family, _ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if app.tree.selected == nil { Waiting(count: f.waitingNames) }
            if let id = app.tree.selected, let p = f[id] { PersonCard(person: p, family: f) { older = true } } else if f.count == 1 {
                Heading(Lineage.childrenHeading(of: f.rootID!, in: f, l), 27); Para(T.eldestHint[l], 15.5, color: .ink); BigButton(T.continueNames[l]) { app.go(.addNames(f.rootID!)) }; LinkButton(T.haveList[l], icon: .sheet) { app.go(.paste(nil)) }
            } else {
                if app.asksWho {
                    VStack(alignment: .leading, spacing: 2) { Heading(T.whoAreYou[l], 27); Para(T.whoAreYouText[l], 15.5, color: .ink) }
                    VStack(spacing: 0) { BigButton(T.chooseMe[l], height: 50) { app.go(.search(.me)) }.accessibilityIdentifier("choose-me"); LinkButton(T.whoLater[l], size: 14.5, height: 42) { withAnimation { app.askWhoLater() } }.accessibilityIdentifier("who-later") }
                } else { VStack(alignment: .leading, spacing: 2) { Heading(T.tapName[l], 25); Para(app.nextFather == nil ? T.nobodyLeft[l] : T.nextStep[l], 15.5, color: .ink) } }
                // the way on is always there, whoever has chosen his name or not
                Tiles {
                    if let n = app.nextFather { ActionTile(T.continueNames[l], .plus) { app.go(.addNames(n)) }.accessibilityIdentifier("continue") }
                    ActionTile(T.branchTitle[l], .share) { app.go(.branches) }; ActionTile(T.keepCopy[l], .file) { app.keepBackup() }
                }
            }
        }
    }
}
/// Opens below the family's name: a new family, another tree of this phone, or the open one itself.
private struct FamilyMenu: View {
    let close: () -> Void
    @Environment(AppModel.self) private var app
    @State private var trees: [FamilyStore.Entry] = []
    @State private var choosing = false
    var body: some View {
        let l = app.language
        VStack(spacing: 0) {
            RowButton(T.menuNew[l], icon: .plus, height: 58) { close(); app.go(.start) }.accessibilityIdentifier("menu-new")
            RowButton(T.menuSwitch[l], trees.isEmpty ? T.menuNoOther[l] : nil, icon: .leaf, end: choosing ? .fold : .down, height: 58) { withAnimation(.easeOut(duration: 0.15)) { choosing.toggle() } }
                .disabled(trees.isEmpty).opacity(trees.isEmpty ? 0.5 : 1).accessibilityIdentifier("menu-switch")
            if choosing { list(l) }
            RowButton(T.menuEdit[l], icon: .pen, height: 58, last: true) { close(); app.go(.editTitle) }.accessibilityIdentifier("menu-edit")
        }
        .padding(.horizontal, 16).padding(.vertical, 4).frame(maxWidth: 330).background { RoundedRectangle(cornerRadius: 18).fill(Color.surface).lifted() }
        .onAppear {
            trees = app.others
            #if DEBUG
            choosing = TestStart.menu && !trees.isEmpty
            #endif
        }
    }
    /// Every other tree with its number of names; a long list is moved with the finger.
    private func list(_ l: Language) -> some View {
        let rows = VStack(spacing: 0) {
            ForEach(trees) { e in
                Button { close(); app.open(e.id); app.home() } label: {
                    HStack(spacing: 8) { Text(T.treeOf(e.title.isEmpty ? e.founder : e.title, l)).plex(16, .bold).foregroundStyle(Color.forest).multilineTextAlignment(.leading); Spacer(minLength: 4); Text(Grammar.count(e.count, .name, l)).plex(13.5).foregroundStyle(Color.muted) }
                        .padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 50).contentShape(Rectangle())
                }
                .buttonStyle(Pressed()).accessibilityElement(children: .combine).accessibilityIdentifier("menu-tree")
            }
        }
        return Group { if trees.count > 5 { ScrollView { rows }.frame(height: 270) } else { rows } }.background(Color.groove, in: RoundedRectangle(cornerRadius: 12)).padding(.vertical, 8)
    }
}
/// Names of a list that wait for an answer: seen on every page that speaks of all names.
struct Waiting: View {
    let count: Int
    @Environment(AppModel.self) private var app
    var body: some View {
        if count > 0 {
            Button { if let f = app.family { app.importing = Importing(pendingOf: f); app.go(.pending) } } label: { HStack { Text(T.pendingNames(count, app.language)).plex(15, .bold).multilineTextAlignment(.leading); Spacer(minLength: 4); IconView(.fwd, 18) }.foregroundStyle(Color.ink).padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 48).background(Color.question, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Pressed()).accessibilityIdentifier("waiting")
        }
    }
}
/// A forefather who became known later: he is put above the oldest ancestor.
struct OlderSheet: View {
    let done: () -> Void
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var late = true
    var body: some View {
        let l = app.language
        Heading(app.family.map { $0.founder.isEmpty ? T.addHisFather[l] : T.addHisFather[l] + ": " + $0.founder } ?? "", 26)
        Field(T.fatherName[l], $name, hint: T.addAncestorHint[l]); LateBox(on: $late, sex: .male, wide: true)
        BigButton(T.addName[l], enabled: !name.trimmingCharacters(in: .whitespaces).isEmpty) { let n = name, on = late; if app.edit(announce: true, { try $0.addAncestor(n, passedAway: on) }) != nil { done() } }.accessibilityIdentifier("add-father")
    }
}
/// Two or three tiles in a row, all as tall as the tallest; with very large letters one below the other, so that no word is broken.
struct Tiles<Content: View>: View {
    @ViewBuilder let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    @Environment(\.dynamicTypeSize) private var type
    var body: some View { if type.isAccessibilitySize { VStack(spacing: 8) { content } } else { HStack(spacing: 8) { content }.fixedSize(horizontal: false, vertical: true) } }
}
struct ActionTile: View {
    let title: String, icon: Icon, action: () -> Void; init(_ t: String, _ i: Icon, action: @escaping () -> Void) { title = t; icon = i; self.action = action }
    var body: some View { Button(action: action) { VStack(spacing: 5) { IconView(icon, 21); Text(title).plex(13.5, .bold).multilineTextAlignment(.center).minimumScaleFactor(0.8) }.foregroundStyle(Color.forest).padding(.horizontal, 4).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 62, maxHeight: .infinity).background(Color.action, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Pressed()) }
}
/// The card of the name that was touched.
private struct PersonCard: View {
    let person: Person, family: Family, older: () -> Void
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language, him = person.sex == .male, k = family.me.flatMap { Kinship($0, person.id, in: family) }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 6) {
                    Heading(Lineage.text(person.id, in: family, l, names: 2), 27)
                    IconButton(.close, T.closeCard[l], size: 19, color: .muted) { withAnimation(.easeOut(duration: 0.2)) { app.tree.selected = nil } }.padding(.top, -8).accessibilityIdentifier("close-card")
                }
                Beside(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        if person.id == family.me { Text(T.thisIsMeAlready[l]).plex(16.5, .bold).foregroundStyle(Color.bronze) } else if let k { Text(k.detailed(l)).plex(16.5, .bold).foregroundStyle(Color.bronze).fixedSize(horizontal: false, vertical: true) }
                        Text(TreeModel.cardLine(person.id, in: family, l)).plex(15.5).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if person.id != family.me { Button { if family.me == nil { app.go(.search(.me)) } else { app.go(.relation(person.id)) } } label: { Text((him ? T.relationTo : T.relationToHer)[l]).plex(14.5, .bold).foregroundStyle(Color.bronze).padding(.horizontal, 14).frame(minHeight: 44).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.bronze, lineWidth: 1.5) } }.buttonStyle(Pressed()).accessibilityIdentifier("relation") }
                }
            }
            Tiles {
                ActionTile(T.addKids[l], .plus) { app.go(.addNames(person.id)) }.accessibilityIdentifier("add-kids"); ActionTile((him ? T.hisPage : T.herPage)[l], .pen) { app.go(.person(person.id)) }.accessibilityIdentifier("page")
                if person.id == family.rootID { ActionTile(T.addHisFather[l], .up, action: older).accessibilityIdentifier("older") } else { ActionTile((him ? T.sendHisBranch : T.sendHerBranch)[l], .share) { app.go(.sendBranch(person.id)) }.accessibilityIdentifier("send-his-branch") }
            }
        }
    }
}

/// The shape in which a name stands on the tree.
private enum NameShape {
    /// The outline of a plate or of a leaf as the engine draws it (toranj and leaf_shape in shapes.cpp).
    static func outline(_ w: CGFloat, _ h: CGFloat, leaf: Bool) -> Path {
        let half: [CGPoint]
        if leaf {
            half = [(-0.5, 0), (-0.35, -0.2), (-0.22, -0.5), (-0.07, -0.5), (0.22, -0.5), (0.36, -0.17), (0.5, 0)].map { CGPoint(x: $0.0 * w, y: $0.1 * h) }
        } else {
            let a = w / 2, b = h / 2, wide = a > b * 1.3, m = wide ? a - b * 1.18 : b * 0.12, q = wide ? a - b : b * 0.5
            let l = [CGPoint(x: -a, y: 0), CGPoint(x: -a + b * 0.2, y: -b * 0.1), CGPoint(x: -a + b * 0.24, y: -b * 0.42), CGPoint(x: -a + b * 0.52, y: -b * 0.6), CGPoint(x: -a + b * 0.62, y: -b * 0.96), CGPoint(x: -q, y: -b), CGPoint(x: -m, y: -b)]
            // a straight piece on top, written as a curve too
            half = l + [CGPoint(x: -m, y: -b), CGPoint(x: m, y: -b)] + l.reversed().map { CGPoint(x: -$0.x, y: $0.y) }
        }
        var p = Path(); p.move(to: half[0])
        let round = half + half.dropLast().reversed().map { CGPoint(x: $0.x, y: -$0.y) }
        for i in stride(from: 1, to: round.count - 2, by: 3) { p.addCurve(to: round[i + 2], control1: round[i], control2: round[i + 1]) }
        p.closeSubpath(); return p
    }
    /// Names without children hang as leaves, except the sons of the founder: they always have a plate.
    static func isLeaf(_ id: Person.ID, in f: Family) -> Bool { f.childIDs(of: id).isEmpty && id != f.rootID && f[id]?.father != f.rootID }
}
/// The drawn tree on a surface that can be moved and enlarged. Near by, sharp pieces are laid over the whole picture.
struct TreeMap: UIViewRepresentable {
    let shown: TreeModel.Shown, studio: ArtStudio, selected: Person.ID?, leaf: Bool, bottom: CGFloat, label: String, tap: (Person.ID?) -> Void
    func makeUIView(context: Context) -> TreeSurface { TreeSurface() }
    func updateUIView(_ v: TreeSurface, context: Context) { v.tap = tap; v.accessibilityLabel = label; v.show(shown, studio, bottom: bottom); v.select(selected, leaf: leaf) }
}
final class TreeSurface: UIScrollView, UIScrollViewDelegate {
    var tap: (Person.ID?) -> Void = { _ in }
    private let sheet = UIView(), base = UIImageView(), around = (0..<4).map { _ in UIImageView() }, ring = CAShapeLayer()
    private var shown: TreeModel.Shown?, studio: ArtStudio?, below: CGFloat = 0, fitted = CGSize.zero, selected: Person.ID?, leaf = false, wantsFocus = false
    /// The user has moved or enlarged the tree himself, or a name was brought to the middle: the view is not fitted again.
    private var moved = false
    private var tiles: [Tile: UIImageView] = [:], order: [Tile] = [], loading: Task<Void, Never>?

    init() {
        super.init(frame: .zero)
        delegate = self; showsVerticalScrollIndicator = false; showsHorizontalScrollIndicator = false; contentInsetAdjustmentBehavior = .never; decelerationRate = .fast; backgroundColor = UIColor(Color(hex: 0xF0E6CF)); semanticContentAttribute = .forceLeftToRight
        isAccessibilityElement = true; accessibilityTraits = .image; accessibilityIdentifier = "tree"
        base.contentMode = .scaleToFill; around.forEach { $0.contentMode = .scaleToFill; sheet.addSubview($0) }; sheet.addSubview(base); addSubview(sheet)
        ring.fillColor = UIColor.clear.cgColor; ring.strokeColor = UIColor(Color(hex: 0xF2C14E)).cgColor; ring.lineWidth = 1.6; ring.lineJoin = .round; ring.shadowColor = UIColor(Color(hex: 0xFFC83D)).cgColor; ring.shadowOpacity = 1; ring.shadowRadius = 5; ring.shadowOffset = .zero; ring.zPosition = 10; sheet.layer.addSublayer(ring)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(touched(_:))))
    }
    required init?(coder: NSCoder) { fatalError("made in code only") }
    deinit { loading?.cancel() }

    /// One point of `sheet` is a millimetre of the artwork; the zoom of the scroll view is points per millimetre.
    func show(_ s: TreeModel.Shown, _ a: ArtStudio, bottom: CGFloat) {
        studio = a
        if abs(below - bottom) > 1 { below = bottom; if moved || selected != nil { contentInset.bottom = below + 90 } else { fitted = .zero }; setNeedsLayout() }
        guard s != shown else { return }
        let sameSize = shown.map { $0.width == s.width && $0.height == s.height } ?? false
        shown = s; loading?.cancel(); tiles.values.forEach { $0.removeFromSuperview() }; tiles = [:]; order = []
        if !sameSize { minimumZoomScale = min(minimumZoomScale, 1); zoomScale = 1; moved = false; sheet.frame = CGRect(x: 0, y: 0, width: s.width, height: s.height); base.frame = sheet.bounds; contentSize = sheet.bounds.size; fitted = .zero }
        Task { [weak self] in let i = await Shelfful.load(s.picture); if let self, self.shown == s { self.base.image = i; self.goOn(i, s); self.sharpen() } }
        drawRing(); setNeedsLayout()
    }
    /// Beyond its edges the paper goes on in the colour it has there: a few points across for each side, drawn out.
    private func goOn(_ i: UIImage?, _ s: TreeModel.Shown) {
        guard let c = i?.cgImage else { return }
        let w = c.width, h = c.height, m = max(w / 60, 4), out = 700.0, one = UIGraphicsImageRendererFormat(); one.scale = 1; one.opaque = true
        let cut = [CGRect(x: 0, y: 0, width: w, height: m), CGRect(x: 0, y: h - m, width: w, height: m), CGRect(x: 0, y: 0, width: m, height: h), CGRect(x: w - m, y: 0, width: m, height: h)]
        let to = [CGRect(x: 0, y: -out, width: s.width, height: out + 1), CGRect(x: 0, y: s.height - 1, width: s.width, height: out), CGRect(x: -out, y: 0, width: out + 1, height: s.height), CGRect(x: s.width - 1, y: 0, width: out, height: s.height)]
        for (k, v) in around.enumerated() {
            let size = k < 2 ? CGSize(width: 9, height: 1) : CGSize(width: 1, height: 9)
            v.image = c.cropping(to: cut[k]).map { p in UIGraphicsImageRenderer(size: size, format: one).image { g in g.cgContext.interpolationQuality = .high; UIImage(cgImage: p).draw(in: CGRect(origin: .zero, size: size)) } }
            v.frame = to[k]
        }
    }
    func select(_ id: Person.ID?, leaf l: Bool) { guard id != selected || l != leaf else { return }; if id != selected { wantsFocus = id != nil }; selected = id; leaf = l; drawRing(); setNeedsLayout() }
    private func drawRing() {
        guard let id = selected, let p = shown?.spot(id) else { ring.path = nil; return }
        ring.path = NameShape.outline(p.w + 2.4, p.h + 2.4, leaf: leaf).applying(CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.ang)).cgPath
    }
    private var clear: CGRect { CGRect(x: 0, y: 118, width: bounds.width, height: max(bounds.height - 118 - below, 120)) }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let s = shown, bounds.width > 0 else { return }
        if fitted != bounds.size {
            fitted = bounds.size
            // the crown fills the width; roots may lie below the card
            let z = max(bounds.width / s.width, 0.1); minimumZoomScale = z * 0.85; maximumZoomScale = 4.5
            contentInset = UIEdgeInsets(top: clear.minY + 60, left: 30, bottom: below + 90, right: 30)
            zoomScale = z; let top = (s.spots.map { $0.y - $0.h }.min() ?? 0) - 40, low = (s.spots.map { $0.y + $0.h }.max() ?? s.height) + 60
            contentOffset = CGPoint(x: 0, y: (low - top) * z < clear.height ? (top + low) / 2 * z - clear.midY : low * z - clear.maxY); sharpen()
        }
        if wantsFocus, let id = selected, let p = s.spot(id) {
            wantsFocus = false; moved = true; let z = min(max(zoomScale, 30 / max(min(p.w, p.h), 4)), 3.4)
            UIView.animate(withDuration: 0.35, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) { self.zoomScale = z; self.contentOffset = CGPoint(x: p.x * z - self.bounds.width / 2, y: p.y * z - self.clear.midY) } completion: { _ in self.sharpen() }
        }
    }
    func viewForZooming(in s: UIScrollView) -> UIView? { sheet }
    func scrollViewWillBeginDragging(_ s: UIScrollView) { moved = true }
    func scrollViewWillBeginZooming(_ s: UIScrollView, with v: UIView?) { moved = true }
    func scrollViewDidEndDecelerating(_ s: UIScrollView) { sharpen() }
    func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate d: Bool) { if !d { sharpen() } }
    func scrollViewDidEndZooming(_ s: UIScrollView, with v: UIView?, atScale z: CGFloat) { sharpen() }
    @objc private func touched(_ g: UITapGestureRecognizer) { let p = g.location(in: sheet); tap(shown?.person(at: p.x, p.y, reach: 14 / zoomScale)) }

    /// Draws the pieces that are on the screen, the middle first. Pieces of another scale stay until the new ones cover them.
    private func sharpen() {
        loading?.cancel()
        guard let s = shown, let a = studio, bounds.width > 0 else { return }
        let z = zoomScale, screen = Double(traitCollection.displayScale > 0 ? traitCollection.displayScale : 3)
        guard let k = Tile.scale(for: z * screen, base: s.base, look: s.look) else { tiles.values.forEach { $0.isHidden = true }; return }
        for (t, v) in tiles { v.isHidden = t.scale > k * 1.01; v.layer.zPosition = t.scale }
        let want = Tile.covering(x: contentOffset.x / z, y: contentOffset.y / z, width: bounds.width / z, height: bounds.height / z, scale: k, sheet: s.width, s.height).filter { tiles[$0] == nil }
        loading = Task { [weak self] in
            for t in want {
                if Task.isCancelled { return }
                guard let r = try? await a.tile(s.job, t, look: s.look), let c = await Task.detached(priority: .userInitiated, operation: { r.cgImage }).value, !Task.isCancelled, let self, self.shown == s else { return }
                self.lay(t, UIImage(cgImage: c))
            }
        }
    }
    private func lay(_ t: Tile, _ i: UIImage) {
        let v = UIImageView(image: i), f = t.frame; v.frame = CGRect(x: f.x, y: f.y, width: f.size, height: f.size); v.layer.zPosition = t.scale; sheet.addSubview(v)
        tiles[t] = v; order.append(t)
        while order.count > 40 { tiles.removeValue(forKey: order.removeFirst())?.removeFromSuperview() }
    }
}

// MARK: names, branch by branch
/// Every name of the tree stands here once: the oldest ancestor with his children first, then branch after branch.
struct NamesPage: View {
    let start: Person.ID?
    @Environment(AppModel.self) private var app
    /// Nil: the oldest ancestor down to the brothers with whom the branches begin.
    @State private var branch: Person.ID?
    @State private var checked: Set<Person.ID> = []
    @State private var begun = false
    var body: some View {
        let l = app.language, f = app.present, root = f.rootID ?? 0, top = f.branchTop ?? root, heads = f.children(of: top).filter { !f.childIDs(of: $0.id).isEmpty }, now = heads.first { $0.id == branch }, parts = [root] + heads.map(\.id), here = now?.id ?? root
        VStack(spacing: 0) {
            Header(T.nameList[l])
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) { Heading(now.map { NameList.branchHeadline($0.id, in: f, l) } ?? NameList.headline(f, l), 29); Para(T.tapToCorrect[l], 15.5, color: .ink) }
                Waiting(count: f.waitingNames)
                if !heads.isEmpty {
                    ScrollViewReader { r in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) { chip(T.founderAndKids[l], root, on: here == root); ForEach(heads) { h in chip(h.name, h.id, on: h.id == here) } }
                        }
                        // from right to left the row does not begin at its first name by itself
                        .task { try? await Task.sleep(nanoseconds: 60_000_000); r.scrollTo(here, anchor: .center) }
                        .onChange(of: here) { _, b in withAnimation { r.scrollTo(b, anchor: .center) } }
                    }
                    .accessibilityElement(children: .contain).accessibilityLabel(Text(T.branches[l]))
                }
            }
            .padding(.horizontal, 22).padding(.bottom, 12)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let p = f[here] { part((now == nil ? T.headOfTree : T.headOfBranch)[l], [p], f, l) }
                    ForEach(now == nil ? Array(NameList.sections(f, l).prefix(max(1, f.generation(of: top)))) : NameList.sections(f, branch: here, l)) { s in part(s.title, s.people, below: s.id, f, l) }
                    ForEach(DuplicatePair.find(in: f, limit: 6)) { d in
                        Button { app.go(.editPerson(d.first)) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(T.duplicates[l]).plex(14, .bold); Text(d.text(in: f, l)).plex(15) }.multilineTextAlignment(.leading); Spacer(minLength: 4); IconView(.fwd, 18) }.foregroundStyle(Color.ink).padding(14).background(Color.question, in: RoundedRectangle(cornerRadius: 16)) }.buttonStyle(Pressed()).padding(.top, 12)
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 12)
            }
            .id(here)                    // the next branch begins at the top
            VStack(spacing: 2) {
                let left = parts.filter { !checked.contains($0) && $0 != here }
                BigButton(left.isEmpty ? T.allChecked[l] : now.map { T.checkedBranch($0.name, l) } ?? T.checkedNext[l]) { checked.insert(here); if let n = left.first { branch = n } else { app.back() } }.accessibilityIdentifier("checked")
                LinkButton(T.sendToElders[l], icon: .chat, height: 46) { Share.show([NameList.message(f, l)]) }
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 4).background { Color.surface.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { Rule() } }
        }
        .background(Color.page.ignoresSafeArea()).toolbar(.hidden, for: .navigationBar)
        .onAppear { if !begun { begun = true; branch = start } }
    }
    private func chip(_ t: String, _ id: Person.ID, on: Bool) -> some View { Button { branch = id } label: { Text(t).plex(15, .bold).foregroundStyle(on ? Color.light : Color.ink).padding(.horizontal, 14).frame(minWidth: 62, minHeight: 44).background(on ? Color.forest : Color.groove, in: RoundedRectangle(cornerRadius: 12)) }.buttonStyle(Pressed()).accessibilityAddTraits(on ? .isSelected : []).id(id) }
    /// A father with his children; the plus at the end adds one that is missing.
    private func part(_ title: String, _ people: [Person], below: Person.ID? = nil, _ f: Family, _ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).amiri(20, bold: true).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
            Flow {
                ForEach(people) { p in name(p, f, l) }
                if let below { Button { app.go(.addNames(below)) } label: { IconView(.plus, 20).foregroundStyle(Color.forest).frame(width: 48, height: 44).background(Color.action, in: RoundedRectangle(cornerRadius: 12)) }.buttonStyle(Pressed()).accessibilityLabel(Text(T.addKidsOf(f[below]?.name ?? "", l))).accessibilityIdentifier("add-below-\(below)") }
            }
        }
        .padding(.top, 12).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { Rule() }
    }
    private func name(_ p: Person, _ f: Family, _ l: Language) -> some View {
        let me = p.id == f.me
        return Button { app.go(.editPerson(p.id)) } label: { HStack(spacing: 8) { Text(p.name).amiri(19).foregroundStyle(Color.ink); if me { Text(T.you[l]).plex(13, .bold).foregroundStyle(Color.light).padding(.horizontal, 8).padding(.vertical, 1).background(Color.forest, in: RoundedRectangle(cornerRadius: 8)) } }.padding(.horizontal, 14).frame(minWidth: 44, minHeight: 44).background(Color.white, in: RoundedRectangle(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(me ? Color.forest : Color.line, lineWidth: 1.5) } }.buttonStyle(Pressed())
    }
}

// MARK: 7 search
struct SearchPage: View {
    let use: SearchUse
    @Environment(AppModel.self) private var app
    @State private var text = ""
    @FocusState private var typing: Bool
    var body: some View {
        let l = app.language
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                IconButton(.back, T.back[l], size: 24, color: .ink) { app.back() }.accessibilityIdentifier("back")
                TextField(text: $text, prompt: Text(verbatim: "")) { Text(T.searchLabel[l]) }.example(T.searchLabel[l], shown: text.isEmpty).font(.custom("Amiri-Regular", size: 20, relativeTo: .body)).foregroundStyle(Color.ink).autocorrectionDisabled().submitLabel(.search).focused($typing).padding(.horizontal, 16).frame(minHeight: 54).background(Color.white, in: RoundedRectangle(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.forest, lineWidth: 2) }.accessibilityIdentifier("search-field")
            }
            .padding(.horizontal, 16).padding(.top, 6)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) { if case .question(let q) = use { choices(q, l) } else { people(l) } }.padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Color.page.ignoresSafeArea()).toolbar(.hidden, for: .navigationBar).onAppear { typing = true }
    }
    private var hint: Text3 { switch use { case .browse, .question: return T.searchTip; case .me: return T.searchMe; case .father: return T.searchFather; case .duplicate: return T.searchSame } }
    @ViewBuilder private func people(_ l: Language) -> some View {
        if let f = app.family, let s = app.search {
            let typed = text.trimmingCharacters(in: .whitespacesAndNewlines), hits = typed.isEmpty ? s.hits(suggested(f), l) : s.hits(typed, l).filter { allowed($0.id, f) }, near = typed.isEmpty || !hits.isEmpty ? [] : s.hits(s.similar(typed), l).filter { allowed($0.id, f) }
            if typed.isEmpty { Para(hint[l], 15.5, color: .ink) } else {
                HStack(alignment: .firstTextBaseline) { Heading(NameSearch.heading(hits.count, typed, l), 25); if f.me != nil, hits.count > 1 { Text(T.nearestFirst[l]).plex(14).foregroundStyle(Color.muted).fixedSize() } }
            }
            LazyVStack(spacing: 0) { ForEach(hits.isEmpty ? near : hits) { h in row(h) } }
            if !typed.isEmpty { Para(T.searchTip[l], 14.5).padding(.top, 8) }
        }
    }
    /// Before anything is typed: names that are likely to be meant.
    private func suggested(_ f: Family) -> [Person.ID] {
        switch use {
        case .duplicate(let id): return DuplicatePair.find(in: f).compactMap { $0.first == id ? $0.second : $0.second == id ? $0.first : nil }
        case .father(let id): return f.father(of: id).flatMap { f.father(of: $0.id) }.map { f.childIDs(of: $0.id) }?.filter { allowed($0, f) } ?? []
        default: return []
        }
    }
    private func allowed(_ id: Person.ID, _ f: Family) -> Bool {
        switch use { case .father(let p): return id != p && !f.isAncestor(p, of: id); case .duplicate(let p): return id != p; default: return true }
    }
    private func row(_ h: NameSearch.Hit) -> some View {
        Button { pick(h.id) } label: {
            HStack(spacing: 12) { VStack(alignment: .leading, spacing: 2) { Text(h.lineage).amiri(20); if !h.relation.isEmpty { Text(h.relation).plex(15.5) } }.foregroundStyle(Color.ink).multilineTextAlignment(.leading); Spacer(minLength: 4); Text(h.generation).plex(14).foregroundStyle(Color.muted) }.padding(.vertical, 6).frame(minHeight: 64).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).overlay(alignment: .bottom) { Rule() }.accessibilityElement(children: .combine).accessibilityIdentifier("hit")
    }
    private func pick(_ id: Person.ID) {
        switch use {
        case .browse: app.tree.selected = id; app.home()
        case .me: app.edit { $0.setMe(id) }; app.back(); if app.path.isEmpty { app.tree.selected = id }
        case .father(let p): if app.edit(announce: true, { try $0.move(p, to: id) }) != nil { app.back() }
        case .duplicate(let p): if app.edit(announce: true, { try $0.merge(id, into: p) }) != nil { app.back() }
        case .question: break
        }
    }
    @ViewBuilder private func choices(_ q: String, _ l: Language) -> some View {
        if let m = app.importing, let question = m.question(q) {
            Text(question.text(l)).plex(15.5, .bold, loose: true).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            LazyVStack(spacing: 0) {
                ForEach(m.proposal.search(text, for: question, l)) { c in
                    Button { m.answer(q, c.answer); app.back() } label: { HStack { Text(c.title[l]).amiri(20).foregroundStyle(Color.ink); Spacer(minLength: 0) }.frame(minHeight: 56).contentShape(Rectangle()) }.buttonStyle(Pressed()).overlay(alignment: .bottom) { Rule() }
                }
            }
        }
    }
}

// MARK: 8 the golden thread
struct RelationPage: View {
    let other: Person.ID
    @Environment(AppModel.self) private var app
    @State private var picture: UIImage?
    @State private var scene: ThreadScene?
    @State private var failed = false
    @State private var tries = 0
    @State private var shelf: CGFloat = 340
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let l = app.language
        GeometryReader { g in
            let high = max(g.size.height + g.safeAreaInsets.top - shelf + 26, 240), size = CGSize(width: g.size.width, height: high)
            ZStack(alignment: .top) {
                Color(hex: 0xF4F1E9).ignoresSafeArea()
                if let f = app.family, let me = f.me, me != other, let k = Kinship(me, other, in: f) {
                    ZStack { if let picture, let scene { GoldenThread(picture: picture, scene: scene, leaves: leaves(k, f)) } else if failed || app.tree.failed { VStack(spacing: 12) { Text(T.drawFailed[l]).plex(16, .bold).foregroundStyle(Color.ink); BigButton(T.retry[l], .outline) { tries += 1; app.tree.retry() }.frame(width: 220) } } else { ProgressView().tint(Color.forest) } }.frame(width: size.width, height: size.height).clipped().ignoresSafeArea(edges: .top).accessibilityElement(children: .ignore).accessibilityLabel(Text(T.threadPicture[l]))
                        .task(id: "\(app.tree.shown?.job.key ?? "")|\(me)|\(Int(high / 20))|\(tries)") { await draw(k, size, head: min((g.safeAreaInsets.top + 56) / high, 0.4), foot: 34 / high) }
                    VStack(spacing: 0) { HStack { round(l); Spacer() }.padding(.horizontal, 12).padding(.top, 6); Spacer(minLength: 0); words(k, f, l).layoutPriority(1).background { GeometryReader { s in Color.clear.onAppear { shelf = s.size.height }.onChange(of: s.size.height) { _, h in if abs(h - shelf) > 0.5 { shelf = h } } } } }
                } else { HStack { round(l); Spacer() }.padding(.horizontal, 12).padding(.top, 6).onAppear { app.leave(.relation(other)) } }
            }
        }
        .toolbar(.hidden, for: .navigationBar).onAppear { app.tree.refresh() }
    }
    private func round(_ l: Language) -> some View { Button { app.back() } label: { IconView(.back, 24).foregroundStyle(Color.ink).frame(width: 48, height: 48).background(Color.surface, in: Circle()).lifted() }.buttonStyle(Pressed()).accessibilityLabel(Text(T.back[l])).accessibilityIdentifier("back") }
    private func words(_ k: Kinship, _ f: Family, _ l: Language) -> some View {
        let n = k.names(l), title = Grammar.sentence(k.title(l), l)
        /// One width for all three lines; a long relation breaks into two lines beside it.
        let side: CGFloat = l == .ar ? (title.count > 9 ? 96 : 58) : l == .tr ? (title.count > 12 ? 112 : 94) : 118
        return Shelf(ground: .forest, radius: 26) { Fitting {
            VStack(alignment: .leading, spacing: 12) {
                Heading(k.headline(l), 29, color: .gold)
                VStack(alignment: .leading, spacing: 4) {
                    HStack { pair(T.you[l], n.me, side); Button { app.go(.search(.me)) } label: { Text(T.change[l]).plex(15, .bold).underline().foregroundStyle(Color.gold).frame(minWidth: 44, minHeight: 44) }.buttonStyle(Pressed()) }
                    pair(title, n.other, side)
                    if let m = k.meeting(l) { pair(T.yourMeeting[l], m, side) }
                }
                Para(T.threadText[l], 14.5, color: Color(hex: 0xD5DDD6))
                BigButton(T.sendRelation[l], .gold, icon: .share, enabled: picture != nil) { send(k, l) }
            }
            .padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 10)
        } }
    }
    private func pair(_ a: String, _ b: String, _ side: CGFloat) -> some View { Beside(spacing: 16, alignment: .firstTextBaseline) { Text(a).plex(16).foregroundStyle(Color(hex: 0xC6D3CA)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(width: type.isAccessibilitySize ? nil : side * scale, alignment: .leading); Text(b).plex(16).foregroundStyle(Color.light).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }.accessibilityElement(children: .combine) }
    private func draw(_ k: Kinship, _ size: CGSize, head: Double, foot: Double) async {
        failed = false
        guard let s = app.tree.shown, let t = ThreadScene(k, shown: s, aspect: size.width / size.height, head: head, foot: foot) else { return }
        let r = try? await app.studio.region(s.job, x: t.x, y: t.y, width: t.width, height: t.height, scale: min(1170 / t.width, 12), look: s.look)
        if Task.isCancelled { return }
        if let c = r?.cgImage { picture = UIImage(cgImage: c); scene = t } else { failed = true }
    }
    private func leaves(_ k: Kinship, _ f: Family) -> [Bool] { k.path.map { NameShape.isLeaf($0, in: f) } }
    /// The picture with the sentence below it, to be sent.
    private func send(_ k: Kinship, _ l: Language) {
        guard let picture, let scene else { return }
        let v = VStack(spacing: 0) {
            GoldenThread(picture: picture, scene: scene, leaves: app.family.map { leaves(k, $0) } ?? []).frame(width: 390, height: 390 * scene.height / scene.width).clipped()
            VStack(spacing: 6) { Text(k.headline(l)).font(.custom("Amiri-Bold", fixedSize: 27)).foregroundStyle(Color.gold).multilineTextAlignment(.center); Text(T.treeOf(app.family?.title ?? "", l) + " · " + T.brand[l]).font(.custom("Amiri-Regular", fixedSize: 16)).foregroundStyle(Color.light) }.padding(18).frame(width: 390).background(Color.forest)
        }
        .environment(\.layoutDirection, l == .ar ? .rightToLeft : .leftToRight)
        let r = ImageRenderer(content: v); r.scale = 3
        if let i = r.uiImage { Share.show([i]) }
    }
}
/// The tree grows pale; the names on the way and the thread between them stay in full colour.
private struct GoldenThread: View {
    let picture: UIImage, scene: ThreadScene
    /// Which of the stops are leaves; the others are plates.
    let leaves: [Bool]
    var body: some View {
        Canvas { c, size in
            let k = size.width / scene.width, all = CGRect(x: 0, y: 0, width: size.width, height: scene.height * k), image = c.resolve(Image(uiImage: picture)); func at(_ s: Spot) -> CGPoint { CGPoint(x: (s.x - scene.x) * k, y: (s.y - scene.y) * k) }
            c.draw(image, in: all); c.fill(Path(all), with: .color(Color(hex: 0xF4F1E9).opacity(0.68)))
            var line = Path(); for (i, s) in scene.stops.enumerated() { if i == 0 { line.move(to: at(s)) } else { line.addLine(to: at(s)) } }
            func stroke(_ w: CGFloat, _ color: Color) { c.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
            stroke(13, Color(hex: 0xFFD35A).opacity(0.28)); stroke(8, Color(hex: 0x7A5312)); stroke(5.6, Color(hex: 0xD9A53A)); stroke(1.8, Color(hex: 0xFFEDB0))
            for (i, s) in scene.stops.enumerated() {
                let p = at(s), t = CGAffineTransform(translationX: p.x, y: p.y).rotated(by: s.ang), shape = NameShape.outline(s.w * k, s.h * k, leaf: leaves.indices.contains(i) && leaves[i]).applying(t)
                if i == scene.top { for w in [16.0, 10, 5] { c.stroke(shape, with: .color(Color(hex: 0xFFC83D).opacity(0.3)), style: StrokeStyle(lineWidth: w, lineJoin: .round)) } }
                c.drawLayer { x in x.clip(to: shape); x.draw(image, in: all) }
                c.stroke(shape, with: .color(Color(hex: 0xE2B64E)), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
