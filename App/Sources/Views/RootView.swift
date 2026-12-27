import AroumaCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RootView: View {
    @Bindable var app: AppModel
    @Environment(\.scenePhase) private var phase
    var body: some View {
        let _ = Direction.set(rightToLeft: app.language == .ar)
        NavigationStack(path: $app.path) {
            FirstPage().background(SwipeBack().frame(width: 0, height: 0)).toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { RoutePage(route: $0).background(SwipeBack().frame(width: 0, height: 0)) }
        }
        .id(app.language)
        .overlay(alignment: .top) { NoticeBar() }               // at the top: at the bottom it would cover the button that is wanted next
        .fullScreenCover(item: $app.offer) { OfferPage(offer: $0).preferredColorScheme(.dark) }
        // the finished tree is looked at first
        .task(id: app.isTimeToOffer) {
            guard app.isTimeToOffer else { return }
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if !Task.isCancelled, await Share.nothingAbove(within: 30), app.isTimeToOffer { app.show(.grown) }
        }
        .modifier(Questions())
        .modifier(LargerLetters(size: app.letters))
        .environment(app).environment(\.layoutDirection, app.language == .ar ? .rightToLeft : .leftToRight).environment(\.locale, Locale(identifier: app.language == .ar ? "ar@numbers=latn" : app.language.rawValue))
        .tint(Color.forest).preferredColorScheme(app.isOnDark ? .dark : .light)        // the colours are the same, only the clock at the top turns white
        .onOpenURL { open($0) }
        .onChange(of: phase) { _, _ in app.flush() }                       // on the way back too: what a full phone refused is tried again
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in Task { await app.studio.forget() } }
        .task { app.shop.start() }
    }
    private func open(_ u: URL) {
        FileKinds.read(.success(u), in: app) { d, name in
            app.receive(d, name: name)
            // a copy that the phone laid into the app's own inbox is not needed any more
            if u.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: u) }
        }
    }
}

/// What the app begins with: the welcome, a branch that somebody sent, or the family.
private struct FirstPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        if let f = app.family {
            if app.isBranch { BranchInPage() } else if f.count == 0 { StartPage(editing: true) } else {
                VStack(spacing: 0) {
                    switch app.tab { case .tree: TreePage(); case .collection: CollectionPage(); case .files: FilesPage() }
                    TabBar()
                }
                .ignoresSafeArea(.keyboard)
            }
        } else { WelcomePage() }
    }
}
private struct RoutePage: View {
    let route: Route
    @Environment(AppModel.self) private var app
    var body: some View {
        switch route {
        case .start: StartPage(editing: false)
        case .editTitle: StartPage(editing: true)
        case .script: ScriptPage()
        case .addNames(let id): AddNamesPage(app: app, father: id).id(id)
        case .paste(let id): PastePage(context: id)
        case .importFile: ImportPage()
        case .pending: ImportPage()
        case .branches: BranchesPage()
        case .sendBranch(let id): BranchesPage(first: id)
        case .branchReview(let id): BranchReviewPage(share: id)
        case .names(let id): NamesPage(start: id)
        case .search(let use): SearchPage(use: use)
        case .relation(let id): RelationPage(other: id)
        case .person(let id): PersonPage(id: id)
        case .editPerson(let id): PersonEditPage(id: id)
        case .artwork(let a): ArtworkPage(art: a)
        case .daughters: DaughtersPage()
        case .phrase: PhrasePage()
        case .ornaments: OrnamentsPage()
        case .wall: WallPage()
        case .check: CheckPage()
        case .buy: BuyPage()
        case .settings: SettingsPage()
        }
    }
}

struct TabBar: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language, items: [(Tab, Text3, Icon)] = [(.tree, T.tabTree, .leaf), (.collection, T.tabCollection, .frame), (.files, T.tabFiles, .file)]
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { t, name, icon in
                let on = app.tab == t
                Button { app.tab = t } label: { VStack(spacing: 3) { IconView(icon, 23, width: on ? 2 : 1.6); Text(name[l]).plex(12, on ? .bold : .medium).lineLimit(1).minimumScaleFactor(0.6) }.foregroundStyle(on ? Color.forest : Color.muted).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab\(t.rawValue)")
            }
        }
        .padding(.top, 8).padding(.horizontal, 12).dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(alignment: .top) { Color.surface.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { Rule() } }
        .accessibilityElement(children: .contain).accessibilityLabel(Text(T.navigation[l]))
    }
}

