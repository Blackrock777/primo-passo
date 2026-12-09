import SwiftUI

/// The three-minute story: one counter encounter, start to finish.
/// At the counter → find the explanation → rehearse → leave with the next move → back at the counter.
struct StoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocused: Bool
    @Bindable var session: DemoSession
    @State private var confirmReset = false

    private var chapterCount: Int { DemoSession.Chapter.allCases.count }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.page) {
                        header.id("top")
                        chapterBody
                            .transition(reduceMotion ? .identity : .opacity)
                            .id(session.chapter)
                        if typeSize.isAccessibilitySize {
                            // At the largest sizes a floating bar would cover the page; the controls end the page instead.
                            inlineControls
                        }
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
            .safeAreaBar(edge: .bottom) { if !typeSize.isAccessibilitySize { footer } }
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
            ProgressView(value: Double(session.chapter.rawValue + 1), total: Double(chapterCount))
                .tint(.sage)
                .accessibilityHidden(true)
            Text("Step \(session.chapter.rawValue + 1) of \(chapterCount)")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
                .accessibilityHidden(true)
            Text(session.chapter.title)
                .font(.title)
                .bold()
                .accessibilityLabel("Step \(session.chapter.rawValue + 1) of \(chapterCount): \(session.chapter.title)")
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
        }
    }

    @ViewBuilder private var chapterBody: some View {
        switch session.chapter {
        case .encounter: EncounterChapter(session: session)
        case .explain: ExplainChapter(session: session)
        case .rehearse: RehearseChapter(session: session)
        case .nextMove: NextMoveChapter(session: session)
        case .close: CloseChapter(session: session)
        }
    }

    // MARK: Controls

    private func forward() {
        if session.chapter == .close { model.startJourney() } else { move { session.advance() } }
    }

    private var footer: some View {
        // One container so the glass buttons render together; spacing below the
        // layout gap keeps them as separate shapes at rest.
        GlassEffectContainer(spacing: Theme.Spacing.small) {
            HStack(spacing: Theme.Spacing.medium) {
                if session.chapter != .encounter {
                    Button { move { session.back() } } label: {
                        Label("Back", systemImage: "chevron.left")
                            .frame(minHeight: 44)
                    }
                    .fixedSize()   // Back stays compact; the forward action gets the room
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.ink)
                }
                Button(action: forward) {
                    Label(session.chapter.forwardLabel,
                          systemImage: session.chapter == .close ? "figure.walk" : "chevron.right")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Color.paper)
                }
                .buttonStyle(.glassProminent)
                .tint(session.chapter == .close ? .sage : .ink)
            }
        }
        .font(.headline)
        .controlSize(.large)
        .frame(maxWidth: Theme.readableWidth)
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.bottom, Theme.Spacing.small)
        .frame(maxWidth: .infinity)
    }

    /// Accessibility text sizes: full-width, wrapping content-layer buttons at the end of the page.
    private var inlineControls: some View {
        VStack(spacing: Theme.Spacing.medium) {
            Button(action: forward) {
                Text(session.chapter.forwardLabel).multilineTextAlignment(.center)
            }
            .buttonStyle(PrimaryButtonStyle(tint: session.chapter == .close ? .sage : .ink))
            if session.chapter != .encounter {
                Button { move { session.back() } } label: { Text("Back") }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private func move(_ action: () -> Void) {
        if reduceMotion { action() } else { withAnimation(.easeInOut(duration: 0.25)) { action() } }
    }
}

// MARK: - 1. At the counter (~20 s)

private struct EncounterChapter: View {
    let session: DemoSession

    var body: some View {
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            // The label comes before the encounter, so nothing below reads as a transcript.
            Label(story.momentReconstructionNote, systemImage: "theatermasks")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                Text("From the creator").font(.caption).bold().foregroundStyle(Color.terracotta)
                ForEach(story.encounterParagraphs, id: \.self) { Text($0) }
            }
            .accessibilityElement(children: .combine)
            CounterScene(stage: .before)
                .frame(height: 190)
            SpeechBubble(speaker: "Office staff", text: story.momentStaffLine, translation: story.momentStaffLineEnglish)
            VocabularyList(ids: story.momentTermIDs, pack: session.content)
            NotebookCard {
                Label("Now help \(session.name)", systemImage: "person.crop.circle").font(.headline)
                Text(story.demoStudentDescription)
            }
        }
    }
}

