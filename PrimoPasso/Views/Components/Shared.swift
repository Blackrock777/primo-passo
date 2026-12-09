import SwiftUI

// MARK: - Situation card

struct SituationCardView: View {
    let card: PhraseCard
    /// The sentences the latest answer added, marked so the student sees what changed.
    var newest: Set<String> = []
    @State private var showWhy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NotebookCard {
            Label("Situation card", systemImage: "text.bubble").font(.headline).foregroundStyle(Color.sage)
            if card.assertionCount == 0 {
                Text("Confirm at least one fact to add it to your card.")
                    .font(.subheadline).foregroundStyle(Color.inkSecondary)
            }
            ForEach(card.sentences) { s in
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    if newest.contains(s.text) {
                        Label("Just added", systemImage: "plus.circle.fill")
                            .font(.caption).bold().foregroundStyle(Color.sage)
                    }
                    Text(s.text).font(.title3)
                    if showWhy {
                        Label(s.because, systemImage: "info.circle")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Divider()
            Text(card.followUp).font(.body).bold()
            Button(showWhy ? "Hide why" : "Why this sentence?") {
                if reduceMotion { showWhy.toggle() } else { withAnimation { showWhy.toggle() } }
            }
            .font(.subheadline).bold()
            .frame(minHeight: 44)
            Text("Written by the app's author, not generated. It explains your situation; it does not decide eligibility, and staff may still need an interpreter or other help.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
    }
}

/// The staff-facing side: only the confirmed facts and the two requests, large, with Close.
/// Sources, editing and explanations stay on the student's side. No names or document numbers.
struct LargeCardView: View {
    let card: PhraseCard
    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService()

    var body: some View {
        let facts = card.sentences.filter { $0.topic != .closing }
        let requests = card.sentences.filter { $0.topic == .closing }.map(\.text) + [card.followUp]
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                    Text("My situation").font(.title2).bold().foregroundStyle(Color.inkSecondary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(facts) { Text($0.text).font(.system(.largeTitle, weight: .semibold)) }
                    VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                        ForEach(requests, id: \.self) { Text($0).font(.system(.title, weight: .bold)) }
                    }
                    .foregroundStyle(Color.sage)
                    .padding(.top, Theme.Spacing.small)
                    if speech.isAvailable {
                        Divider()
                        // Off until asked for. The words on screen stay the same.
                        Button {
                            speech.toggle(facts.map(\.text) + requests)
                        } label: {
                            Label(speech.isSpeaking ? "Stop" : "Read aloud in English",
                                  systemImage: speech.isSpeaking ? "stop.circle" : "speaker.wave.2")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityHint("Reads this card aloud in English with a built-in voice")
                        if let failure = speech.failure {
                            Label(failure, systemImage: "speaker.slash").font(.footnote).foregroundStyle(Color.terracotta)
                        }
                    }
                }
                .foregroundStyle(Color.ink)
                .padding(Theme.Spacing.large)
                .frame(maxWidth: Theme.readableWidth, alignment: .leading).frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { speech.stop(); dismiss() }
                }
            }
            .onDisappear { speech.stop() }
        }
    }
}

// MARK: - Facts editor (tri-state: unknown is never "no")

struct TriStateRow: View {
    let title: String
    let yes: String
    let no: String
    @Binding var value: Bool?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Text(title).font(.body)
            if typeSize.isAccessibilitySize {
                // Segments truncate at large text sizes; stacked choices stay readable.
                ChoiceList(options: [(Bool?.some(true), yes), (Bool?.some(false), no), (Bool?.none, "Not sure")],
                           selection: value, label: title) { value = $0 }
            } else {
                Picker(title, selection: $value) {
                    Text(yes).tag(Bool?.some(true))
                    Text(no).tag(Bool?.some(false))
                    Text("Not sure").tag(Bool?.none)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel(title)
            }
        }
        .padding(.vertical, Theme.Spacing.tight)
    }
}

