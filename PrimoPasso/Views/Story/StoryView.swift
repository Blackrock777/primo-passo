import SwiftUI

struct StoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocused: Bool
    @Bindable var session: DemoSession
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.page) {
                        header.id("top")
                        chapterBody
                            .transition(reduceMotion ? .identity : .opacity)
                            .id(session.chapter)
                    }
                    .foregroundStyle(Color.ink)
                    .padding(Theme.Spacing.page)
                    .frame(maxWidth: Theme.readableWidth)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: session.chapter) {
                    proxy.scrollTo("top", anchor: .top)
                    titleFocused = true   // VoiceOver lands on the new chapter title
                }
            }
            .background(Color.paper.ignoresSafeArea())
            // Functional layer: floating glass controls that join the scroll edge effect.
            .safeAreaBar(edge: .bottom) { footer }
            // Give the glass bar a backing from the start, so text never shows muddily between the buttons.
            .scrollEdgeEffectStyle(.hard, for: .bottom)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { model.returnToLaunch() }
                        .accessibilityLabel("Close the story")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Reset demo", systemImage: "arrow.counterclockwise") { confirmReset = true }
                }
            }
            .confirmationDialog("Reset the demo?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset demo", role: .destructive) { session.reset() }
            } message: {
                Text("This clears only the sample student's demo. Your own journey is not affected.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            DemoLabel()
            ProgressView(value: Double(session.chapter.rawValue + 1), total: Double(DemoSession.Chapter.allCases.count))
                .tint(.sage)
                .accessibilityHidden(true)
            Text("Chapter \(session.chapter.rawValue + 1) of \(DemoSession.Chapter.allCases.count)")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
                .accessibilityHidden(true)
            Text(session.chapter.title)
                .font(.title)
                .bold()
                .accessibilityLabel("Chapter \(session.chapter.rawValue + 1) of \(DemoSession.Chapter.allCases.count): \(session.chapter.title)")
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
        }
    }

    @ViewBuilder private var chapterBody: some View {
        switch session.chapter {
        case .moment: MomentChapter(session: session)
        case .words: WordsChapter(session: session)
        case .rehearse: RehearseChapter(session: session)
        case .prepare: PrepareChapter(session: session)
        case .support: SupportChapter(session: session)
        case .reflection: ReflectionChapter(session: session)
        }
    }

    private var footer: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.medium))
        // One container so the glass buttons render together; spacing below the
        // layout gap keeps them as separate shapes at rest.
        return GlassEffectContainer(spacing: Theme.Spacing.small) {
            layout {
                if session.chapter != .moment {
                    Button { move { session.back() } } label: {
                        Label("Back", systemImage: "chevron.left")
                            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.ink)
                }
                if session.chapter != .reflection {
                    Button { move { session.advance() } } label: {
                        Label(session.chapter == .moment ? "Begin" : "Continue", systemImage: "chevron.right")
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Color.paper)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.ink)
                } else {
                    Button { model.startJourney() } label: {
                        Label("Start my journey", systemImage: "figure.walk")
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(Color.paper)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.sage)
                }
            }
        }
        .font(.headline)
        .controlSize(.large)
        // Bars stay usable at the largest sizes; the content above scales fully.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: Theme.readableWidth)
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.bottom, Theme.Spacing.small)
        .frame(maxWidth: .infinity)
    }

    private func move(_ action: () -> Void) {
        if reduceMotion { action() } else { withAnimation(.easeInOut(duration: 0.25)) { action() } }
    }
}

// MARK: - 1. The moment (~20 s)

private struct MomentChapter: View {
    @Bindable var session: DemoSession

