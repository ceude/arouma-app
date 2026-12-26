import AroumaCore
import SwiftUI

// MARK: 5 sending a branch to somebody who knows it
struct BranchesPage: View {
    /// The branch the sheet opens with, when the way here began at a name.
    var first: Person.ID?
    @Environment(AppModel.self) private var app
    @State private var begun = false
    @State private var picked: Person.ID?
    @State private var asking = false
    @State private var relative = ""
    var body: some View {
        let l = app.language, rows = app.family.map { BranchRow.all($0, l) } ?? [], next = rows.first { $0.share == nil } ?? rows.first { $0.share?.state == .sent }
        Page(spacing: 8) { Header(T.branchTitle[l]) } content: {
            Heading(T.branchHead[l], 31); Para(T.branchText[l], 15.5, color: .ink)
            if rows.isEmpty { Para(T.branchNone[l], 16, color: .ink).padding(.top, 16) }
            VStack(spacing: 0) { ForEach(rows) { r in row(r, l, last: r.id == rows.last?.id) } }
        } foot: {
            VStack(alignment: .leading, spacing: 8) {
                Para(T.branchSafe[l], 14.5, color: .ink)
                if let next { BigButton(T.sendBranchOf(app.family?[next.id]?.name ?? "", l)) { ask(next.id) }.accessibilityIdentifier("send-branch") }
            }
        }
        .lowSheet($asking) { question(l) }
        .task { if !begun { begun = true; if let first, app.family?.contains(first) == true { _ = await Share.nothingAbove(within: 1.5); ask(first) } } }
    }
    private func ask(_ id: Person.ID) { picked = id; relative = app.family?.share(of: id)?.to ?? ""; asking = true }
    private func row(_ r: BranchRow, _ l: Language, last: Bool) -> some View {
        Button { if r.share?.state == .returned { app.go(.branchReview(r.share!.id)) } else { ask(r.id) } } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) { Text(r.title).amiri(22, bold: true); Spacer(minLength: 6); Text(r.size).plex(14).foregroundStyle(Color.muted) }
                HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in RoundedRectangle(cornerRadius: 3).fill(i < r.steps ? (r.steps == 3 ? Color.forest : Color(hex: 0xB08D4A)) : Color(hex: 0xD6D5CB)).frame(height: 5) } }.accessibilityHidden(true)
                HStack { Text(r.who).plex(14.5); Spacer(minLength: 6); if !r.status.isEmpty { Text(r.status).plex(r.steps < 3 ? 15 : 14.5, .bold).foregroundStyle(r.steps < 3 ? Color.forest : Color.ink) }; if r.steps == 1 || r.steps == 2 { IconView(.fwd, 16).foregroundStyle(Color.forest) } }
            }
            .foregroundStyle(Color.ink).padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).overlay(alignment: .bottom) { if !last { Rule() } }.accessibilityElement(children: .combine)
    }
    @ViewBuilder private func question(_ l: Language) -> some View {
        if let id = picked, let f = app.family {
            let s = f.share(of: id)
            Heading(T.branchHow[l], 27)
            Field(T.sendTo[l], $relative)
            way(T.hasIPhone[l], T.hasIPhoneText[l], .phone) { send(id, asText: false) }.accessibilityIdentifier("has-iphone")
            way(T.hasOther[l], T.hasOtherText[l], .chat) { send(id, asText: true) }
            if s?.state == .sent {
                LinkButton(T.branchAnswer[l], icon: .paste) { asking = false; app.go(.paste(nil)) }
                LinkButton(T.branchCancel[l], color: .danger) { asking = false; app.edit { $0.cancelBranch(s!.id) } }
            } else if s?.state == .own { LinkButton(T.branchNotOwn[l]) { asking = false; app.edit { $0.markOwnBranch(id, complete: false) } } } else { LinkButton(T.branchOwn[l], icon: .check) { asking = false; app.edit { $0.markOwnBranch(id) } } }
        }
    }
    private func way(_ t: String, _ d: String, _ i: Icon, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { HStack(spacing: 14) { IconView(i, 24).foregroundStyle(Color.forest); VStack(alignment: .leading, spacing: 1) { Text(t).plex(16.5, .bold).foregroundStyle(Color.ink); Text(d).plex(14).foregroundStyle(Color.muted) }.multilineTextAlignment(.leading); Spacer(minLength: 4); IconView(.fwd, 18).foregroundStyle(Color.chevron) }.padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 70).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.softBorder, lineWidth: 1.5) }.contentShape(Rectangle()) }.buttonStyle(Pressed())
    }
    /// The branch goes as a file that opens in the app, or as a list that can be corrected in any chat.
    private func send(_ id: Person.ID, asText: Bool) {
        let to = relative.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let p = app.edit({ try $0.sendBranch(id, to: to) }) else { return }
        asking = false; let now = app.edition
        // the share sheet was closed again: the branch was not sent and does not wait for an answer
        let done: (Bool) -> Void = { sent in if !sent, app.edition == now { app.undo() } }
        if asText { Share.show([BranchText.write(p)], done: done); return }
        do { let u = try app.temporary(p.fileName()); try p.data().write(to: u, options: .atomic); Share.show([T.branchFileNote[app.language], u], done: done) } catch { app.alert = .message(FileProblem.cannotWrite.text(app.language)) }
    }
}