/// The letters of the app can be made larger than the phone asks for, never smaller.
private struct LargerLetters: ViewModifier {
    let size: LetterSize
    func body(content: Content) -> some View { switch size { case .phone: content; case .large: content.dynamicTypeSize(DynamicTypeSize.xxLarge...); case .largest: content.dynamicTypeSize(DynamicTypeSize.accessibility1...) } }
}

/// «نُقل فهد ومعه 3 أسماء · تراجع»: stays for a few seconds; after deleting several names for a minute.
struct NoticeBar: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        ZStack {
            if let n = app.notice {
                HStack(spacing: 12) {
                    Text(n.text).plex(15.5).foregroundStyle(Color.light).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 8)
                    if n.canUndo { Button { app.undo() } label: { Text(T.undo[app.language]).plex(16, .bold).foregroundStyle(Color.gold).frame(minWidth: 60, minHeight: 48) }.accessibilityIdentifier("undo") }
                    if n.stays { Button { app.dismissNotice(n.id) } label: { IconView(.close, 17).foregroundStyle(Color.light).frame(width: 34, height: 48) }.accessibilityLabel(Text(T.close[app.language])) }
                }
                .padding(.horizontal, 20).frame(minHeight: 58).background(Color.forest, in: RoundedRectangle(cornerRadius: 16)).lifted().padding(.horizontal, 14).padding(.top, app.path.isEmpty ? 70 : 54)
                .transition(.move(edge: .top).combined(with: .opacity)).accessibilityElement(children: .contain)
                .task(id: n.id) { UIAccessibility.post(notification: .announcement, argument: n.text); try? await Task.sleep(nanoseconds: n.stays ? 60_000_000_000 : UIAccessibility.isVoiceOverRunning ? 30_000_000_000 : 9_000_000_000); if !Task.isCancelled { app.dismissNotice(n.id) } }
            }
        }
        .animation(.easeOut(duration: 0.25), value: app.notice)
    }
}
/// Everything that must be read or decided before going on.
private struct Questions: ViewModifier {
    @Environment(AppModel.self) private var app
    @State private var asked: Alert?
    @State private var shown = false
    private struct Turn: Equatable { let next: Alert?, shown: Bool }
    func body(content: Content) -> some View {
        let l = app.language
        content.task(id: Turn(next: app.alert, shown: shown)) {
            // below an open or closing sheet a question would never appear; it waits for its turn
            guard !shown, app.alert != nil, await Share.nothingAbove(within: 86_400), let a = app.alert else { return }
            asked = a; shown = true; app.alert = nil
        }
        .alert(Text(""), isPresented: $shown, presenting: asked) { a in
            switch a {
            case .message: Button(T.ok[l]) {}
            case .replace(let f): Button(T.replaceYes[l], role: .destructive) { app.restore(f, replacing: true) }; Button(T.replaceBoth[l]) { app.restoreBeside(f) }; Button(T.cancel[l], role: .cancel) {}
            }
        } message: { a in switch a { case .message(let t): Text(t); case .replace: Text(T.replaceAsk[l]) } }
    }
}

/// Kinds of files the app can read.
enum FileKinds {
    static let backup = UTType(exportedAs: "com.arouma.family")
    static let lists: [UTType] = [UTType(filenameExtension: "xlsx") ?? .data, .commaSeparatedText, .tabSeparatedText, .plainText]
    /// Reads a chosen file, also when it lies in iCloud (which may take a while) or in another app.
    @MainActor static func read(_ r: Result<URL, Error>, in app: AppModel, _ use: @escaping @MainActor (Data, String) -> Void) {
        guard case .success(let u) = r else { return }
        let guarded = u.startAccessingSecurityScopedResource()
        Task { @MainActor in
            let d = await Task.detached(priority: .userInitiated) { load(u) }.value
            if guarded { u.stopAccessingSecurityScopedResource() }
            switch d { case .success(let d): use(d, u.lastPathComponent); case .failure(let p): app.alert = .message(p.text(app.language)) }
        }
    }
    private nonisolated static func load(_ u: URL) -> Result<Data, FileProblem> {
        var failed: NSError?, data: Result<Data, FileProblem> = .failure(.damaged)
        NSFileCoordinator().coordinate(readingItemAt: u, options: [], error: &failed) { v in
            // a film chosen by mistake must not fill the memory
            if let n = (try? v.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, n > FamilyFile.maxBytes { data = .failure(.tooBig) } else if let d = try? Data(contentsOf: v) { data = .success(d) }
        }
        return data
    }
}
