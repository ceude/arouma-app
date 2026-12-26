import AroumaCore
import SwiftUI

// MARK: 9 one person
struct PersonPage: View {
    let id: Person.ID
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var phase
    @State private var note = KeptText()
    var body: some View {
        let l = app.language
        if let f = app.family, let p = f[id] {
            let him = p.sex == .male, kids = f.children(of: id), k = f.me.flatMap { $0 == id ? nil : Kinship($0, id, in: f) }
            Page { Header() } content: {
                VStack(alignment: .leading, spacing: 2) {
                    Heading(Lineage.text(id, in: f, l, names: 3, family: true), 28)
                    if id == f.me { Text(T.thisIsMeAlready[l]).plex(16.5, .bold).foregroundStyle(Color.bronze) } else if let k { Text(k.detailed(l, withName: true)).plex(16.5, .bold).foregroundStyle(Color.bronze).fixedSize(horizontal: false, vertical: true) }
                }
                Tiles {
                    ActionTile((him ? T.editDetails : T.editDetailsF)[l], .pen) { app.go(.editPerson(id)) }.accessibilityIdentifier("edit"); ActionTile(T.addKids[l], .plus) { app.go(.addNames(id)) }.accessibilityIdentifier("add-kids")
                    if id != f.me { ActionTile((him ? T.knowRelation : T.knowRelationF)[l], .leaf) { app.go(f.me == nil ? .search(.me) : .relation(id)) }.accessibilityIdentifier("relation") }
                }
                if p.passedAway { Card(pad: 12) { Text((him ? T.mercyM : T.mercyF)[l]).amiri(21).foregroundStyle(Color.ink).padding(.bottom, 4); Para((him ? T.lateOnArt : T.lateOnArtF)[l], 14.5, color: .ink) } }
                VStack(alignment: .leading, spacing: 6) {
                    Card(pad: 4) {
                        if let d = p.birth { line(T.birth[l], d.text(l) + "\n" + d.other.text(l)) }
                        if let d = p.death { line(T.death[l], d.text(l) + "\n" + d.other.text(l)) }
                        if !kids.isEmpty { line(T.kids[l], Grammar.list(kids.map(\.name), l)) }
                        HStack(spacing: 14) {
                            Text(T.mother[l]).plex(15).foregroundStyle(Color.muted); Spacer(minLength: 4)
                            Button { app.go(.editPerson(id)) } label: { Text(p.mother ?? T.add[l]).plex(15, p.mother == nil ? .bold : .regular).foregroundStyle(p.mother == nil ? Color.forest : Color.ink).frame(minWidth: 60, minHeight: 44, alignment: .trailing) }.buttonStyle(Pressed())
                        }
                        .frame(minHeight: 52)
                    }
                    if p.mother == nil { Para(T.motherNote[l], 14).padding(.horizontal, 4) } else { SwitchRow(T.motherOnArt[l], Binding(get: { f.showMothers }, set: { on in app.edit { $0.setShowMothers(on) } }), size: 15).padding(.horizontal, 4) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(T.notes[l]).plex(15, .bold).foregroundStyle(Color.ink)
                    TextField(text: $note.text, prompt: Text(T.notesHint[l]).foregroundStyle(Color.chevron), axis: .vertical) { Text(T.notes[l]) }.plex(15).foregroundStyle(Color.ink).lineLimit(2...8).padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 68, alignment: .top).background(Color.surface, in: RoundedRectangle(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.border, lineWidth: 1.5) }
                }
            }
            .onAppear { note.show(p.note, of: f.id) }.onChange(of: p.note) { _, n in note.show(n, of: f.id) }
            .onDisappear { keep() }.onChange(of: phase) { _, _ in keep() }
        } else { Page { Header() } content: { EmptyView() }.onAppear { app.leave(.person(id)) } }
    }
    private func keep() { if let n = note.take(for: app.family?.id), app.family?.contains(id) == true { app.edit { try $0.change(id) { $0.note = n } } } }
    private func line(_ a: String, _ b: String) -> some View {
        Beside(spacing: 14) { Text(a).plex(15).foregroundStyle(Color.muted); Spacer(minLength: 4); Text(b).plex(15.5).foregroundStyle(Color.ink).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.padding(.vertical, 7).frame(minHeight: 52).overlay(alignment: .bottom) { Rule() }.accessibilityElement(children: .combine)
    }
}

// MARK: 10 correcting a person
struct PersonEditPage: View {
    let id: Person.ID
    @Environment(AppModel.self) private var app
    @State private var draft: PersonDraft?
    /// The person as the draft was taken from him.
    @State private var taken: PersonDraft?
    @State private var deleting = false
    @State private var older = false
    /// What is odd about the dates; asked once before saving.
    @State private var doubt: String?
    @State private var doubting = false
    var body: some View {
        let l = app.language
        if let f = app.family, let p = f[id] {
            let him = p.sex == .male, d = Binding(get: { draft ?? PersonDraft(p, l) }, set: { draft = $0 })
            Page(spacing: 12) { Header(T.edit[l]) { Button { save(back: true) } label: { Text(T.save[l]).plex(17, .bold).foregroundStyle(Color.forest).frame(minWidth: 48, minHeight: 48, alignment: .trailing).padding(.trailing, 10) }.accessibilityIdentifier("save") } } content: {
                Field(T.name[l], d.name).accessibilityIdentifier("person-name")
                if f.script == .arab, !Letters.hasArabic(d.wrappedValue.name) { Field(T.arabicSpelling[l], d.spelling, sample: ArabicSpelling.propose(d.wrappedValue.name, f.language).first ?? "") }
                Segments([(Sex.male, T.son[l]), (Sex.female, T.daughter[l])], d.sex, label: T.sonOrDaughter[l])
                VStack(alignment: .leading, spacing: 5) { Field(T.birthDate[l], d.birth); Para((d.wrappedValue.birthIsWrong ? T.dateWrong : T.dateHint)[l], 14, color: d.wrappedValue.birthIsWrong ? .danger : .ink) }
                Card(pad: 4) {
                    SwitchRow((him ? T.lateM : T.lateF)[l], d.late)
                    if d.wrappedValue.late {
                        VStack(alignment: .leading, spacing: 6) {
                            Text((him ? T.mercyM : T.mercyF)[l]).amiri(20).foregroundStyle(Color.ink); Para((him ? T.lateOnArt : T.lateOnArtF)[l], 14.5, color: .ink)
                            Field(T.deathDate[l], d.death); if d.wrappedValue.deathIsWrong { Para(T.dateWrong[l], 14, color: .danger) }
                        }
                        .padding(.top, 2).padding(.bottom, 12)
                    }
                }
                Field(T.mother[l], d.mother)
                Card {
                    RowButton(T.addKidsOf(p.name, l), end: .plus, tint: .forest) { save(back: false); app.go(.addNames(id)) }.accessibilityIdentifier("add-kids")
                    if id == f.rootID, !app.isBranch { RowButton(T.addHisFather[l], end: .plus, tint: .forest) { save(back: false); older = true }.accessibilityIdentifier("older") }
                    if id != f.rootID {
                        RowButton((him ? T.moveToFather : T.moveToFatherF)[l], (him ? T.fatherNow : T.fatherNowF)[l] + (f.father(of: id).map { Lineage.text($0.id, in: f, l) } ?? "")) { save(back: false); app.go(.search(.father(of: id))) }.accessibilityIdentifier("move")
                        RowButton((him ? T.mergeSame : T.mergeSameF)[l]) { save(back: false); app.go(.search(.duplicate(of: id))) }
                    }
                    RowButton((id == f.me ? T.thisIsMeAlready : T.thisIsMe)[l], T.thisIsMeText[l], end: id == f.me ? .check : .fwd, last: true, tint: id == f.me ? .forest : .chevron) { app.edit { $0.setMe(id) } }
                }
                // the head of a branch that was sent has to go back with it
                if id != f.rootID || (!app.isBranch && f.children(of: id).count <= 1) { LinkButton(T.deleteName[l], size: 16, color: .danger) { if f.childIDs(of: id).isEmpty { remove(.deleteAll) } else { deleting = true } }.accessibilityIdentifier("delete") }
                Spacer(minLength: 20)
            } foot: { BigButton(T.save[l]) { save(back: true) }.accessibilityIdentifier("save-below") }
            .lowSheet($older) { OlderSheet { older = false } }
            .onDisappear { leave() }
            .alert(Text(""), isPresented: $doubting, presenting: doubt) { _ in Button(T.save[l]) { save(back: true, sure: true) }; Button(T.cancel[l], role: .cancel) {} } message: { d in Text(d + " " + Family.keepAnyway[l]) }
            .lowSheet($deleting) {
                Heading(T.deleteAsk[l], 27)
                BigButton(T.deleteOnly[l], .outline, size: 16) { deleting = false; remove(.keepChildren) }
                if id != f.rootID { BigButton(T.deleteAll[l] + " (" + Grammar.count(f.branchCount(id), .name, l) + ")", .plain, size: 16, color: .danger) { deleting = false; remove(.deleteAll) } }
                LinkButton(T.cancel[l]) { deleting = false }
            }
            .onAppear { load(p) }.onChange(of: p) { _, p in load(p) }
        } else { Page { Header() } content: { EmptyView() }.onAppear { app.leave(.editPerson(id)) } }
    }
    /// The person may change below this page (two people joined, a step undone); a draft in which nothing was typed follows.
    private func load(_ p: Person) { let n = PersonDraft(p, app.language); if draft == nil || draft == taken { draft = n }; taken = n }
    private func save(back: Bool, sure: Bool = false) {
        if let d = draft, let p = app.family?[id], d != PersonDraft(p, app.language) {
            guard d.canSave else { if back { app.alert = .message(d.birthIsWrong || d.deathIsWrong ? T.dateWrong[app.language] : EditProblem.emptyName.text(app.language)) }; return }
            if back, !sure, let f = app.family, let q = d.doubt(id, in: f) { doubt = q; doubting = true; return }
            let done: Void? = app.edit(announce: true) { try d.save(id, in: &$0) }; if done == nil { return }
            draft = app.family?[id].map { PersonDraft($0, app.language) }; taken = draft
        }
        if back { app.back() }
    }
    /// Left with the arrow or a swipe: what was typed is kept, and a line offers to take it back. A date nobody can read stays as it was, and that is said.
    private func leave() {
        guard let d = draft, let p = app.family?[id] else { return }
        let was = PersonDraft(p, app.language), good = d.readable(was), wrong = [d.birthIsWrong ? d.birth : nil, d.deathIsWrong ? d.death : nil].compactMap { $0 }
        if good != was { app.edit(announce: true) { try good.save(id, in: &$0) } }
        if !wrong.isEmpty { app.alert = .message(T.dateLeft[app.language] + "\u{2068}" + wrong.joined(separator: " · ") + "\u{2069}") }
        draft = nil; taken = nil
    }
    private func remove(_ r: FamilyEditor.BelowRule) { if app.edit(announce: true, { try $0.delete(id, r) }) != nil { app.path.removeAll { $0 == .person(id) || $0 == .editPerson(id) || $0 == .relation(id) } } }
}