// MARK: the page of the relative
struct BranchInPage: View {
    @Environment(AppModel.self) private var app
    @State private var naming = false
    @AppStorage("my-name") private var myName = ""
    var body: some View {
        let l = app.language
        if let f = app.family, let root = f.rootID, let origin = f.origin {
            Page { Header(back: { app.closeFamily() }) } content: {
                VStack(alignment: .leading, spacing: 6) { Heading(T.branchInTitle(Lineage.firstName(of: f[root]?.name ?? "", title: f.title), origin.title, l), 30); Para(T.branchInText(origin.sender, l), 16, color: .ink) }
                if let m = origin.message, !m.isEmpty { Para(m, 15.5, color: .ink).padding(14).background(Color.question, in: RoundedRectangle(cornerRadius: 16)) }
                Card {
                    ForEach(f.children(of: root)) { p in
                        let n = f.branchCount(p.id)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Lineage.text(p.id, in: f, l, names: 2)).amiri(20.5)
                                Text([p.passedAway ? (p.sex == .male ? T.lateM : T.lateF)[l] : "", n == 1 ? T.noKidsYet[l] : Grammar.count(n, .name, l)].filter { !$0.isEmpty }.joined(separator: " · ")).plex(14.5)
                            }
                            .foregroundStyle(Color.ink)
                            Spacer(minLength: 4)
                            if n == 1 { Chip((p.sex == .male ? T.addHisKids : T.addHerKids)[l]) { app.go(.addNames(p.id)) } } else { IconButton(.plus, T.addKidsOf(p.name, l), size: 21) { app.go(.addNames(p.id)) } }
                            IconButton(.pen, T.edit[l] + " " + p.name, size: 20) { app.go(n == 1 ? .editPerson(p.id) : .names(p.id)) }
                        }
                        .frame(minHeight: 62).overlay(alignment: .bottom) { if p.id != f.children(of: root).last?.id { Rule() } }
                    }
                }
                Button { app.go(.addNames(root)) } label: { HStack(spacing: 12) { IconView(.plus, 22); Text(T.addChildTo(Lineage.firstName(of: f[root]?.name ?? "", title: f.title), l)).plex(16, .bold).multilineTextAlignment(.leading) }.foregroundStyle(Color.forest).frame(minHeight: 52) }.buttonStyle(Pressed())
            } foot: {
                VStack(spacing: 10) { Para(T.onlyThisBranch[l], 14.5, color: .ink, side: .middle); BigButton(T.sendBackTo[l], icon: .chat) { naming = true }.accessibilityIdentifier("send-back") }
            }
            .lowSheet($naming) {
                Heading(T.sendBackTo[l], 27); Field(T.yourName[l], $myName, hint: T.yourNameHint[l])
                BigButton(T.sendBackTo[l], icon: .chat, enabled: !myName.trimmingCharacters(in: .whitespaces).isEmpty) { send(f) }
            }
        } else { Page { Header(back: { app.closeFamily() }) } content: { EmptyView() } }
    }
    private func send(_ f: Family) {
        naming = false
        do { let p = try f.returnBranch(by: myName.trimmingCharacters(in: .whitespaces)), u = try app.temporary(p.fileName()); try p.data().write(to: u, options: .atomic); Share.show([T.branchBackNote[app.language], u]) } catch { app.alert = .message((error as? BranchProblem)?.text(app.language) ?? FileProblem.cannotWrite.text(app.language)) }
    }
}