    var body: some View {
        let story = session.content.story
        let terms = story.momentTermIDs.compactMap(session.content.term)
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text(story.momentIntro).font(.body)
            CounterScene(stage: .before)
                .frame(height: 190)
            SpeechBubble(speaker: "Office staff", text: story.momentStaffLine)
            Text(story.momentPrompt).foregroundStyle(Color.inkSecondary)
            VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                ForEach(terms) { t in
                    DecodeChip(term: t, decoded: session.decodedTerms.contains(t.id)) {
                        if session.decodedTerms.contains(t.id) { session.decodedTerms.remove(t.id) }
                        else { session.decodedTerms.insert(t.id) }
                    }
                }
            }
            if !terms.isEmpty && session.decodedTerms.count == terms.count {
                NotebookCard {
                    Label(story.momentDecoded, systemImage: "lightbulb").foregroundStyle(Color.sage)
                }
            }
            Text(story.momentReconstructionNote).font(.footnote).foregroundStyle(Color.inkSecondary)
            NotebookCard {
                Text("Why I built this").font(.headline).foregroundStyle(Color.terracotta)
                ForEach(story.momentParagraphs, id: \.self) { Text($0) }
            }
            NotebookCard {
                Label("Meet the sample student", systemImage: "person.crop.circle").font(.headline)
                Text(story.demoStudentDescription)
            }
            Button("Skip to the tools") { session.go(to: .words) }
                .font(.subheadline).bold()
                .accessibilityHint("Jumps to the situation card chapter")
        }
    }
}

/// An unfamiliar word that turns into plain English when tapped.
struct DecodeChip: View {
    let term: GlossaryTerm
    let decoded: Bool
    let toggle: () -> Void

    /// "Residence permit (permesso di soggiorno)" -> "permesso di soggiorno"
    private var original: String {
        if let open = term.term.firstIndex(of: "("), let close = term.term.lastIndex(of: ")") {
            return String(term.term[term.term.index(after: open)..<close])
        }
        return term.term
    }

    var body: some View {
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                HStack {
                    Text(original).font(.title3).bold().italic(!decoded)
                    Spacer()
                    Image(systemName: decoded ? "checkmark.circle.fill" : "hand.tap")
                        .foregroundStyle(decoded ? Color.sage : Color.inkSecondary)
                        .accessibilityHidden(true)
                }
                if decoded {
                    Text(term.term).font(.subheadline).bold().foregroundStyle(Color.sage)
                    Text(term.plain).font(.subheadline).multilineTextAlignment(.leading)
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.regular)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(decoded ? Color.sage : Color.ink.opacity(0.25),
                                  style: StrokeStyle(lineWidth: 1.5, dash: decoded ? [] : [5, 4]))
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: decoded)
        .accessibilityLabel(decoded ? "\(original): \(term.plain)" : original)
        .accessibilityHint(decoded ? "Tap to hide the meaning" : "Tap to see what it means")
    }
}

// MARK: - 2. Find the words (~40 s)

private struct WordsChapter: View {
    @Bindable var session: DemoSession
    @State private var presenting = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("Choose only what is true for \(session.content.story.demoStudentName). Each answer adds or removes one sentence.")
                .foregroundStyle(Color.inkSecondary)
            FactsEditor(facts: $session.facts, library: session.content.phrases,
                        studentName: session.content.story.demoStudentName)
            SituationCardView(card: session.phraseCard)
            Button { presenting = true } label: { Label("Show large to staff", systemImage: "rectangle.expand.vertical") }
                .buttonStyle(PrimaryButtonStyle())
        }
        .fullScreenCover(isPresented: $presenting) { LargeCardView(card: session.phraseCard) }
    }
}

// MARK: - 3. Rehearse the counter (~40 s)

private struct RehearseChapter: View {
    @Bindable var session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("\(session.content.rehearsal.setting) Pick what \(session.content.story.demoStudentName) could honestly say. There is no score.")
                .foregroundStyle(Color.inkSecondary)
            RehearsalView(pack: session.content, state: session.rehearsal, factsApplied: session.rehearsalFactsApplied,
                          choose: { session.choose($0) },
                          back: { session.rehearsalBack() },
                          restart: { session.restartRehearsal() },
                          applyFacts: { session.applyRehearsalFacts() })
        }
    }
}

// MARK: - 4. Prepare (~30 s)

