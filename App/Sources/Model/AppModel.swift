import AroumaCore
import Foundation
import Observation

/// Pages that are pushed on top of the first page.
enum Route: Hashable, Sendable {
    case start, editTitle, script, addNames(Person.ID), paste(Person.ID?), importFile, pending
    case branches, branchReview(UUID), names(Person.ID?), search(SearchUse)
    case relation(Person.ID), person(Person.ID), editPerson(Person.ID)
    case artwork(ArtID), daughters, phrase, ornaments, wall, check, buy, settings
}
/// Why the page "Search" was opened.
enum SearchUse: Hashable, Sendable { case browse, me, father(of: Person.ID), duplicate(of: Person.ID), question(String) }

enum Tab: Int, CaseIterable, Sendable { case tree, collection, files }

/// A line at the bottom: «نُقل فهد ومعه 3 أسماء · تراجع».
struct Notice: Equatable, Sendable { let id: Int, text: String, canUndo: Bool }

/// Something that has to be decided or read before going on.
enum Alert: Equatable, Sendable { case message(String), replace(Family) }

/// Small settings that belong to the phone, not to a family.
protocol Prefs: AnyObject { func text(_ key: String) -> String?; func set(_ value: String?, _ key: String) }
final class MemoryPrefs: Prefs { private var d: [String: String] = [:]; func text(_ k: String) -> String? { d[k] }; func set(_ v: String?, _ k: String) { d[k] = v } }
extension UserDefaults: Prefs { func text(_ k: String) -> String? { string(forKey: k) }; func set(_ v: String?, _ k: String) { set(v as Any?, forKey: k) } }

/// Writes families one after the other, away from the screen. Only the newest state counts.
actor Saver {
    private let store: FamilyStore; init(_ s: FamilyStore) { store = s }
    func save(_ f: Family) -> FileProblem? { do { try store.save(f); return nil } catch { return error as? FileProblem ?? .cannotWrite } }
}

/// The state of the whole app: language, the open family, where the user is.
@MainActor @Observable final class AppModel {
    @ObservationIgnored let store: FamilyStore
    @ObservationIgnored let studio: ArtStudio
    @ObservationIgnored let prefs: Prefs
    @ObservationIgnored private let saver: Saver
    /// Files that leave the app through the share sheet and need not be kept.
    @ObservationIgnored let outbox: URL
    let shop: Shopping

    private(set) var language: Language
    private(set) var editor: FamilyEditor?
    var family: Family? { editor?.family }
    var tab = Tab.tree
    var path: [Route] = []
    private(set) var notice: Notice?
    var alert: Alert?
    /// The import that is being answered; it lives here because its questions open the page "Search".
    var importing: Importing?
    let tree: TreeModel
    let order: OrderModel
    let files: FilesModel
    /// Raised whenever the family changes, so that pictures know when to follow.
    private(set) var edition = 0
    @ObservationIgnored private var noticeNumber = 0
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var toSave: Family?
    @ObservationIgnored private var searchKept: (edition: Int, search: NameSearch)?

    init(folder: URL, documents: URL, cache: URL, fonts: URL?, prefs: Prefs, shop: Shopping, preferred: [String] = Locale.preferredLanguages, region: String? = nil) {
        store = FamilyStore(folder: folder.appendingPathComponent("Families", isDirectory: true)); saver = Saver(store)
        outbox = cache.appendingPathComponent("Out", isDirectory: true)
        studio = ArtStudio(store: store, cache: cache.appendingPathComponent("Pictures", isDirectory: true), fonts: fonts)
        self.prefs = prefs; self.shop = shop
        language = prefs.text("language").flatMap(Language.init(rawValue:)) ?? AppModel.firstLanguage(preferred, region: region ?? Locale.current.region?.identifier)
        tree = TreeModel(); order = OrderModel(); files = FilesModel(folder: documents, index: folder.appendingPathComponent("files.json"))
        tree.app = self; order.app = self; files.app = self
        if let id = prefs.text("family").flatMap(UUID.init(uuidString:)) ?? store.list().first(where: { $0.problem == nil })?.id { open(id) }
    }