/// Italian words in the scene with their English names. Tapping one opens the plain-English explanation.
private struct VocabularyList: View {
    let ids: [String]
    let pack: ContentPack
    @State private var shown: GlossaryTerm?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
            Text("Words you may hear").font(.subheadline).bold().foregroundStyle(Color.inkSecondary)
            ForEach(ids.compactMap(pack.term)) { term in
                Button { shown = term } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(term.original).italic().bold()
                        Text("— \(term.englishName)")
                        Spacer(minLength: 0)
                        Image(systemName: "info.circle").foregroundStyle(Color.inkSecondary).accessibilityHidden(true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(term.original): \(term.englishName)")
                .accessibilityHint("Opens a plain-English explanation")
            }
        }
        .sheet(item: $shown) { t in GlossaryCardView(term: t, sources: t.sourceIDs.compactMap(pack.source)) }
    }
}

extension GlossaryTerm {
    /// "Residence permit (permesso di soggiorno)" -> "permesso di soggiorno"
    var original: String {
        if let open = term.firstIndex(of: "("), let close = term.lastIndex(of: ")"), open < close {
            return String(term[term.index(after: open)..<close])
        }
        return term
    }
    /// "Residence permit (permesso di soggiorno)" -> "Residence permit"
    var englishName: String {
        guard let open = term.firstIndex(of: "(") else { return term }
        return term[..<open].trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - 2. Find the explanation (~35 s)

private struct ExplainChapter: View {
    @Bindable var session: DemoSession
    @State private var changingTaxCode = false
    @State private var moreDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text(session.content.story.explainIntro).foregroundStyle(Color.inkSecondary)

            if let answer = session.taxCodeAnswer, !changingTaxCode {
                AnsweredRow(number: 1, summary: "First tax code: \(short(answer))") { changingTaxCode = true }
            } else {
                QuestionCard(number: 1, question: "Is this \(session.name)'s first Italian tax code?") {
                    ChoiceList(options: DemoSession.TaxCodeAnswer.allCases.map { ($0, label($0)) },
                               selection: session.taxCodeAnswer, label: "First tax code") {
                        session.answerTaxCode($0)
                        changingTaxCode = false
                    }
                }
            }

            if session.taxCodeAnswer != nil {
                QuestionCard(number: 2, question: "Where is \(session.name) with the residence permit?") {
                    ChoiceList(options: DemoSession.PermitAnswer.allCases.map { ($0, label($0)) },
                               selection: session.permitAnswer, label: "Residence permit") {
                        session.answerPermit($0)
                    }
                }
            }

            SituationCardView(card: session.phraseCard, newest: session.newSentences)

            Button { moreDetails = true } label: {
                Label("More details: documents and other facts", systemImage: "slider.horizontal.3")
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .font(.subheadline).bold()
        }
        .sheet(isPresented: $moreDetails) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                        FactsEditor(facts: $session.facts, library: session.content.phrases, studentName: session.name)
                    }
                    .foregroundStyle(Color.ink)
                    .padding(Theme.Spacing.page)
                }
                .background(Color.paper.ignoresSafeArea())
                .navigationTitle("More details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .close) { moreDetails = false } }
                }
            }
        }
    }

    private func label(_ a: DemoSession.TaxCodeAnswer) -> String {
        switch a {
        case .firstRequest: "Yes, it is the first one"
        case .alreadyHasOne: "No, \(session.name) already has one"
        case .notSure: "Not sure"
        }
    }

    private func short(_ a: DemoSession.TaxCodeAnswer) -> String {
        switch a { case .firstRequest: "yes"; case .alreadyHasOne: "already has one"; case .notSure: "not sure" }
    }

    private func label(_ a: DemoSession.PermitAnswer) -> String {
        switch a {
        case .notApplied: "\(session.name) has not applied yet"
        case .appliedWithReceipt: "Applied: \(session.name) has the post-office receipt, but no permit card yet"
        case .hasPermit: "\(session.name) already has the permit card"
        case .notSure: "Not sure"
        }
    }
}

private struct QuestionCard<Content: View>: View {
    let number: Int
    let question: String
    @ViewBuilder var content: Content

