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
                    VStack(alignment: .leading, spacing: 20) {
                        header.id("top")
                        chapterBody
                            .transition(reduceMotion ? .identity : .opacity)
                            .id(session.chapter)
                    }
                    .foregroundStyle(Color.ink)
                    .padding(20)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: session.chapter) {
                    proxy.scrollTo("top", anchor: .top)
                    titleFocused = true   // VoiceOver lands on the new chapter title
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { footer }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { model.returnToLaunch() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Reset demo", systemImage: "arrow.counterclockwise") { confirmReset = true }
                        .labelStyle(.titleAndIcon)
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
        VStack(alignment: .leading, spacing: 10) {
            DemoLabel()
            ProgressView(value: Double(session.chapter.rawValue + 1), total: Double(DemoSession.Chapter.allCases.count))
                .tint(.sage)
                .accessibilityHidden(true)
            Text("Chapter \(session.chapter.rawValue + 1) of \(DemoSession.Chapter.allCases.count)")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
                .accessibilityHidden(true)
            Text(session.chapter.title)
                .font(.title.weight(.bold))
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
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if session.chapter != .moment {
                Button { move { session.back() } } label: { Label("Back", systemImage: "chevron.left") }
                    .buttonStyle(SecondaryButtonStyle())
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 160)
            }
            if session.chapter != .reflection {
                Button { move { session.advance() } } label: {
                    Label(session.chapter == .moment ? "Begin" : "Continue", systemImage: "chevron.right")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button { model.startJourney() } label: {
                    Label("Start my journey", systemImage: "figure.walk")
                }
                .buttonStyle(PrimaryButtonStyle(tint: .sage))
            }
        }
        // Bars stay usable at the largest sizes; the content above scales fully.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: 720)
        .padding(.horizontal, 20).padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private func move(_ action: () -> Void) {
        if reduceMotion { action() } else { withAnimation(.easeInOut(duration: 0.25)) { action() } }
    }
}

// MARK: - 1. The moment (~15 s)

private struct MomentChapter: View {
    let session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NotebookCard {
                Text("Why I built this").font(.headline).foregroundStyle(Color.terracotta)
                ForEach(session.content.story.momentParagraphs, id: \.self) { Text($0) }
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

// MARK: - 2. Find the words (~40 s)

private struct WordsChapter: View {
    @Bindable var session: DemoSession
    @State private var presenting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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
        VStack(alignment: .leading, spacing: 16) {
            Text("\(session.content.rehearsal.setting) Pick what \(session.content.story.demoStudentName) could honestly say. There is no score.")
                .foregroundStyle(Color.inkSecondary)
            RehearsalView(pack: session.content, state: session.rehearsal, factsApplied: session.rehearsalFactsApplied,
                          choose: { session.choose($0) },
                          back: { session.rehearsal = RehearsalEngine.back(session.rehearsal) },
                          restart: { session.restartRehearsal() },
                          applyFacts: { session.applyRehearsalFacts() })
        }
    }
}

// MARK: - 4. Prepare (~30 s)

private struct PrepareChapter: View {
    @Bindable var session: DemoSession
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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
                        .font(.subheadline.weight(.semibold))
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
        VStack(alignment: .leading, spacing: 16) {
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
                    Text(appt.title).font(.body.weight(.semibold))
                    if let d = appt.date { Text("\(RomeTime.format(d, style: .complete)) · Italy time") }
                    Text("Reminder preview").font(.subheadline.weight(.semibold))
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

// MARK: - 6. Your next move (~15 s)

private struct ReflectionChapter: View {
    let session: DemoSession
    var body: some View {
        let card = session.phraseCard
        let plan = session.nextActionPlan
        VStack(alignment: .leading, spacing: 16) {
            NotebookCard {
                Text(session.content.story.reflectionTitle).font(.title2.weight(.bold))
                Text(session.content.story.reflectionBody).font(.title3)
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