    /// Arabic comes first: whoever has Arabic among the languages of the phone, or lives where it is spoken, gets Arabic; then Turkish; then English.
    static func firstLanguage(_ preferred: [String], region: String?) -> Language {
        let p = preferred.map { String($0.prefix(2)).lowercased() }
        if p.first == "tr" { return .tr }
        if p.contains("ar") || ["SA", "AE", "KW", "QA", "BH", "OM", "YE", "IQ", "JO", "SY", "LB", "PS", "EG", "SD", "LY", "TN", "DZ", "MA", "MR"].contains(region ?? "") { return .ar }
        if p.contains("tr") || region == "TR" { return .tr }
        return p.isEmpty ? .ar : .en
    }

    // MARK: language
    func setLanguage(_ l: Language) {
        guard l != language else { return }
        language = l; prefs.set(l.rawValue, "language")
        if family != nil, family!.origin == nil { editor!.setLanguage(l); changed() }
    }

    // MARK: families
    func open(_ id: UUID) {
        do {
            let r = try store.load(id); editor = FamilyEditor(r.family); prefs.set(id.uuidString, "family"); settle()
            if r.recoveredFrom != nil { alert = .message(T.recovered[language]) }
        } catch { alert = .message((error as? FileProblem ?? .damaged).text(language)) }
    }
    /// Begins a tree. `ready`: a list will be pasted or read, so the oldest ancestor may still be unknown.
    func begin(title: String, founder: String, script: Script?) {
        flush(); editor = FamilyEditor(Family(title: title, founder: founder, language: language, script: language == .ar ? nil : script)); prefs.set(family!.id.uuidString, "family"); settle(); changed()
    }
    func adopt(_ f: Family) { flush(); editor = FamilyEditor(f); prefs.set(f.id.uuidString, "family"); settle(); changed() }
    private func settle() { edition += 1; notice = nil; importing = nil; searchKept = nil; tree.reset(); order.reset(); files.reset() }
    func closeFamily() { flush(); editor = nil; prefs.set(nil, "family"); path = []; tab = .tree; settle() }
    func deleteFamily() {
        guard let id = family?.id else { return }
        toSave = nil; let next = store.list().first { $0.id != id && $0.problem == nil }?.id
        do { try store.delete(id) } catch { alert = .message(FileProblem.cannotWrite.text(language)) }
        if let s = saving { Task { [store] in await s.value; if store.contains(id) { try? store.delete(id) } } }       // a save that was still running
        editor = nil; path = []; tab = .tree; prefs.set(nil, "family"); settle()
        if let next { open(next) }
    }
    var others: [FamilyStore.Entry] { store.list().filter { $0.id != family?.id && $0.problem == nil } }

    // MARK: editing
    /// Runs one change on the family. If it fails nothing has changed and the reason is shown.
    @discardableResult func edit<R>(announce: Bool = false, _ work: (inout FamilyEditor) throws -> R) -> R? {
        guard var e = editor else { return nil }
        do {
            let before = e.family, r = try work(&e)
            guard e.family != before else { editor = e; return r }
            editor = e; changed()
            if announce, let n = e.lastNote { say(n.text(language), undo: true) }
            return r
        } catch {
            alert = .message((error as? EditProblem)?.text(language) ?? (error as? BranchProblem)?.text(language) ?? (error as? FileProblem ?? .cannotWrite).text(language)); return nil
        }
    }
    func undo() { guard editor?.canUndo == true else { return }; editor!.undo(); notice = nil; changed() }
    func say(_ text: String, undo: Bool = false) { noticeNumber += 1; notice = Notice(id: noticeNumber, text: text, canUndo: undo) }
    func dismissNotice(_ id: Int) { if notice?.id == id { notice = nil } }

    private func changed() {
        edition += 1; searchKept = nil
        guard let f = family else { return }
        toSave = f
        guard saving == nil else { return }
        saving = Task { [saver] in
            while let f = toSave { toSave = nil; if let p = await saver.save(f) { alert = .message(p.text(language)) } }
            saving = nil
        }
    }
    /// Writes at once, when the app goes to the background.
    func flush() { if let f = toSave { toSave = nil; do { try store.save(f) } catch { alert = .message((error as? FileProblem ?? .cannotWrite).text(language)) } } }
    /// Where entering names goes on: the first father of the newest generation without children, or the oldest ancestor.
    var lastFather: Person.ID { guard let f = family, let r = f.rootID else { return 0 }; return f.walk(r).first { $0.sex == .male && f.childIDs(of: $0.id).isEmpty && f.generation(of: $0.id) < f.generations }?.id ?? r }
    func waitForSaving() async { await saving?.value }