    var body: some View {
        NotebookCard {
            Text("Question \(number)").font(.caption).bold().foregroundStyle(Color.inkSecondary)
            Text(question).font(.title3).bold().accessibilityAddTraits(.isHeader)
            content
        }
    }
}

private struct AnsweredRow: View {
    let number: Int
    let summary: String
    let change: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { text; Spacer(); button }
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) { text; button }
        }
        .padding(.horizontal, Theme.Spacing.regular).padding(.vertical, Theme.Spacing.tight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.sage.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.control))
    }

    private var text: some View {
        Label { Text(summary) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.sage) }
            .font(.subheadline).foregroundStyle(Color.ink)
            .accessibilityLabel("Question \(number) answered. \(summary)")
    }

    private var button: some View {
        Button("Change", action: change).font(.subheadline).bold().frame(minHeight: 44)
    }
}

// MARK: - 3. Rehearse (~45 s)

private struct RehearseChapter: View {
    let session: DemoSession
    var body: some View {
        let scene = session.content.rehearsal
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("Choose what \(session.name) can honestly say. There is no score and no wrong answer.")
                .foregroundStyle(Color.inkSecondary)
            Label(scene.disclaimer, systemImage: "theatermasks")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
            RehearsalView(pack: session.content, state: session.rehearsal, factsApplied: true,
                          honestFacts: session.facts,
                          choose: { session.choose($0) },
                          back: { session.rehearsalBack() },
                          restart: { session.restartRehearsal() },
                          applyFacts: {})
        }
    }
}

// MARK: - 4. Leave with the next move (~35 s)

private struct NextMoveChapter: View {
    let session: DemoSession
    @State private var showWhy = false

    var body: some View {
        let story = session.content.story
        let sentences = session.permitAnswerSentences
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            NotebookCard {
                Text("When staff ask “\(story.momentStaffLine)”").font(.headline).foregroundStyle(Color.sage)
                Text(session.permitAnswerText).font(.title3)
                if sentences.isEmpty {
                    Text("Nothing about the permit is confirmed, so the honest answer is a question.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                } else {
                    Button(showWhy ? "Hide why" : "Why this sentence?") { showWhy.toggle() }
                        .font(.subheadline).bold().frame(minHeight: 44)
                    if showWhy {
                        ForEach(sentences) { s in
                            Label(s.because, systemImage: "info.circle")
                                .font(.footnote).foregroundStyle(Color.inkSecondary)
                        }
                    }
                }
            }
            if let move = session.move {
                NotebookCard {
                    Label("Next move", systemImage: "arrow.right.circle.fill").font(.headline).foregroundStyle(Color.sage)
                    Text(move.action).font(.title3).bold()
                    Text(move.reason)
                    let sources = move.sourceIDs.compactMap(session.content.source)
                    Text("From: " + sources.map(\.title).joined(separator: "; "))
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
                NotebookCard {
                    Label("A question for a real person", systemImage: "person.2").font(.headline).foregroundStyle(Color.sage)
                    Text("“\(move.supportQuestion)”").font(.title3)
                    Text(story.supportPeopleNote).font(.subheadline).foregroundStyle(Color.inkSecondary)
                    Button { session.saveSupportQuestion() } label: {
                        Label(session.supportQuestionSaved ? "Saved to \(session.name)'s questions" : "Save this question",
                              systemImage: session.supportQuestionSaved ? "bookmark.fill" : "bookmark")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(session.supportQuestionSaved)
                }
            }
        }
    }
}

// MARK: - 5. Back at the counter (~15 s) — bookends the opening scene

private struct CloseChapter: View {
    let session: DemoSession
    var body: some View {
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text(story.bookendTitle).font(.title3).bold()
            CounterScene(stage: .after).frame(height: 190)
            SpeechBubble(speaker: "\(session.name) shows the card", text: session.permitAnswerText, tint: .sage)
            SpeechBubble(speaker: "Office staff", text: story.bookendStaffLine)
            Text(story.bookendNote).font(.footnote).foregroundStyle(Color.inkSecondary)
            NotebookCard {
                Text("Why I built this").font(.headline).foregroundStyle(Color.terracotta)
                ForEach(story.closingParagraphs, id: \.self) { Text($0) }
            }
            Button("Replay the story", systemImage: "arrow.counterclockwise") { session.reset() }
                .font(.subheadline).frame(minHeight: 44)
        }
    }
}
