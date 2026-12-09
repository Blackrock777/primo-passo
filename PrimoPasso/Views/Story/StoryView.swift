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
                        Color.clear.frame(height: 1).id("bottom")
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
                #if DEBUG
                .task {
                    // Screenshot helper: `-scrollToBottom` shows the content below the fold.
                    if ProcessInfo.processInfo.arguments.contains("-scrollToBottom") {
                        try? await Task.sleep(for: .milliseconds(300))
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                #endif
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

    private var followsRehearsal: Bool { session.chapter == .rehearse && !session.rehearsalEnded }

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
                if followsRehearsal {
                    // While the exchange is under way, its own choices are the main action. Skipping stays possible.
                    Button(action: forward) {
                        Label("Skip to the next move", systemImage: "forward")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.ink)
                } else {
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
            if followsRehearsal {
                Button(action: forward) { Text("Skip to the next move").multilineTextAlignment(.center) }
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                Button(action: forward) {
                    Text(session.chapter.forwardLabel).multilineTextAlignment(.center)
                }
                .buttonStyle(PrimaryButtonStyle(tint: session.chapter == .close ? .sage : .ink))
            }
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
    @State private var aboutScene = false

    var body: some View {
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            // The label comes before the encounter, so nothing below reads as a transcript.
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Label(story.sceneLabel, systemImage: "theatermasks")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
                Button(aboutScene ? "Hide details" : "About this scene") { aboutScene.toggle() }
                    .font(.footnote).bold().frame(minHeight: 44)
                if aboutScene {
                    Text(story.momentReconstructionNote).font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                Text("From the creator").font(.caption).bold().foregroundStyle(Color.terracotta)
                ForEach(story.creatorOpeningParagraphs, id: \.self) { Text($0) }
            }
            .accessibilityElement(children: .combine)
            CounterScene(stage: .before)
                .frame(height: 140)
            SpeechBubble(speaker: "Office staff", text: story.momentStaffLine, translation: story.momentStaffLineEnglish)
            GlossaryChips(ids: story.momentTermIDs, pack: session.content)
        }
    }
}

// MARK: - 2. Find the explanation (~35 s)

private struct ExplainChapter: View {
    @Bindable var session: DemoSession
    @State private var changingTaxCode = false
    @State private var changingPermit = false
    @State private var moreDetails = false
    @State private var fullCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text(session.content.story.demoStudentDescription).foregroundStyle(Color.inkSecondary)
            Text(session.content.story.explainIntro).font(.subheadline).foregroundStyle(Color.inkSecondary)

            if let answer = session.taxCodeAnswer, !changingTaxCode {
                AnsweredRow(number: 1, summary: "First tax-code request: \(short(answer))") { changingTaxCode = true }
            } else {
                QuestionCard(number: 1, question: "Is this \(session.name)'s first Italian tax-code request?") {
                    ChoiceList(options: DemoSession.TaxCodeAnswer.allCases.map { ($0, label($0)) },
                               selection: session.taxCodeAnswer, label: "First tax-code request") {
                        session.answerTaxCode($0)
                        changingTaxCode = false
                    }
                }
            }

            if session.taxCodeAnswer != nil && !changingTaxCode {
                if let answer = session.permitAnswer, !changingPermit {
                    AnsweredRow(number: 2, summary: "Permit: \(short(answer))") { changingPermit = true }
                } else {
                    QuestionCard(number: 2, question: "Where is \(session.name) with the residence permit?") {
                        ChoiceList(options: DemoSession.PermitAnswer.allCases.map { ($0, label($0)) },
                                   selection: session.permitAnswer, label: "Residence permit") {
                            session.answerPermit($0)
                            changingPermit = false
                        }
                    }
                }
            }

            CardPreview(session: session) { fullCard = true }

            Button { moreDetails = true } label: {
                Label("More details: documents and other facts", systemImage: "slider.horizontal.3")
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .font(.subheadline).bold()
        }
        // Announce only what changed, not the whole card.
        .onChange(of: session.lastChange) { _, change in
            AccessibilityNotification.Announcement(change.announcement).post()
        }
        .sheet(isPresented: $fullCard) {
            NavigationStack {
                ScrollView {
                    SituationCardView(card: session.phraseCard, newest: session.newSentences)
                        .foregroundStyle(Color.ink)
                        .padding(Theme.Spacing.page)
                }
                .background(Color.paper.ignoresSafeArea())
                .navigationTitle("\(session.name)'s situation card")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(role: .close) { fullCard = false } } }
            }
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
        case .firstRequest: "Yes, it is the first request"
        case .alreadyHasOne: "No, \(session.name) already has an assigned code"
        case .notSure: "Not sure"
        }
    }

    private func short(_ a: DemoSession.TaxCodeAnswer) -> String {
        switch a { case .firstRequest: "yes"; case .alreadyHasOne: "already has a code"; case .notSure: "not sure" }
    }

    private func label(_ a: DemoSession.PermitAnswer) -> String {
        switch a {
        case .notApplied: "\(session.name) has not applied yet"
        case .appliedWithReceipt: "\(session.name) submitted the application. The permit has not been issued, and the postal receipt is with \(session.name)."
        case .hasPermit: "\(session.name) already has the permit card"
        case .notSure: "Not sure"
        }
    }

    private func short(_ a: DemoSession.PermitAnswer) -> String {
        switch a {
        case .notApplied: "not applied yet"
        case .appliedWithReceipt: "submitted, has receipt"
        case .hasPermit: "has the permit"
        case .notSure: "not sure"
        }
    }
}

