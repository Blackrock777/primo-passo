import SwiftUI

struct StoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var session: DemoSession
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header.id("top")
                        chapterBody
                            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                               removal: .opacity))
                            .id(session.chapter)
                    }
                    .foregroundStyle(Color.ink)
                    .padding(20)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: session.chapter) { proxy.scrollTo("top", anchor: .top) }
            }
            .background(Color.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { footer }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { model.returnToLaunch() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Reset demo", systemImage: "arrow.counterclockwise") { confirmReset = true }
                }
            }
            .confirmationDialog("Reset the demo?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset demo", role: .destructive) { withAnimation { session.reset() } }
            } message: {
                Text("This clears only the sample student's demo. Your own journey is not affected.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            DemoLabel()
            ProgressView(value: Double(session.chapter.rawValue + 1), total: Double(DemoSession.Chapter.allCases.count))
                .tint(.sage)
                .accessibilityLabel("Chapter \(session.chapter.rawValue + 1) of \(DemoSession.Chapter.allCases.count)")
            Text("Chapter \(session.chapter.rawValue + 1) of \(DemoSession.Chapter.allCases.count)")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
                .accessibilityHidden(true)
            Text(session.chapter.title)
                .font(.title.weight(.bold))
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private var chapterBody: some View {
        switch session.chapter {
        case .moment: MomentChapter(session: session)
        case .words: WordsChapter(session: session)
        case .prepare: PrepareChapter(session: session)
        case .remember: RememberChapter(session: session)
        case .people: PeopleChapter(session: session)
        case .reflection: ReflectionChapter(session: session)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if session.chapter != .moment {
                Button { move { session.back() } } label: { Label("Back", systemImage: "chevron.left") }
                    .buttonStyle(SecondaryButtonStyle())
                    .frame(maxWidth: 140)
            }
            if session.chapter != .reflection {
                Button { move { session.advance() } } label: {
                    Label(session.chapter == .moment ? "Begin" : "Continue", systemImage: "chevron.right")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button { model.returnToLaunch(); model.startJourney() } label: {
                    Label("Start my journey", systemImage: "figure.walk")
                }
                .buttonStyle(PrimaryButtonStyle(tint: .sage))
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(.bar)
    }

    private func move(_ action: () -> Void) {
        if reduceMotion { action() } else { withAnimation(.easeInOut(duration: 0.3)) { action() } }
    }
}

// MARK: - 1. The moment

private struct MomentChapter: View {
    let session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NotebookCard {
                Text("Why I built this").font(.headline).foregroundStyle(Color.terracotta)
                ForEach(session.content.story.momentParagraphs, id: \.self) { p in
                    Text(p).font(.body)
                }
            }
            NotebookCard {
                Label("Meet the sample student", systemImage: "person.crop.circle").font(.headline)
                Text(session.content.story.demoStudentDescription)
            }
            Button("Skip to the tools") { session.go(to: .words) }
                .font(.subheadline.weight(.semibold))
                .accessibilityHint("Jumps to the situation card chapter")
        }
    }
}

// MARK: - 2. Find the words

private struct WordsChapter: View {
    @Bindable var session: DemoSession
    @State private var presenting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose only what is true for \(session.content.story.demoStudentName). The card changes to match.")
                .foregroundStyle(Color.inkSecondary)
            NotebookCard {
                Text("Confirmed facts").font(.headline)
                Toggle("Newly arrived international student", isOn: $session.facts.newlyArrived)
                Toggle("Wants a first Italian tax code", isOn: $session.facts.firstTaxCode)
                Toggle("Residence permit not yet issued", isOn: $session.facts.permitNotIssued)
                Toggle("Has submitted the permit application", isOn: $session.facts.permitApplicationSubmitted)
                Text("Only turn this on if the application was actually handed in. Sam has not done this yet.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            }
            .toggleStyle(SwitchToggleStyle(tint: .sage))
            NotebookCard {
                Text("Documents Sam has now").font(.headline)
                ForEach(session.content.phrases.documents) { doc in
                    let on = session.facts.documentIDs.contains(doc.id)
                    Button { session.toggleDocument(doc.id) } label: {
                        Label(doc.label.prefix(1).uppercased() + doc.label.dropFirst(),
                              systemImage: on ? "checkmark.square.fill" : "square")
                            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    }
                    .accessibilityValue(on ? "Selected" : "Not selected")
                }
            }
            SituationCardView(card: session.phraseCard)
            Button { presenting = true } label: { Label("Show large to staff", systemImage: "rectangle.expand.vertical") }
                .buttonStyle(PrimaryButtonStyle())
        }
        .fullScreenCover(isPresented: $presenting) { LargeCardView(card: session.phraseCard) }
    }
}

struct SituationCardView: View {
    let card: PhraseCard
    var body: some View {
        NotebookCard {
            Label("Situation card", systemImage: "text.bubble").font(.headline).foregroundStyle(Color.sage)
            Text(card.text).font(.title3).textSelection(.enabled)
            Divider()
            Text(card.followUp).font(.body.weight(.semibold))
            Text("Written by the app's authors, not generated. It does not decide your eligibility.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct LargeCardView: View {
    let card: PhraseCard
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text(card.text).font(.system(.largeTitle, weight: .semibold))
                    Text(card.followUp).font(.system(.title, weight: .bold)).foregroundStyle(Color.sage)
                }
                .foregroundStyle(Color.ink)
                .padding(28)
            }
            .background(Color.paper.ignoresSafeArea())
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

// MARK: - 3. Prepare

private struct PrepareChapter: View {
    @Bindable var session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tap what Sam has for the tax-code visit. Anything missing becomes a next step, not a dead end.")
                .foregroundStyle(Color.inkSecondary)
            if let task = session.checklistTask {
                NotebookCard {
                    Text(task.shortTitle).font(.headline)
                    ForEach(task.whatToBring) { item in
                        ChecklistRow(item: item, state: session.checklist[item.id]) { have in
                            session.setChecklist(item.id, have: have)
                        }
                    }
                }
            }
            if !session.missingItems.isEmpty {
                NotebookCard {
                    Label("What to do about missing items", systemImage: "arrow.turn.down.right")
                        .font(.headline).foregroundStyle(Color.terracotta)
                    ForEach(session.missingItems) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.subheadline.weight(.semibold))
                            Text(item.ifMissing).font(.subheadline)
                        }
                    }
                }
            }
            if session.permitPreparationRevealed {
                NotebookCard {
                    Label("Good news: this can happen at the same time", systemImage: "arrow.triangle.branch")
                        .font(.headline).foregroundStyle(Color.sage)
                    Text("Permit preparation does not wait for the tax code. PoliTO lists a tax-code copy only \"if available\" for a first permit application.")
                    Text("Sam can start the permit kit today, alongside the tax-code request.")
                        .font(.subheadline.weight(.semibold))
                }
                .transition(.opacity)
            } else {
                Button { withAnimation { session.permitPreparationRevealed = true } } label: {
                    Label("Does Sam have to wait for the tax code?", systemImage: "questionmark.bubble")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}

struct ChecklistRow: View {
    let item: ChecklistItem
    let state: Bool?
    let set: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: state == true ? "checkmark.circle.fill" : state == false ? "exclamationmark.circle" : "circle")
                    .foregroundStyle(state == true ? Color.sage : state == false ? Color.terracotta : Color.inkSecondary)
                    .accessibilityHidden(true)
                Text(item.title).font(.body.weight(.medium))
            }
            if let d = item.detail { Text(d).font(.footnote).foregroundStyle(Color.inkSecondary) }
            HStack(spacing: 8) {
                choice("Have it", selected: state == true) { set(true) }
                choice("Missing", selected: state == false) { set(false) }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.title). \(state == true ? "Have it" : state == false ? "Missing" : "Not answered")")
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Color.paper : Color.ink)
                .background(selected ? Color.ink : Color.ink.opacity(0.07), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - 4. Remember

private struct RememberChapter: View {
    @Bindable var session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Record an appointment and see the reminders Primo Passo would give. This is a sample — nothing is booked and no notification is scheduled.")
                .foregroundStyle(Color.inkSecondary)
            if let appt = session.sampleAppointment {
                NotebookCard {
                    Label("Saved in the demo", systemImage: "calendar.badge.checkmark").font(.headline).foregroundStyle(Color.sage)
                    Text(appt.title).font(.title3.weight(.semibold))
                    if let date = appt.date {
                        Text("\(RomeTime.format(date, style: .complete)) · Italy time")
                    }
                    Text(appt.place).font(.subheadline).foregroundStyle(Color.inkSecondary)
                    Divider()
                    Text("Reminder preview").font(.headline)
                    ForEach(appt.reminders, id: \.self) { r in
                        if let when = RomeTime.reminderDate(for: appt, offset: r) {
                            Label("\(r.label): \(RomeTime.format(when))", systemImage: "bell")
                        }
                    }
                    Text("Notification text stays generic: \"You have an appointment soon. Open Primo Passo to check what to bring.\"")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
                NotebookCard {
                    Text("Sam's next step now").font(.headline)
                    NextActionSummary(plan: session.nextActionPlan)
                }
            } else {
                Button { withAnimation { session.saveSampleAppointment() } } label: {
                    Label("Save sample appointment in 3 days", systemImage: "calendar.badge.plus")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

struct NextActionSummary: View {
    let plan: NextActionPlan
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(plan.primary.title, systemImage: "arrow.right.circle.fill")
                .font(.title3.weight(.semibold)).foregroundStyle(Color.ink)
            Text(plan.primary.reason)
            if !plan.parallel.isEmpty {
                Text("At the same time").font(.subheadline.weight(.semibold)).foregroundStyle(Color.sage)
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

// MARK: - 5. People

private struct PeopleChapter: View {
    @Bindable var session: DemoSession
    @State private var draft = ""

    private var resources: [SupportResource] {
        ["pisa", "polito-international", "polito-accommodation-desk"].compactMap { id in
            session.content.resources.first { $0.id == id }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("People who have done this before can help. Save a question so it is ready when you meet them.")
                .foregroundStyle(Color.inkSecondary)
            ForEach(resources) { r in
                ResourceCard(resource: r, sources: r.sourceIDs.compactMap { id in session.content.sources.first { $0.id == id } }) { q in
                    session.saveQuestion(q, resourceID: r.id)
                }
            }
            NotebookCard {
                Text("Your own question").font(.headline)
                TextField("Type a question to ask", text: $draft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                Button("Save question") { session.saveQuestion(draft, resourceID: "pisa"); draft = "" }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if !session.savedQuestions.isEmpty {
                NotebookCard {
                    Label("Saved questions (\(session.savedQuestions.count))", systemImage: "bookmark.fill").font(.headline)
                    ForEach(session.savedQuestions) { q in Text("• \(q.text)") }
                }
            }
        }
    }
}

struct ResourceCard: View {
    let resource: SupportResource
    let sources: [SourceRecord]
    var onSaveQuestion: ((String) -> Void)?

    var body: some View {
        NotebookCard {
            Text(resource.name).font(.headline)
            Label(provenanceText, systemImage: "checkmark.seal").font(.caption.weight(.semibold)).foregroundStyle(Color.sage)
            Text(resource.summary)
            Text(resource.offers.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.inkSecondary)
            Label(resource.contactNote, systemImage: resource.contactVerification == .toBeConfirmed ? "questionmark.circle" : "link")
                .font(.footnote)
            ForEach(sources) { s in
                Text("Source: \(s.title) — \(s.issuer). Reviewed \(s.researchDate).")
                    .font(.caption).foregroundStyle(Color.inkSecondary)
            }
            if let onSaveQuestion {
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
        case .official: "Official university resource"
        case .institutionListed: "Listed by the university — not a guarantee"
        case .studentAssociation: "Student association · identity from a PoliTO-hosted document"
        }
    }
}

// MARK: - 6. Reflection

private struct ReflectionChapter: View {
    let session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NotebookCard {
                Text(session.content.story.reflectionTitle).font(.title2.weight(.bold))
                Text(session.content.story.reflectionBody).font(.title3)
            }
            NotebookCard {
                Text("What Sam prepared").font(.headline)
                Label("A situation card with \(session.phraseCard.sentences.count) sentences", systemImage: "text.bubble")
                Label("\(session.checklist.values.filter { $0 }.count) documents ready, \(session.missingItems.count) with a next step",
                      systemImage: "checklist")
                Label(session.permitPreparationRevealed ? "Permit kit can start in parallel" : "Permit kit: not looked at yet",
                      systemImage: "arrow.triangle.branch")
                Label(session.sampleAppointment == nil ? "No appointment recorded" : "A sample appointment with 2 reminders",
                      systemImage: "calendar")
                Label("\(session.savedQuestions.count) questions saved to ask", systemImage: "bookmark")
                Text("Nothing here was issued, approved or booked. This was preparation.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            }
        }
    }
}
