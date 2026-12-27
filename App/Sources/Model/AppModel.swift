import AroumaCore
import Foundation
import Observation

/// Pages that are pushed on top of the first page.
enum Route: Hashable, Sendable {
    case start, editTitle, script, addNames(Person.ID), paste(Person.ID?), importFile, pending
    case branches, sendBranch(Person.ID), branchReview(UUID), names(Person.ID?), search(SearchUse)
    case relation(Person.ID), person(Person.ID), editPerson(Person.ID)
    case artwork(ArtID), daughters, phrase, ornaments, wall, check, buy, settings
}
/// Why the page "Search" was opened.
enum SearchUse: Hashable, Sendable { case browse, me, father(of: Person.ID), duplicate(of: Person.ID), question(String) }

enum Tab: Int, CaseIterable, Sendable { case tree, collection, files }

/// A line at the bottom: «نُقل فهد ومعه 3 أسماء · تراجع».
struct Notice: Equatable, Sendable { let id: Int, text: String, canUndo: Bool; var stays = false }

/// Sizes of the letters in the app: as on the phone, or larger.
enum LetterSize: String, CaseIterable, Sendable { case phone, large, largest }

/// Something that has to be decided or read before going on.
enum Alert: Equatable, Sendable { case message(String), replace(Family) }

/// Small settings that belong to the phone, not to a family.
protocol Prefs: AnyObject { func text(_ key: String) -> String?; func set(_ value: String?, _ key: String) }
final class MemoryPrefs: Prefs { private var d: [String: String] = [:]; func text(_ k: String) -> String? { d[k] }; func set(_ v: String?, _ k: String) { d[k] = v } }
extension UserDefaults: Prefs { func text(_ k: String) -> String? { string(forKey: k) }; func set(_ v: String?, _ k: String) { set(v as Any?, forKey: k) } }

/// Writes families one after the other, from any thread. Every state has a number, so an older one never takes the place of a newer one.
final class Saver: @unchecked Sendable {
    private let store: FamilyStore, lock = NSLock(); private var written: [UUID: Int] = [:]
    init(_ s: FamilyStore) { store = s }
    /// Nil: this state, or a newer one, is on the disk.
    func save(_ f: Family, _ number: Int) -> FileProblem? {
        do { try alone(f.id, number) { try store.save(f) }; return nil } catch { return error as? FileProblem ?? .cannotWrite }
    }
    /// Anything else that writes or removes a family; what was still on its way with a lower number is dropped.
    func alone(_ id: UUID, _ number: Int, _ work: () throws -> Void) throws {
        lock.lock(); defer { lock.unlock() }
        guard number > written[id] ?? 0 else { return }
        try work(); written[id] = number
    }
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
    /// The page that offers the artworks, and where it leads when it is closed.
    var offer: Offer?
    @ObservationIgnored var offerNext: [Route]?
    /// What was typed on the first page before it was left: nobody types his family's name twice.
    @ObservationIgnored var begun: (title: String, founder: String, late: Bool, script: Script?) = ("", "", true, nil)
    /// A list that was pasted and not added yet. Somebody who goes back to look at the tree finds it again.
    @ObservationIgnored var pasted: (family: UUID, father: Person.ID?, text: String)?
    /// Letters of the app, larger than the phone asks for. Kept on the phone.
    private(set) var letters: LetterSize
    /// The import that is being answered; it lives here because its questions open the page "Search".
    var importing: Importing?
    let tree: TreeModel
    let order: OrderModel
    let files: FilesModel
    /// Raised whenever the family changes, so that pictures know when to follow.
    private(set) var edition = 0
    @ObservationIgnored private var noticeNumber = 0
    @ObservationIgnored private var saving: Task<Void, Never>?
    /// States that are not on the disk yet. One that could not be written stays here and is tried again.
    @ObservationIgnored private var unsaved: [UUID: (family: Family, number: Int)] = [:]
    @ObservationIgnored private var stateNumber = 0
    @ObservationIgnored private var searchKept: (edition: Int, search: NameSearch)?