// MARK: what the relative changed
struct BranchReviewPage: View {
    let share: UUID
    @Environment(AppModel.self) private var app
    @State private var model: Reviewing?
    @State private var all = false
    @State private var noting = false
    @State private var note = ""
    var body: some View {
        let l = app.language
        Page { Header(model.flatMap { m in app.family?[m.share.person].map { Lineage.branchName($0.name, l) } } ?? "") } content: {
            if let m = model {
                let s = m.review.summary(l), shown = all ? m.review.changes : Array(m.review.changes.prefix(5))
                VStack(alignment: .leading, spacing: 2) { Heading(s.first, 30); if !s.second.isEmpty { Para(s.second, 16, color: .ink) } }
                if !m.review.changes.isEmpty {
                    Card {
                        LazyVStack(spacing: 0) { ForEach(shown) { c in change(c, m, l) } }
                        if !all && m.review.changes.count > 5 { RowButton(T.allChanges[l] + " (\(m.review.changes.count))", last: true, tint: .forest) { withAnimation { all = true } } }
                    }
                }
                // what the relative wrote and the app could not place: he should not think that it was read
                if !m.review.unread.isEmpty { Card { VStack(alignment: .leading, spacing: 8) { Text(T.unreadLines[l]).plex(15, .bold); ForEach(Array(m.review.unread.enumerated()), id: \.offset) { Text($0.element).amiri(18).textSelection(.enabled) } }.foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8) } }
            }
        } foot: {
            if let m = model { VStack(spacing: 4) { BigButton(T.approveBranch[l]) { if m.approve(in: app) { app.back() } }.accessibilityIdentifier("approve"); LinkButton(T.backWithNote[l], icon: .chat) { noting = true } } }
        }
        .onAppear { if model == nil { model = app.family.flatMap { Reviewing(share, in: $0) }; if model == nil { app.alert = .message(BranchProblem.unknownBranch.text(app.language)) } } }
        // a newer answer was opened while the older one was being read
        .onChange(of: app.family?.branches.first { $0.id == share }) { _, s in if let s, s.state == .returned, s != model?.share, let f = app.family { model = Reviewing(share, in: f) } }
        .lowSheet($noting) { Heading(T.backWithNote[l], 27); Field(T.noteField[l], $note); BigButton(T.backWithNote[l], icon: .chat, enabled: !note.trimmingCharacters(in: .whitespaces).isEmpty) { sendBack() } }
    }
    private func change(_ c: BranchReview.Change, _ m: Reviewing, _ l: Language) -> some View {
        let on = m.takes(c), tint = c.kind == .new ? Color(hex: 0xDCE7DC) : c.kind == .removed ? Color(hex: 0xF0D9D3) : Color.question
        return Button { m.set(c, !on) } label: {
            HStack(spacing: 12) {
                Text(c.kind.title[l]).plex(13.5, .bold).foregroundStyle(Color.ink).padding(.horizontal, 8).padding(.vertical, 3).frame(minWidth: 62).background(tint, in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) { Text(c.title).amiri(19).strikethrough(!on); Text(on ? c.detail[l] : T.leftAsWas[l]).plex(14); if let x = c.conflict { Text(x[l]).plex(14, .bold).foregroundStyle(Color.bronze) } }.foregroundStyle(on ? Color.ink : Color.muted).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                RoundedRectangle(cornerRadius: 7).fill(on ? Color.forest : Color.white).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(on ? Color.forest : Color.softBorder, lineWidth: 1.5); if on { IconView(.check, 16, width: 2.4).foregroundStyle(Color.light) } }.frame(width: 26, height: 26)
            }
            .padding(.vertical, 6).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).overlay(alignment: .bottom) { Rule() }.accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : []).accessibilityHint(Text((on ? T.leave : T.accept)[l]))
    }
    private func sendBack() {
        let n = note, id = share; guard let p = app.edit({ try $0.sendBack(id, message: n) }) else { return }
        noting = false
        do { let u = try app.temporary(p.fileName()); try p.data().write(to: u, options: .atomic); app.back(); Share.show([n, u]) } catch { app.alert = .message(FileProblem.cannotWrite.text(app.language)) }
    }
}