    var search: NameSearch? {
        guard let f = family else { return nil }
        if let k = searchKept, k.edition == edition { return k.search }
        let s = NameSearch(f); searchKept = (edition, s); return s
    }

    // MARK: moving about
    func go(_ r: Route) { path.append(r) }
    func back() { if !path.isEmpty { path.removeLast() } }
    /// Back to the first page with this tab.
    func home(_ t: Tab = .tree) { path = []; tab = t }
    /// Replaces the page that is shown.
    func swap(_ r: Route) { if path.isEmpty { path = [r] } else { path[path.count - 1] = r } }
    /// The branch a relative sent has its own first page.
    var isBranch: Bool { family?.origin != nil }

    // MARK: files that are opened
    /// Any file handed to the app: a backup, a branch, a list of names.
    func receive(_ data: Data, name: String) {
        guard name.lowercased().hasSuffix("." + FamilyFile.fileExtension) else { importing = nil; if family == nil { begin(title: "", founder: "", script: nil) }; if startImport(data, name: name) { go(.importFile) }; return }
        do {
            switch try FamilyFile.open(data) {
            case .family(let f): restore(f)
            case .branch(let p):
                if p.isReturn { takeBack(p) } else {
                    // the same branch opened twice goes on where it was left
                    if let e = store.list().first(where: { e in e.problem == nil && (try? store.load(e.id).family.origin?.share) == p.share }) { path = []; flush(); open(e.id) } else { path = []; adopt(p.family()) }
                }
            }
        } catch { alert = .message((error as? FileProblem ?? .damaged).text(language)) }
    }
    private func takeBack(_ p: BranchPackage) {
        // the branch may belong to a tree that is not open at the moment
        if family?.branches.contains(where: { $0.id == p.share }) != true, let e = store.list().first(where: { e in e.problem == nil && (try? store.load(e.id).family.branches.contains { $0.id == p.share }) == true }) { flush(); open(e.id) }
        guard editor != nil else { alert = .message(BranchProblem.unknownBranch.text(language)); return }
        if let s = edit({ try $0.receive(p) }) { path = [.branches, .branchReview(s.id)] }
    }
    func restore(_ f: Family, replacing: Bool = false) {
        do {
            if try store.restore(f, replacing: replacing) == nil { if f == family { path = []; say(T.restoredTree[language]) } else { alert = .replace(f) }; return }
            toSave = nil; path = []; tab = .tree; open(f.id); say(T.restoredTree[language])
        } catch { alert = .message((error as? FileProblem ?? .cannotWrite).text(language)) }
    }
    func restoreBeside(_ f: Family) { path = []; tab = .tree; adopt(f.asNewCopy()); say(T.restoredTree[language]) }

    /// Reads a table or a list. False when the file cannot be read; the reason is shown.
    @discardableResult func startImport(_ data: Data, name: String) -> Bool {
        guard let f = family else { return false }
        do { importing = Importing(try ImportProposal(file: data, name: name, into: f), fileName: name); return true }
        catch { alert = .message((error as? FileProblem ?? .damaged).text(language)); return false }
    }

    // MARK: files that go out
    func temporary(_ name: String) throws -> URL {
        try FileManager.default.createDirectory(at: outbox, withIntermediateDirectories: true); return outbox.appendingPathComponent(name)
    }
    func backupFile() -> URL? {
        guard let f = family else { return nil }
        do { let u = try temporary(FamilyFile.backupName(f)); try FamilyFile.backup(f).write(to: u, options: .atomic); return u } catch { alert = .message(FileProblem.cannotWrite.text(language)); return nil }
    }
    func backupWasKept() { if let id = family?.id { store.noteBackup(id); edition += 1 } }
    func workbookFile() -> URL? {
        guard let f = family else { return nil }
        do { let u = try temporary(NameList.workbookName(f, language)); try NameList.workbook(f, language).write(to: u, options: .atomic); return u } catch { alert = .message(FileProblem.cannotWrite.text(language)); return nil }
    }
}
