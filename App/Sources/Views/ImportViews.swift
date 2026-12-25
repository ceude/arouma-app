import AroumaCore
import SwiftUI

/// One question about a name in a list, with its possible answers.
private struct Answers: View {
    let question: ImportQuestion, importing: Importing
    @Environment(AppModel.self) private var app
    @State private var father = ""
    var body: some View {
        let l = app.language
        VStack(alignment: .leading, spacing: 10) {
            Flow {
                ForEach(question.choices) { c in Chip(c.title[l]) { importing.answer(question.id, c.answer) } }
                if question.allowsSearch { Chip((question.kind == .fatherMissing ? T.chooseFather : T.other)[l]) { app.importing = importing; app.go(.search(.question(question.id))) } }
            }
            if question.allowsNewFather {
                HStack(spacing: 8) {
                    NameField(question.newFatherLabel[l], $father, label: question.newFatherLabel[l], size: 18, height: 46) { take() }
                    Button { take() } label: { Text(T.addName[l]).plex(15, .bold).foregroundStyle(Color.forest).frame(minWidth: 56, minHeight: 46) }.buttonStyle(Pressed())
                }
            }
            if question.allowsLeaveOut { LinkButton(question.leaveOutLabel[l], size: 14.5, height: 44) { importing.answer(question.id, .leaveOut) }.accessibilityIdentifier("leave-out") }
        }
    }
    private func take() { let t = father.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { importing.answer(question.id, .childOfNew(t)) } }
}

