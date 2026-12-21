import SwiftUI

/// The three-minute story: one counter encounter, start to finish.
/// Identify a paper, change one fact, rehearse, choose a next move, then face the other person.
struct StoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocused: Bool
    let session: DemoSession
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
                        if typeSize >= .xxLarge {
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
                .onChange(of: session.rehearsal.nodeID) {
                    if session.chapter == .rehearse { proxy.scrollTo("top", anchor: .top) }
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
            .safeAreaBar(edge: .bottom) { if typeSize < .xxLarge { footer } }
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
            HStack(spacing: Theme.Spacing.small) {
                ForEach(DemoSession.Chapter.allCases, id: \.self) { stop in
                    Capsule()
                        .fill(stop.rawValue <= session.chapter.rawValue ? Color.sage : Color.ink.opacity(0.14))
                        .frame(height: 5)
                }
                Text("\(session.chapter.rawValue + 1) / \(chapterCount)")
                    .font(.caption.monospacedDigit().bold()).foregroundStyle(Color.inkSecondary)
            }
            .accessibilityHidden(true)
            Text(session.chapter.title)
                .font(.system(.title, design: .serif, weight: .bold))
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
                    .labelStyle(.iconOnly)
                    .accessibilityLabel("Back")
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.ink)
                }
                if followsRehearsal {
                    // While the exchange is under way, its own choices are the main action. Skipping stays possible.
                    Button(action: forward) {
                        Label("Skip practice", systemImage: "forward")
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
                Button(action: forward) { Text("Skip practice").multilineTextAlignment(.center) }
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
    var body: some View {
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            SpeechBubble(speaker: "Tax office · Turin", text: story.momentStaffLine)
            Text("Sam came for a first tax code. Yesterday, Sam mailed the permit kit and got a piece of paper back. The permit hasn’t arrived.")
            Text("Tap what the post office gave Sam.")
                .font(.headline)
            PaperPicker(selected: session.inspectedPaper) { session.inspectedPaper = $0 }
            if let paper = session.inspectedPaper, let term = session.content.term(paper.id) {
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    Text(paper.storyClue).font(.headline).foregroundStyle(Color.sage)
                    Text(term.plain).font(.subheadline)
                }
                .accessibilityElement(children: .combine)
            }
            DisclosureGroup("The story behind this scene") {
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Text(story.sceneLabel).font(.footnote).foregroundStyle(Color.inkSecondary)
                    ForEach(story.creatorOpeningParagraphs, id: \.self) { Text($0) }
                    Text(story.momentReconstructionNote).font(.footnote).foregroundStyle(Color.inkSecondary)
                }
                .padding(.top, Theme.Spacing.small)
            }
            .frame(minHeight: 44)
        }
        .onChange(of: session.inspectedPaper) {
            if let paper = session.inspectedPaper, let term = session.content.term(paper.id) {
                AccessibilityNotification.Announcement(paper.storyClue + " " + term.plain).post()
            }
        }
    }
}

// MARK: - 2. Try changing one fact (~35 s)

private struct ExplainChapter: View {
    let session: DemoSession
    @State private var editing = false
    @State private var fullCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            Text(session.content.story.demoStudentDescription)
                .foregroundStyle(Color.inkSecondary)
            if session.permitAnswer == .appliedWithReceipt || session.permitAnswer == .receiptAway {
                ReceiptExperiment(session: session)
            }
            CardPreview(session: session) { fullCard = true }
            DisclosureGroup("Try a different situation", isExpanded: $editing) {
                VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                    Text(session.content.story.explainIntro).font(.subheadline)
                    QuestionCard(number: 1, question: "First tax-code request?") {
                        ChoiceList(options: DemoSession.TaxCodeAnswer.allCases.map { ($0, label($0)) },
                                   selection: session.taxCodeAnswer, label: "First tax-code request") {
                            session.answerTaxCode($0)
                        }
                    }
                    QuestionCard(number: 2, question: "Where is Sam with the permit?") {
                        ChoiceList(options: DemoSession.PermitAnswer.allCases.map { ($0, label($0)) },
                                   selection: session.permitAnswer, label: "Residence permit") {
                            session.answerPermit($0)
                        }
                    }
                    Button("See the updated card") { fullCard = true }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, Theme.Spacing.medium)
            }
            .frame(minHeight: 44)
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
    }

    private func label(_ a: DemoSession.TaxCodeAnswer) -> String {
        switch a {
        case .firstRequest: "Yes, it is the first request"
        case .alreadyHasOne: "No, \(session.name) already has an assigned code"
        case .notSure: "Not sure"
        }
    }

    private func label(_ answer: DemoSession.PermitAnswer) -> String {
        switch answer {
        case .notApplied: "Hasn’t applied yet"
        case .appliedWithReceipt: "Waiting for the permit, carrying the receipt"
        case .receiptAway: "Waiting for the permit, receipt at home"
        case .hasPermit: "Has the permit card"
        case .notSure: "Not sure"
        }
    }
}

/// One variable changes. Submission stays true even when the receipt is at home.
private struct ReceiptExperiment: View {
    let session: DemoSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let away = session.permitAnswer == .receiptAway
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            Text("Sam applied and is waiting. Where’s the receipt?").font(.headline)
            ChoiceList(options: [(DemoSession.PermitAnswer.appliedWithReceipt, "In Sam’s bag"),
                                 (.receiptAway, "Left at home")],
                       selection: session.permitAnswer, label: "Receipt location") { answer in
                guard answer != session.permitAnswer else { return }
                withAnimation(reduceMotion ? nil : .snappy) { session.answerPermit(answer) }
            }
            Label(away ? "Sam can still say “I applied.” Only the line about carrying the receipt disappears."
                       : "Try leaving it at home. Watch which sentence changes.",
                  systemImage: away ? "house" : "bag")
                .font(.subheadline).foregroundStyle(Color.inkSecondary)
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

// MARK: - 3. Rehearse (~45 s)

private struct RehearseChapter: View {
    let session: DemoSession
    var body: some View {
        let scene = session.content.rehearsal
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            Text("Answer as Sam. It’s OK to ask for clarification.")
                .foregroundStyle(Color.inkSecondary)
            RehearsalView(pack: session.content, state: session.rehearsal, factsApplied: true,
                          honestFacts: session.facts,
                          choose: { session.choose($0) },
                          back: { session.rehearsalBack() },
                          restart: { session.restartRehearsal() },
                          applyFacts: {})
            Text(scene.disclaimer).font(.footnote).foregroundStyle(Color.inkSecondary)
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
                    Label("Primo Passo suggests", systemImage: "lightbulb").font(.subheadline.bold())
                    Text(move.suggestion)
                    DisclosureGroup("Why this step?") {
                        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                            Text(move.sourcedNote)
                            ForEach(move.sourceIDs.compactMap(session.content.source)) { source in
                                SourceRow(source: source)
                            }
                        }
                        .padding(.top, Theme.Spacing.small)
                    }
                    .frame(minHeight: 44)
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
            PracticeDeskButton()
            SpeechBubble(speaker: "\(session.name) shows the card", text: session.permitAnswerText, tint: .sage)
            SpeechBubble(speaker: "Office staff", text: story.bookendStaffLine)
            if let move = session.move {
                Label(move.action, systemImage: "arrow.right.circle.fill")
                    .font(.headline).foregroundStyle(Color.sage)
                if session.supportQuestionSaved {
                    Label(move.supportQuestion, systemImage: "bookmark.fill")
                    Text("Saved for this practice only. Your own journey stays separate.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            }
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