    init(folder: URL, documents: URL, cache: URL, fonts: URL?, prefs: Prefs, shop: Shopping, preferred: [String] = Locale.preferredLanguages, region: String? = nil) {
        store = FamilyStore(folder: folder.appendingPathComponent("Families", isDirectory: true)); saver = Saver(store)
        outbox = cache.appendingPathComponent("Out", isDirectory: true)
        studio = ArtStudio(store: store, cache: cache.appendingPathComponent("Pictures", isDirectory: true), fonts: fonts)
        self.prefs = prefs; self.shop = shop
        language = prefs.text("language").flatMap(Language.init(rawValue:)) ?? AppModel.firstLanguage(preferred, region: region ?? Locale.current.region?.identifier)
        letters = prefs.text("letters").flatMap(LetterSize.init(rawValue:)) ?? .phone
        tree = TreeModel(); order = OrderModel(); files = FilesModel(folder: documents, index: folder.appendingPathComponent("files.json"))
        tree.app = self; order.app = self; files.app = self; whoLater = prefs.text("who-later").flatMap(UUID.init(uuidString:))
        try? FileManager.default.removeItem(at: outbox)                    // what was shared last time
        let last = prefs.text("family").flatMap(UUID.init(uuidString:))
        if let last, store.contains(last) { open(last) }
        if editor == nil, let id = store.list().first(where: { $0.problem == nil && $0.id != last })?.id { open(id) }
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
        if family != nil, family!.origin == nil { editor!.setLanguage(l); notice = nil; changed() }
    }

    func setLetters(_ s: LetterSize) { letters = s; prefs.set(s == .phone ? nil : s.rawValue, "letters") }

    // MARK: families
    func open(_ id: UUID) {
        flush()
        if let kept = unsaved[id]?.family { editor = FamilyEditor(kept); prefs.set(id.uuidString, "family"); settle(); return }      // the disk was full
        do {
            let r = try store.load(id); editor = FamilyEditor(r.family); prefs.set(id.uuidString, "family"); settle()
            if r.recoveredFrom != nil { alert = .message(T.recovered[language]) }
        } catch { alert = .message((error as? FileProblem ?? .damaged).text(language)) }
    }
    /// Begins a tree. The founder may still be unknown, when a list will be pasted. `late`: what was ticked for him; nil: only what the text says.
    func begin(title: String, founder: String, script: Script?, late: Bool? = nil) {
        flush(); editor = FamilyEditor(Family(title: title, founder: founder, language: language, script: language == .ar ? nil : script, founderPassedAway: late)); prefs.set(family!.id.uuidString, "family"); settle(); changed()
    }
    func adopt(_ f: Family) { flush(); editor = FamilyEditor(f); prefs.set(f.id.uuidString, "family"); settle(); changed() }
    private func settle() { offer = nil; offerNext = nil; edition += 1; notice = nil; importing = nil; searchKept = nil; tree.reset(); order.reset(); files.reset() }
    /// Leaves the open tree. A tree of one's own, if there is one, takes its place; a tree in which nothing was ever written is not kept.
    func closeFamily() {
        guard let f = family else { return }
        if f.count == 0, f.title.isEmpty { deleteFamily(); return }
        flush(); leaveFamily(f.id)
    }
    func deleteFamily() {
        guard let id = family?.id else { return }
        unsaved[id] = nil; stateNumber += 1
        do { try saver.alone(id, stateNumber) { try store.delete(id) } } catch { alert = .message(FileProblem.cannotWrite.text(language)) }
        leaveFamily(id)
    }
    private func leaveFamily(_ id: UUID) {
        editor = nil; path = []; tab = .tree; prefs.set(nil, "family"); settle()
        if let own = others.first(where: { e in e.id != id && (try? store.load(e.id))?.family.origin == nil }) { open(own.id) }
    }
    var others: [FamilyStore.Entry] { store.list().filter { $0.id != family?.id && $0.problem == nil && ($0.count > 0 || !$0.title.isEmpty) } }

    /// For pages that exist only with a family: while they slide away it may already be gone.
    var present: Family { family ?? Family(title: "", founder: "", language: language) }