// MARK: 4 pasted text
struct PastePage: View {
    let context: Person.ID?
    @Environment(AppModel.self) private var app
    @State private var model: Importing?
    @State private var text = ""
    @State private var choosing = false
    @State private var added = false
    @FocusState private var typing: Bool
    var body: some View {
        let l = app.language
        Page(spacing: 12) { Header(T.wayPaste[l]) } content: {
            Heading(T.pasteTitle[l], 29); Para(T.pasteText[l], 15, color: .ink)
            TextEditor(text: $text).font(.custom("Amiri-Regular", size: 18, relativeTo: .body)).foregroundStyle(Color.ink).autocorrectionDisabled().scrollContentBackground(.hidden).focused($typing).padding(.horizontal, 12).padding(.vertical, 8).frame(height: 188)
                .background(alignment: .topLeading) { if text.isEmpty { Text(T.pasteSample[l]).font(.custom("Amiri-Regular", size: 18, relativeTo: .body)).foregroundStyle(Color.chevron).padding(.horizontal, 17).padding(.vertical, 16).accessibilityHidden(true) } }
                .background(Color.surface, in: RoundedRectangle(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.border, lineWidth: 1.5) }
                .accessibilityLabel(Text(T.pasteTitle[l])).accessibilityIdentifier("paste-field")
            if text.isEmpty {
                // the button of the phone: no question "may the app paste?"
                PasteButton(payloadType: String.self) { s in Task { @MainActor in put(s.joined(separator: "\n")) } }.tint(Color.forest).labelStyle(.titleAndIcon).frame(maxWidth: .infinity)
            }
            if let m = model, !text.isEmpty { result(m, l) }
        } foot: {
            VStack(spacing: 0) {
                BigButton((model?.canKeep == true && !isBranchText ? T.keepForLater : T.pasteAdd)[l], enabled: model?.canAdd == true || model?.canKeep == true || isBranchText) { add() }.accessibilityIdentifier("paste-add")
                LinkButton(T.haveExcel[l], icon: .sheet) { choosing = true }
            }
        }
        .onChange(of: text) { _, t in if app.importing !== model { app.importing = model }; model?.type(t) }
        .onAppear {
            guard model == nil, let f = app.family else { return }
            let m = Importing(textInto: f, childrenOf: context); model = m; app.importing = m
            if let k = app.pasted, k.family == f.id, k.father == context { put(k.text) }
            #if DEBUG
            if let t = TestStart.typed { TestStart.typed = nil; put(t) }
            #endif
        }
        .onDisappear { if let f = app.family { app.pasted = added || Letters.clean(text).isEmpty ? nil : (f.id, context, text) } }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(T.done[l]) { typing = false } } }
        .fileImporter(isPresented: $choosing, allowedContentTypes: FileKinds.lists) { r in FileKinds.read(r, in: app) { d, n in if app.startImport(d, name: n, father: context) { app.go(.importFile) } } }
    }
    /// The answer of a relative who has no iPhone carries the code of his branch.
    private var isBranchText: Bool { app.family?.share(inText: text) != nil }
    private func put(_ s: String) { text = s; model?.set(s); typing = false }
    @ViewBuilder private func result(_ m: Importing, _ l: Language) -> some View {
        Card(pad: 14, ground: .calm) {
            Text(m.proposal.summary(l)).plex(17, .bold).foregroundStyle(Color.ink).padding(.bottom, 4)
            News(importing: m)
            Known(names: m.proposal.known)
            if !m.proposal.assumedDaughters.isEmpty { Para(T.takenAsDaughters[l] + Grammar.list(m.proposal.assumedDaughters, l), 14, color: .ink) }
            if !m.proposal.unclearSex.isEmpty { Para(T.takenAsSons[l] + Grammar.list(m.proposal.unclearSex, l), 14, color: .ink) }
        }
        if let q = m.current {
            VStack(alignment: .leading, spacing: 10) {
                if q.kind != .howToRead { HStack(alignment: .firstTextBaseline) { Text(q.subject).amiri(20, bold: true); Spacer(minLength: 6); Text(q.place(l)).plex(14) }.foregroundStyle(Color.ink) }
                Text(q.text(l)).plex(15.5, .bold, loose: true).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                Answers(question: q, importing: m).id(q.id)
                if m.questions.count > 1 {
                    HStack(spacing: 8) { Para(T.moreQuestions(m.questions.count - 1, l), 14, color: .ink); Button { m.putOff(q.id) } label: { Text(T.notNow[l]).plex(15, .bold).foregroundStyle(Color.forest).frame(minWidth: 56, minHeight: 46) }.buttonStyle(Pressed()).accessibilityIdentifier("question-later") }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading).background(Color.question, in: RoundedRectangle(cornerRadius: 16))
        }
        if !m.proposal.skipped.isEmpty { Skipped(lines: m.proposal.skipped) }
    }
    private func add() {
        if isBranchText { let t = text; if let s = app.edit({ try $0.receive(text: t) }) { added = true; app.path = [.branches, .branchReview(s.id)] }; return }
        if let m = model, m.apply(in: app) { added = true; app.importing = nil; app.home() }
    }
}
/// Everything the list adds or changes, and what was thrown out of it. The last answer can be taken back here.
private struct News: View {
    let importing: Importing
    @Environment(AppModel.self) private var app
    @State private var all = false
    var body: some View {
        let l = app.language, lines = importing.proposal.news(l), out = importing.proposal.thrownOut
        ForEach(Array(lines.prefix(all ? lines.count : 12).enumerated()), id: \.offset) { CheckLine($0.element) }
        if lines.count > 12, !all { LinkButton(T.showAll(lines.count, l), size: 14.5, height: 44) { all = true } }
        if !out.isEmpty { Para(T.thrownOut[l] + Grammar.list(Array(out.prefix(12)), l) + (out.count > 12 ? " +\(out.count - 12)" : ""), 14, color: .ink) }
        if importing.canTakeBack { LinkButton(T.changeAnswer[l], size: 14.5, height: 44) { importing.takeBack() }.accessibilityIdentifier("take-back") }
    }
}
/// Names of the list that stand in the tree already; nothing is added twice.
private struct Known: View {
    let names: [String]
    @Environment(AppModel.self) private var app
    var body: some View { let l = app.language; if !names.isEmpty { Para(T.knownAlready[l] + Grammar.list(Array(names.prefix(12)), l) + (names.count > 12 ? " +\(names.count - 12)" : ""), 14, color: .ink) } }
}
private struct Skipped: View {
    let lines: [SkippedLine]
    @Environment(AppModel.self) private var app
    @State private var open = false
    var body: some View {
        let l = app.language
        Card(pad: 4) {
            Button { withAnimation { open.toggle() } } label: { HStack { Text(T.skippedLines[l] + ": \(lines.count)").plex(15, .bold).foregroundStyle(Color.ink); Spacer(); IconView(.fwd, 16).foregroundStyle(Color.chevron).rotationEffect(.degrees(open ? (l == .ar ? -90 : 90) : 0)) }.frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain)
            if open { ForEach(lines.prefix(50)) { s in VStack(alignment: .leading, spacing: 1) { Text(s.text).amiri(18).foregroundStyle(Color.ink); Text(s.reason.text[l]).plex(14).foregroundStyle(Color.muted) }.padding(.vertical, 6) } }
        }
    }
}