/// Readable, stacked single-choice buttons. Each is at least 44 pt tall and wraps at any text size.
struct ChoiceList<Value: Hashable>: View {
    let options: [(Value, String)]
    let selection: Value?
    var label: String = ""
    let choose: (Value) -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.small) {
            ForEach(options, id: \.0) { option in
                let selected = selection == option.0
                Button { choose(option.0) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.medium) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? Color.sage : Color.inkSecondary)
                            .accessibilityHidden(true)
                        Text(option.1).font(.body).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, Theme.Spacing.regular).padding(.vertical, Theme.Spacing.medium)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background(selected ? Color.sage.opacity(0.12) : Color.card, in: .rect(cornerRadius: Theme.Radius.control))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(selected ? Color.sage : Color.ink.opacity(0.2), lineWidth: selected ? 2 : 1)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.1)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
                .accessibilityHint(label)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

struct FactsEditor: View {
    @Binding var facts: SituationFacts
    let library: PhraseLibrary
    var studentName: String? = nil

    var body: some View {
        NotebookCard {
            Text(studentName.map { "What is true for \($0)?" } ?? "What is true for you?").font(.headline)
            TriStateRow(title: "Newly arrived international student", yes: "Yes", no: "No", value: $facts.newlyArrived)
            TriStateRow(title: "Requesting a first Italian tax code", yes: "Yes", no: "No", value: $facts.firstTaxCodeRequest)
            TriStateRow(title: "Residence-permit application submitted", yes: "Submitted", no: "Not yet", value: $facts.permitApplicationSubmitted)
            TriStateRow(title: "Residence permit issued", yes: "Issued", no: "Not yet", value: $facts.permitIssued)
            Text("\"Not sure\" adds nothing to the card. Submitting an application is not the same as having the permit.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
        NotebookCard {
            Text("Documents with you").font(.headline)
            ForEach(library.documents) { doc in
                TriStateRow(title: doc.title, yes: "Have it", no: "Missing",
                            value: Binding(get: { facts.documents[doc.id] }, set: { facts.documents[doc.id] = $0 }))
            }
        }
    }
}

// MARK: - Checklist

struct ChecklistRow: View {
    let item: ChecklistItem
    let state: Bool?
    var showPoliToNote = false
    var editable = true
    let set: (Bool?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: state == true ? "checkmark.circle.fill" : state == false ? "exclamationmark.circle" : "circle")
                    .foregroundStyle(state == true ? Color.sage : state == false ? Color.terracotta : Color.inkSecondary)
                    .accessibilityHidden(true)
                Text(item.title + (item.isOptional ? " (optional)" : "")).font(.body)
            }
            if let d = item.detail { Text(d).font(.footnote).foregroundStyle(Color.inkSecondary) }
            if showPoliToNote, let n = item.poliToNote {
                Label(n, systemImage: "building.columns").font(.footnote).foregroundStyle(Color.inkSecondary)
            }
            if editable {
                HStack(spacing: Theme.Spacing.small) {
                    choice("Have it", selected: state == true) { set(state == true ? nil : true) }
                    choice("Missing", selected: state == false) { set(state == false ? nil : false) }
                }
            }
            if state == false {
                Label(item.ifMissing, systemImage: "arrow.turn.down.right")
                    .font(.subheadline).foregroundStyle(Color.terracotta)
            }
        }
        .padding(.vertical, Theme.Spacing.tight)
        .sensoryFeedback(.selection, trigger: state)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.title). \(state == true ? "Have it" : state == false ? "Missing" : "Not answered")")
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: selected ? "checkmark" : "circle.dashed")
                .labelStyle(.titleAndIcon)
                .font(.subheadline).bold()
                .padding(.horizontal, Theme.Spacing.medium).padding(.vertical, Theme.Spacing.small)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Color.paper : Color.ink)
                .background(selected ? Color.ink : Color.ink.opacity(0.07), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? "Tap again to clear" : "")
    }
}

// MARK: - Glossary (contextual)

struct GlossaryChips: View {
    let ids: [String]
    let pack: ContentPack
    @State private var shown: GlossaryTerm?

    var body: some View {
        let terms = ids.compactMap(pack.term)
        if !terms.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                ForEach(terms) { t in
                    Button { shown = t } label: {
                        Label("What is \"\(t.term)\"?", systemImage: "character.book.closed")
                            .font(.subheadline).multilineTextAlignment(.leading)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(.rect)
                    }
                }
            }
            .sheet(item: $shown) { t in GlossaryCardView(term: t, sources: t.sourceIDs.compactMap(pack.source)) }
        }
    }
}