    // MARK: editing
    /// Runs one change on the family. If it fails nothing has changed and the reason is shown.
    @discardableResult func edit<R>(announce: Bool = false, _ work: (inout FamilyEditor) throws -> R) -> R? {
        guard var e = editor else { return nil }
        do {
            let before = e.family, r = try e.together(work)
            guard e.family != before else { editor = e; return r }
            editor = e; changed()
            // "undo" on the line below belongs to the last step only
            if announce, let n = e.lastNote { say(n.text(language), undo: true, stays: n.kind == .delete && n.others > 0) } else if notice?.canUndo == true { notice = nil }
            return r
        } catch {
            alert = .message((error as? EditProblem)?.text(language) ?? (error as? BranchProblem)?.text(language) ?? (error as? FileProblem ?? .cannotWrite).text(language)); return nil
        }
    }
    func undo() { guard editor?.canUndo == true else { return }; editor!.undo(); notice = nil; changed() }
    /// What the last change was, for the row in the settings: it can be taken back long after the line at the top has gone.
    var lastChange: String? { editor?.canUndo == true ? editor?.lastNote?.text(language) : nil }
    func say(_ text: String, undo: Bool = false, stays: Bool = false) { noticeNumber += 1; notice = Notice(id: noticeNumber, text: text, canUndo: undo, stays: stays) }
    func dismissNotice(_ id: Int) { if notice?.id == id { notice = nil } }

    private func changed() {
        edition += 1; searchKept = nil
        guard let f = family else { return }
        stateNumber += 1; unsaved[f.id] = (f, stateNumber)
        guard saving == nil else { return }
        saving = Task { [saver] in
            while let (id, s) = unsaved.first {
                let p = await Task.detached(priority: .userInitiated) { saver.save(s.family, s.number) }.value
                if let p { if unsaved[id]?.number == s.number { alert = .message(p.text(language)); break } } else if unsaved[id]?.number == s.number { unsaved[id] = nil }
            }
            saving = nil
        }
    }
    /// Writes at once what is not on the disk yet: before another tree is opened, and when the app goes to the background.
    func flush() {
        for (id, s) in unsaved { if let p = saver.save(s.family, s.number) { alert = .message(p.text(language)) } else { unsaved[id] = nil } }
    }
    /// Where entering names goes on: the first father of the newest generation without children, or the oldest ancestor.
    var lastFather: Person.ID { guard let f = family, let r = f.rootID else { return 0 }; return NameList.open(in: f, app: language)?.id ?? r }
    /// The same, or nil when everybody was asked about.
    var nextFather: Person.ID? { family.flatMap { NameList.open(in: $0, app: language)?.id } }
    /// "Who are you in the tree?" is asked until somebody was chosen or the question was put aside.
    var asksWho: Bool { guard let f = family else { return false }; return f.me == nil && !isBranch && whoLater != f.id }
    private var whoLater: UUID?
    func askWhoLater() { whoLater = family?.id; prefs.set(family?.id.uuidString, "who-later") }
    func waitForSaving() async { await saving?.value }

    var search: NameSearch? {
        guard let f = family else { return nil }
        if let k = searchKept, k.edition == edition { return k.search }
        let s = NameSearch(f); searchKept = (edition, s); return s
    }

    // MARK: moving about
    func go(_ r: Route) { if path.last != r { path.append(r) } }              // a quick second tap opens nothing twice
    func back() { if !path.isEmpty { path.removeLast() } }
    /// A page whose person or list is gone closes itself, and only itself: while it slides away another page is already the last one.
    func leave(_ r: Route) { if path.last == r { path.removeLast() } }
    /// Back to the first page with this tab.
    func home(_ t: Tab = .tree) { path = []; tab = t }
    /// Replaces the page that is shown.
    func swap(_ r: Route) { if path.isEmpty { path = [r] } else { path[path.count - 1] = r } }
    /// The branch a relative sent has its own first page.
    var isBranch: Bool { family?.origin != nil }
    /// The page that is shown is dark at the top, so the clock of the phone has to be white.
    var isOnDark: Bool { offer != nil ? true : path.isEmpty ? family == nil : path.last == .buy }