// MARK: a file, or names that were left waiting
struct ImportPage: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let l = app.language
        if let m = app.importing {
            let file: String? = { if case .file(let n) = m.source { return n }; return nil }()
            Page(spacing: 12) { Header((file == nil ? T.openQuestions : T.wayExcel)[l]) } content: {
                VStack(alignment: .leading, spacing: 4) { Heading(m.proposal.summary(l), 29); Para(m.questions.isEmpty && !m.proposal.skipped.isEmpty ? T.readWithRest[l] : T.linesLeft(m.questions.count, l), 16, color: .ink) }
                if let file {
                    HStack(spacing: 12) {
                        IconView(.sheet, 24).foregroundStyle(Color.forest)
                        VStack(alignment: .leading, spacing: 1) { Text(file).plex(15.5, .bold).lineLimit(2); if !m.proposal.reading.columns.isEmpty { Text(T.knownColumns[l] + m.proposal.reading.columns.map { $0[l] }.joined(separator: l == .ar ? "، " : ", ")).plex(14) } }.foregroundStyle(Color.ink); Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 56).background(Color.calm, in: RoundedRectangle(cornerRadius: 16))
                }
                if !m.questions.isEmpty {
                    Card {
                        LazyVStack(spacing: 0) {
                            ForEach(m.questions) { q in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(alignment: .firstTextBaseline) { Text(q.subject).amiri(20, bold: true); Spacer(minLength: 6); Text(q.place(l)).plex(14).foregroundStyle(Color.muted) }
                                    Text(q.text(l)).plex(15.5, loose: true).fixedSize(horizontal: false, vertical: true)
                                    Answers(question: q, importing: m).id(q.id)
                                }
                                .foregroundStyle(Color.ink).padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { if q.id != m.questions.last?.id { Rule() } }
                            }
                        }
                    }
                }
                if m.canAdd || m.canTakeBack { Card(pad: 14, ground: .calm) { News(importing: m) } }
                Known(names: m.proposal.known)
                if !m.proposal.assumedDaughters.isEmpty { Para(T.takenAsDaughters[l] + Grammar.list(Array(m.proposal.assumedDaughters.prefix(12)), l), 14, color: .ink) }
                if !m.proposal.skipped.isEmpty { Skipped(lines: m.proposal.skipped) }
            } foot: {
                VStack(spacing: 8) {
                    if !m.questions.isEmpty { Para(T.answerLater[l], 14.5, color: .ink, side: .middle) }
                    BigButton(m.canKeep ? T.keepForLater[l] : T.addCount(m.proposal.additions.count, l), enabled: m.canAdd || m.canKeep) { if m.apply(in: app) { app.importing = nil; app.home() } }.accessibilityIdentifier("import-add")
                }
            }
        } else { Page { Header() } content: { EmptyView() }.onAppear { app.leave(app.path.last == .pending ? .pending : .importFile) } }
    }
}