struct GlossaryCardView: View {
    let term: GlossaryTerm
    let sources: [SourceRecord]
    @Environment(\.dismiss) private var dismiss
    @State private var more = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                    Text(term.term).font(.title2).bold()
                    Text(term.plain).font(.title3)
                    if let d = term.detail {
                        DisclosureGroup("More detail", isExpanded: $more) { Text(d).padding(.top, Theme.Spacing.tight) }
                    }
                    Text("Plain-language explanation written for Primo Passo.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                    ForEach(sources) { SourceRow(source: $0) }
                }
                .foregroundStyle(Color.ink)
                .padding(Theme.Spacing.large)
            }
            // No page background: at the medium detent the system glass sheet shows through.
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Rehearsal

struct RehearsalView: View {
    let pack: ContentPack
    let state: RehearsalState
    let factsApplied: Bool
    /// When set (the demo), only choices that match these confirmed facts are offered, and nothing
    /// needs applying afterwards. Personal mode leaves it nil and confirms proposed facts at the end.
    var honestFacts: SituationFacts? = nil
    let choose: (String) -> Void
    let back: () -> Void
    let restart: () -> Void
    let applyFacts: () -> Void
    @AccessibilityFocusState private var lineFocused: Bool

    private var scene: RehearsalScene { pack.rehearsal }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            if let node = scene.node(state.nodeID) {
                bubble(node)
                    .id(node.id)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($lineFocused)
                    .sensoryFeedback(.impact(weight: .light), trigger: state.nodeID)
                GlossaryChips(ids: node.glossaryIDs, pack: pack)
                if node.ends {
                    ending
                } else {
                    let choices = honestFacts.map { RehearsalEngine.honestChoices(node, facts: $0, scene: scene) } ?? node.choices
                    VStack(spacing: Theme.Spacing.medium) {
                        ForEach(choices) { c in
                            Button { choose(c.id) } label: { Text(c.label).multilineTextAlignment(.center) }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                    if honestFacts != nil && choices.count < node.choices.count {
                        Text("Only answers that match the card are offered. When something is unsure, the honest answer is a question.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack { rehearsalControls(node) }
                    VStack(alignment: .leading) { rehearsalControls(node) }
                }
                .font(.subheadline)
            }
        }
        .onChange(of: state.nodeID) { lineFocused = true }   // VoiceOver reads the new line, not the old buttons
    }

    @ViewBuilder private func rehearsalControls(_ node: RehearsalNode) -> some View {
        if !state.history.isEmpty {
            Button("Back one line", systemImage: "arrow.uturn.backward", action: back)
                .frame(minHeight: 44)
        }
        Spacer(minLength: 0)
        if node.ends || !state.history.isEmpty {
            Button("Try again", systemImage: "arrow.counterclockwise", action: restart)
                .frame(minHeight: 44)
        }
    }

    private func bubble(_ node: RehearsalNode) -> some View {
        let (who, symbol): (String, String) = switch node.speaker {
        case .staff: ("Office staff", "person.crop.square")
        case .student: ("You could say", "person.wave.2")
        case .guide: ("Primo Passo", "lightbulb")
        }
        return NotebookCard {
            Label(who, systemImage: symbol).font(.subheadline).bold()
                .foregroundStyle(node.speaker == .student ? Color.sage : Color.inkSecondary)
            Text(node.text).font(node.speaker == .guide ? .body : .title3)
            if let note = node.note {
                Label(note, systemImage: "info.circle").font(.subheadline).foregroundStyle(Color.inkSecondary)
            }
        }
    }

    @ViewBuilder private var ending: some View {
        let p = state.proposed
        let lines = Self.describe(p, pack: pack)
        NotebookCard {
            Text("What you explained").font(.headline)
            if lines.isEmpty {
                Text("You asked staff to identify the document and write down the next step. Nothing new was added to your card.")
            } else if honestFacts != nil {
                ForEach(lines, id: \.self) { Label($0, systemImage: "checkmark") }
                Text("Every answer matched the card, so nothing new needs confirming.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            } else {
                ForEach(lines, id: \.self) { Label($0, systemImage: "checkmark") }
                if factsApplied {
                    Label("Added to the situation card.", systemImage: "checkmark.seal").foregroundStyle(Color.sage)
                } else {
                    Button("Use these answers in the card", action: applyFacts)
                        .buttonStyle(PrimaryButtonStyle(tint: .sage))
                    Text("Only if they are true. You can change them later.").font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            }
        }
    }

    static func describe(_ p: FactPatch, pack: ContentPack) -> [String] {
        var out: [String] = []
        if p.permitIssued == true { out.append("You have a residence permit.") }
        if p.permitApplicationSubmitted == true { out.append("You submitted a permit application.") }
        if p.permitApplicationSubmitted == false { out.append("You have not applied for a permit yet.") }
        if let d = p.documentID, let doc = pack.document(d), let have = p.documentHave {
            out.append(have ? "You have \(doc.label)." : "\(doc.title) is not with you today.")
        }
        return out
    }
}

// MARK: - Support

struct ResourceCard: View {
    let resource: SupportResource
    let sources: [SourceRecord]
    var onSaveQuestion: ((String) -> Void)?
    @Environment(\.openURL) private var openURL

    var body: some View {
        NotebookCard {
            Text(resource.name).font(.headline)
            Label(provenanceText, systemImage: "checkmark.seal").font(.caption).bold().foregroundStyle(Color.sage)
            Text(resource.summary)
            Label(resource.whyItHelps, systemImage: "hand.thumbsup").font(.subheadline)
            ForEach(resource.contacts, id: \.value) { c in
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    Text("\(c.label): \(c.value)").font(.subheadline).textSelection(.enabled)
                    HStack(spacing: Theme.Spacing.medium) {
                        if c.requiresInternet {
                            Label("Needs internet", systemImage: "wifi").font(.caption).foregroundStyle(Color.inkSecondary)
                        }
                        if c.kind == .email, let url = URL(string: "mailto:\(c.value)") {
                            Button("Write email") { openURL(url) }.font(.caption).bold()
                        }
                    }
                }
            }
            Label(resource.contactNote, systemImage: resource.contactVerification == .toBeConfirmed ? "questionmark.circle" : "doc.text")
                .font(.footnote)
            ForEach(sources) { s in
                Text("Source: \(s.title) — \(s.issuer). Read \(s.researchDate).")
                    .font(.caption).foregroundStyle(Color.inkSecondary)
            }
            if let onSaveQuestion {
                Text("A question to ask").font(.subheadline).bold()
                ForEach(resource.suggestedQuestions, id: \.self) { q in
                    Button { onSaveQuestion(q) } label: {
                        Label(q, systemImage: "bookmark").font(.subheadline).multilineTextAlignment(.leading)
                    }
                    .accessibilityHint("Saves this question to ask later")
                }
            }
        }
    }

    private var provenanceText: String {
        switch resource.provenance {
        case .official: "Official university service"
        case .institutionListed: "Listed by the university — not a guarantee"
        case .studentAssociation: "Student association · identity from a PoliTO-hosted document"
        }
    }
}

struct SourceRow: View {
    let source: SourceRecord
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
            Text(source.title).font(.subheadline).bold()
            Text("\(source.issuer) · \(source.scope)").font(.caption)
            Text(source.checkLine)
                .font(.caption).foregroundStyle(Color.inkSecondary)
            Text(source.url.absoluteString).font(.caption).foregroundStyle(Color.inkSecondary).textSelection(.enabled)
            if let n = source.note { Text(n).font(.caption).foregroundStyle(Color.inkSecondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

struct NextActionSummary: View {
    let plan: NextActionPlan
    /// Today shows parallel actions itself, as links.
    var showsParallel = true
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            Label(plan.primary.title, systemImage: "arrow.right.circle.fill")
                .labelStyle(typeSize.isAccessibilitySize ? AnyLabelStyle(.titleOnly) : AnyLabelStyle(.titleAndIcon))
                .font(.title3).bold().foregroundStyle(Color.ink)
            Text(plan.primary.reason)
            if showsParallel && !plan.parallel.isEmpty {
                Text("At the same time").font(.subheadline).bold().foregroundStyle(Color.sage)
                ForEach(plan.parallel, id: \.title) { a in
                    Label(a.title, systemImage: "arrow.triangle.branch").font(.subheadline)
                }
            }
            if let note = plan.timingNote {
                Text(note).font(.footnote).foregroundStyle(Color.inkSecondary)
            }
        }
    }
}

/// Type-erased label style, so a label can drop its icon at accessibility text sizes.
struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView
    init<S: LabelStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