private struct PrepareChapter: View {
    @Bindable var session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("Tap what \(session.content.story.demoStudentName) has for the tax-code visit. A missing item becomes a next step — and leaves the card.")
                .foregroundStyle(Color.inkSecondary)
            if let task = session.checklistTask {
                NotebookCard {
                    Text(task.shortTitle).font(.headline)
                    ForEach(task.whatToBring) { item in
                        ChecklistRow(item: item, state: session.has(item), showPoliToNote: true) { have in
                            session.setHas(have, item: item)
                        }
                    }
                }
                GlossaryChips(ids: task.glossaryIDs, pack: session.content)
            }
            if session.permitPreparationRevealed {
                NotebookCard {
                    Label("This can happen at the same time", systemImage: "arrow.triangle.branch")
                        .font(.headline).foregroundStyle(Color.sage)
                    Text("Permit preparation does not wait for the tax code. PoliTO lists a tax-code copy only \"if available\" for a first permit application.")
                    Text("Sam can start the permit kit today, alongside the tax-code request.")
                        .font(.subheadline).bold()
                }
            } else {
                Button { session.permitPreparationRevealed = true } label: {
                    Label("Does Sam have to wait for the tax code?", systemImage: "questionmark.bubble")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}

// MARK: - 5. Find your people + remember (~25 s)

private struct SupportChapter: View {
    @Bindable var session: DemoSession

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("People who have done this before can help. Save one question, then see how the next appointment would be remembered.")
                .foregroundStyle(Color.inkSecondary)
            ForEach(["pisa", "polito-immigration-desk"].compactMap { id in session.content.resources.first { $0.id == id } }) { r in
                ResourceCard(resource: r, sources: r.sourceIDs.compactMap(session.content.source)) { q in
                    session.saveQuestion(q, resourceID: r.id)
                }
            }
            if !session.savedQuestions.isEmpty {
                NotebookCard {
                    Label("Question ready", systemImage: "bookmark.fill").font(.headline).foregroundStyle(Color.sage)
                    ForEach(session.savedQuestions) { Text("• \($0.text)") }
                }
            }
            if let appt = session.sampleAppointment {
                NotebookCard {
                    Label("Sample appointment recorded", systemImage: "calendar").font(.headline)
                    Text(appt.title).font(.body).bold()
                    if let d = appt.date { Text("\(RomeTime.format(d, style: .complete)) · Italy time") }
                    Text("Reminder preview").font(.subheadline).bold()
                    ForEach(appt.reminders, id: \.self) { r in
                        if let when = RomeTime.reminderDate(for: appt, offset: r) {
                            Label("\(r.label): \(RomeTime.format(when))", systemImage: "bell")
                        }
                    }
                    Text("Preview only. Recording is not booking, and the demo never asks for notification permission.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            } else {
                Button { session.saveSampleAppointment() } label: {
                    Label("Record a sample appointment", systemImage: "calendar.badge.plus")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}

// MARK: - 6. Your next move (~15 s) — bookends the opening scene

private struct ReflectionChapter: View {
    let session: DemoSession
    var body: some View {
        let card = session.phraseCard
        let plan = session.nextActionPlan
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text(story.bookendTitle).font(.title3).bold()
            CounterScene(stage: .after).frame(height: 190)
            SpeechBubble(speaker: "\(story.demoStudentName) shows the card",
                         text: card.assertionCount > 0 ? card.sentences.prefix(2).map(\.text).joined(separator: " ") : card.followUp,
                         tint: .sage)
            SpeechBubble(speaker: "Office staff", text: story.bookendStaffLine)
            Text(story.bookendNote).font(.footnote).foregroundStyle(Color.inkSecondary)
            NotebookCard {
                Text(story.reflectionTitle).font(.title2).bold()
                Text(story.reflectionBody).font(.title3)
            }
            outcome("Sam can explain the situation", "text.bubble",
                    card.assertionCount > 0 ? "\"\(card.sentences[0].text)\"" : "Not yet — go back and confirm a fact.")
            outcome("Sam knows what to prepare", "checklist",
                    session.missingItems.isEmpty ? "Next: \(plan.primary.title)."
                        : "Missing: \(session.missingItems.map(\.title).joined(separator: ", ")) — each has a next step.")
            outcome("Sam has a question ready", "bookmark",
                    session.savedQuestions.first.map { "\"\($0.text)\"" } ?? "Not yet — save one in the previous chapter.")
            Text("Nothing here was issued, approved or booked. This was preparation.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
    }

    private func outcome(_ title: String, _ symbol: String, _ detail: String) -> some View {
        NotebookCard {
            Label(title, systemImage: symbol).font(.headline).foregroundStyle(Color.sage)
            Text(detail)
        }
        .accessibilityElement(children: .combine)
    }
}