/// A compact, live view of what Sam can say, right under the decision. It marks what the last answer
/// added and removed (cause and effect); the full card with "Why this sentence?" is one tap away.
private struct CardPreview: View {
    let session: DemoSession
    let openFullCard: () -> Void

    var body: some View {
        let lines = session.phraseCard.sentences.filter { $0.topic != .closing }
        let change = session.lastChange
        NotebookCard {
            Label("What \(session.name) can say now", systemImage: "text.bubble").font(.headline).foregroundStyle(Color.sage)
            if lines.isEmpty {
                Text("Nothing is confirmed yet, so \(session.name) can still ask: “\(session.content.story.unsureAnswer)”")
            } else {
                ForEach(lines) { line in
                    let isNew = change.added.contains(line.text)
                    Label { Text(line.text).bold(isNew) } icon: {
                        Image(systemName: isNew ? "plus.circle.fill" : "circle.fill")
                            .foregroundStyle(isNew ? Color.sage : Color.inkSecondary.opacity(0.4))
                            .imageScale(isNew ? .medium : .small)
                    }
                    .accessibilityLabel(isNew ? "New: \(line.text)" : line.text)
                }
            }
            ForEach(change.removed, id: \.self) { line in
                Label { Text(line).strikethrough().foregroundStyle(Color.inkSecondary) } icon: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(Color.terracotta)
                }
                .accessibilityLabel("Removed: \(line)")
            }
            if change.isEmpty && session.taxCodeAnswer == .notSure || (change.isEmpty && session.permitAnswer == .notSure) {
                Text("“Not sure” adds nothing to the card. That keeps it honest.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            }
            Button("See the full card", systemImage: "rectangle.expand.vertical", action: openFullCard)
                .font(.subheadline).bold().frame(minHeight: 44)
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
                    Text(move.sourcedNote)
                    let sources = move.sourceIDs.compactMap(session.content.source)
                    Text("Source: " + sources.map(\.title).joined(separator: "; "))
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                    Label { Text(move.suggestion) } icon: { Image(systemName: "lightbulb") }
                        .font(.subheadline)
                    Text("Primo Passo suggests this; it is not a source's wording.")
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
                ForEach(story.creatorClosingParagraphs, id: \.self) { Text($0) }
            }
            Button("Replay the story", systemImage: "arrow.counterclockwise") { session.reset() }
                .font(.subheadline).frame(minHeight: 44)
        }
    }
}