    // MARK: files that are opened
    /// Any file handed to the app: a backup, a branch, a list of names.
    func receive(_ data: Data, name: String) {
        offer = nil; offerNext = nil                    // a file that was opened comes before anything that is for sale
        flush()                                         // below, the trees on the phone are looked through
        guard name.lowercased().hasSuffix("." + FamilyFile.fileExtension) else {
            importing = nil; let new = family == nil; if new { begin(title: "", founder: "", script: nil) }
            if startImport(data, name: name) { go(.importFile) } else if new { closeFamily() }
            return
        }
        do {
            switch try FamilyFile.open(data) {
            case .family(let f): restore(f)
            case .branch(let p):
                if p.isReturn { takeBack(p) } else {
                    // the same branch opened twice goes on where it was left
                    if let e = store.list().first(where: { e in e.problem == nil && (try? store.load(e.id).family.origin?.share) == p.share }) {
                        path = []; open(e.id)
                        if let m = p.message, !m.isEmpty, m != family?.origin?.message { alert = .message((p.sender.isEmpty ? "" : p.sender + ":\n") + m) }     // the remark with which it was sent once more
                    } else { path = []; tab = .tree; adopt(p.family()) }
                }
            }
        } catch { alert = .message((error as? FileProblem ?? .damaged).text(language)) }
    }
    private func takeBack(_ p: BranchPackage) {
        // the branch may belong to a tree that is not open at the moment
        if family?.branches.contains(where: { $0.id == p.share }) != true, let e = store.list().first(where: { e in e.problem == nil && (try? store.load(e.id).family.branches.contains { $0.id == p.share }) == true }) { open(e.id) }
        guard editor != nil else { alert = .message(BranchProblem.unknownBranch.text(language)); return }
        if let s = edit({ try $0.receive(p) }) { path = [.branches, .branchReview(s.id)] }
    }
    func restore(_ f: Family, replacing: Bool = false) {
        flush()
        if !replacing, store.contains(f.id) { if f == family { path = []; say(T.restoredTree[language]) } else { alert = .replace(f) }; return }
        stateNumber += 1
        do {
            try saver.alone(f.id, stateNumber) { keepPresent(f.id); _ = try store.restore(f, replacing: true) }
            unsaved[f.id] = nil; path = []; tab = .tree; open(f.id); say(T.restoredTree[language])
        } catch { alert = .message((error as? FileProblem ?? .cannotWrite).text(language)) }
    }
    /// Lays the present state among the copies of the days before another one takes its place; otherwise the next change would push it out. A state that lies there already is not kept twice.
    private func keepPresent(_ id: UUID, now: Date = Date()) {
        let fm = FileManager.default, days = store.home(id).appendingPathComponent("days", isDirectory: true)
        guard let d = try? Data(contentsOf: store.home(id).appendingPathComponent("family.json")) else { return }
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(secondsFromGMT: 0); f.dateFormat = "yyyy-MM-dd"
        let today = f.string(from: now); f.dateFormat = "yyyy-MM-dd-HHmmss"
        let kept = ((try? fm.contentsOfDirectory(atPath: days.path)) ?? []).filter { $0.hasSuffix(".json") && $0 != today + ".json" }       // the copy of today is written over
        guard !kept.contains(where: { (try? Data(contentsOf: days.appendingPathComponent($0))) == d }) else { return }
        try? fm.createDirectory(at: days, withIntermediateDirectories: true); try? d.write(to: days.appendingPathComponent(f.string(from: now) + ".json"), options: .atomic)
    }
    func restoreBeside(_ f: Family) { path = []; tab = .tree; adopt(f.asNewCopy()); say(T.restoredTree[language]) }

    /// Reads a table or a list. False when the file cannot be read; the reason is shown.
    /// `father`: opened on the page of this person, whoever has no father in the file belongs below him.
    @discardableResult func startImport(_ data: Data, name: String, father: Person.ID? = nil) -> Bool {
        guard let f = family else { return false }
        do { importing = Importing(try ImportProposal(file: data, name: name, into: f, childrenOf: father), fileName: name); return true }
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
