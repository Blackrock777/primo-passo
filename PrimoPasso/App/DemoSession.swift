import Foundation
import Observation

/// Which authored next move fits the demo student's confirmed facts. Pure and unit-tested.
/// The order matters: an existing tax code or an issued permit changes the advice more than anything else.
enum DemoBranch: String, CaseIterable, Sendable {
    case hasTaxCode = "has-tax-code"
    case issued
    case submitted
    case receiptAway = "receipt-away"
    case notApplied = "not-applied"
    case unsure

    /// `hasAssignedCode` must be an explicit answer ("Sam already has an assigned code").
    /// "Not a first request" alone does not mean a code was assigned.
    static func from(_ facts: SituationFacts, hasAssignedCode: Bool = false) -> DemoBranch {
        if hasAssignedCode && facts.firstTaxCodeRequest == false { return .hasTaxCode }
        if facts.permitIssued == true { return .issued }
        if facts.permitApplicationSubmitted == true {
            return facts.documents["permit-receipt"] == false ? .receiptAway : .submitted
        }
        if facts.permitApplicationSubmitted == false { return .notApplied }
        return .unsure
    }
}

/// Everything the three-minute story changes lives here, in memory, with its own store.
/// It has no reference to the personal store, so finishing the demo cannot mark real tasks done.
/// It reuses the same card builder, transitions and rehearsal engine as personal mode.
@MainActor @Observable
final class DemoSession {
    enum Chapter: Int, CaseIterable {
        case encounter, explain, rehearse, check, close

        var title: String {
            switch self {
            case .encounter: "Which paper is it?"
            case .explain: "Inside Sam’s folder"
            case .rehearse: "Take Sam’s place"
            case .check: "Catch the mix-up"
            case .close: "Sam’s next move"
            }
        }
        /// What the main button does next. Named, so "Continue" never hides what happens.
        var forwardLabel: String {
            switch self {
            case .encounter: "Open Sam’s folder"
            case .explain: "Try the conversation"
            case .rehearse: "Compare with a buddy"
            case .check: "Sam’s next move"
            case .close: "Start my journey"
            }
        }
        /// Design target for observed first-time use. Not a timer, and not evidence of completion time.
        var targetSeconds: Int {
            switch self {
            case .encounter: 20
            case .explain: 35
            case .rehearse: 45
            case .check: 25
            case .close: 25
            }
        }
    }

    /// The tax-code question in "Find Sam's explanation".
    enum TaxCodeAnswer: CaseIterable, Sendable { case firstRequest, alreadyHasOne, notSure }

    /// The permit question. Each answer is one authored situation; "Not sure" confirms nothing.
    enum PermitAnswer: CaseIterable, Sendable {
        case notApplied, appliedWithReceipt, receiptAway, hasPermit, notSure
    }

    let content: ContentPack
    let clock: AppClock
    let store: StateStore

    var chapter: Chapter = .encounter
    var practice = DeskCheck.practice
    var inspectedPaper: CounterPaper?
    private(set) var state: JourneyState
    private(set) var rehearsal: RehearsalState
    private var answeredTaxCode = false
    private var answeredPermit = false
    /// What the latest answer changed on the card, so the screen can show cause and effect.
    private(set) var lastChange = CardChange()
    var newSentences: Set<String> { Set(lastChange.added) }
    /// Set only by the explicit "already has an assigned code" answer.
    private var hasAssignedCode = false

    init(content: ContentPack, clock: AppClock = SystemClock(), store: StateStore = InMemoryStateStore()) {
        self.content = content
        self.clock = clock
        self.store = store
        self.state = DemoSession.initialState(clock: clock)
        self.rehearsal = RehearsalEngine.start(content.rehearsal)
    }

    /// The demo student is a PoliTO student on the supported route; dates are relative to today.
    static func initialState(clock: AppClock) -> JourneyState {
        var s = JourneyState()
        s.profile = StudentProfile(city: .turin, institution: .polito, situation: .nonEUStudyVisaD,
                                   stayLength: .moreThan90Days,
                                   arrivalDay: RomeTime.calendarDay(for: clock.now).adding(days: -2))
        return s
    }

    var name: String { content.story.demoStudentName }

    /// All facts in the sample folder. Changes go through the same transitions as personal mode.
    var facts: SituationFacts {
        get { state.facts }
        set { update { $0 = newValue } }
    }

    var phraseCard: PhraseCard { PhraseCardBuilder.build(facts: state.facts, library: content.phrases) }

    // MARK: Find the explanation

    /// Read back from the facts, so an edit is reflected in the selected answer.
    var taxCodeAnswer: TaxCodeAnswer? {
        switch state.facts.firstTaxCodeRequest {
        case true?: .firstRequest
        case false?: hasAssignedCode ? .alreadyHasOne : nil   // "No" alone is not "has a code"
        case nil: answeredTaxCode ? .notSure : nil
        }
    }

    var permitAnswer: PermitAnswer? {
        let f = state.facts, receipt = f.documents["permit-receipt"]
        if f.permitIssued == true { return .hasPermit }
        if f.permitApplicationSubmitted == true, f.permitIssued == false, let receipt {
            return receipt ? .appliedWithReceipt : .receiptAway
        }
        if f.permitApplicationSubmitted == false && receipt != true { return .notApplied }
        if f.permitApplicationSubmitted == nil && f.permitIssued == nil && answeredPermit { return .notSure }
        return nil
    }

    func answerTaxCode(_ answer: TaxCodeAnswer) {
        answeredTaxCode = true
        hasAssignedCode = answer == .alreadyHasOne
        update { f in
            f.firstTaxCodeRequest = switch answer { case .firstRequest: true; case .alreadyHasOne: false; case .notSure: nil }
        }
    }

    func answerPermit(_ answer: PermitAnswer) {
        answeredPermit = true
        update { f in
            switch answer {
            case .notApplied:
                f.permitApplicationSubmitted = false; f.permitIssued = nil; f.documents["permit-receipt"] = nil
            case .appliedWithReceipt, .receiptAway:
                f.permitApplicationSubmitted = true
                f.permitIssued = false
                f.documents["permit-receipt"] = answer == .appliedWithReceipt
            case .hasPermit:
                f.permitApplicationSubmitted = nil; f.permitIssued = true; f.documents["permit-receipt"] = nil
            case .notSure:
                f.permitApplicationSubmitted = nil; f.permitIssued = nil; f.documents["permit-receipt"] = nil
            }
        }
    }

    private func update(_ change: (inout SituationFacts) -> Void) {
        let before = phraseCard
        var f = state.facts
        change(&f)
        try? StateTransitions.setFacts(f, in: &state, content: content)
        if state.facts.firstTaxCodeRequest != false { hasAssignedCode = false }
        lastChange = CardChange(from: before, to: phraseCard)
        // A rehearsal started under other facts may now claim something untrue: start it again.
        rehearsal = RehearsalEngine.start(content.rehearsal)
        persist()
    }

    // MARK: Rehearse

    var honestChoices: [RehearsalChoice] {
        content.rehearsal.node(rehearsal.nodeID).map {
            RehearsalEngine.honestChoices($0, facts: state.facts, scene: content.rehearsal)
        } ?? []
    }

    func choose(_ choiceID: String) {
        // Only honest choices are offered; refuse anything else.
        guard honestChoices.contains(where: { $0.id == choiceID }),
              let next = RehearsalEngine.choose(choiceID, state: rehearsal, scene: content.rehearsal) else { return }
        rehearsal = next
    }

    /// The exchange has reached its last line, so moving on does not skip it.
    var rehearsalEnded: Bool { content.rehearsal.node(rehearsal.nodeID)?.ends ?? true }

    func rehearsalBack() { rehearsal = RehearsalEngine.back(rehearsal) }
    func restartRehearsal() { rehearsal = RehearsalEngine.start(content.rehearsal) }

    // MARK: Next move

    var branch: DemoBranch { DemoBranch.from(state.facts, hasAssignedCode: hasAssignedCode) }
    var move: DemoMove? { content.story.nextMoves[branch.rawValue] }

    /// The card sentences that answer the staff question, chosen by meaning.
    /// With nothing confirmed about the permit, the honest answer is a question.
    var permitAnswerSentences: [CardSentence] {
        let card = phraseCard
        let permit = card.sentences(about: [.permit])
        guard !permit.isEmpty else { return [] }
        let receipt = state.facts.documents["permit-receipt"] == true ? card.sentences(about: [.documents]) : []
        return permit + receipt
    }

    var permitAnswerText: String {
        let s = permitAnswerSentences
        return s.isEmpty ? content.story.unsureAnswer : s.map(\.text).joined(separator: " ")
    }

    var savedQuestions: [SavedQuestion] { state.savedQuestions }
    var supportQuestionSaved: Bool { move.map { m in state.savedQuestions.contains { $0.text == m.supportQuestion } } ?? false }

    func saveSupportQuestion() {
        guard let q = move?.supportQuestion, !supportQuestionSaved else { return }
        state.savedQuestions.append(SavedQuestion(id: UUID(), resourceID: SavedQuestion.ownQuestion, text: q))
        persist()
    }

    // MARK: Navigation

    func go(to c: Chapter) { chapter = c }
    func advance() {
        // The illustration is an exploration, never evidence. Seed the stated scenario
        // once, and preserve explicit edits (including “Not sure”) on a round trip.
        if chapter == .encounter, taxCodeAnswer == nil, permitAnswer == nil {
            answerTaxCode(.firstRequest)
            answerPermit(.appliedWithReceipt)
        }
        if let n = Chapter(rawValue: chapter.rawValue + 1) { go(to: n) }
    }
    func back() { if let p = Chapter(rawValue: chapter.rawValue - 1) { go(to: p) } }

    func reset() {
        chapter = .encounter
        practice = .practice
        inspectedPaper = nil
        state = DemoSession.initialState(clock: clock)
        rehearsal = RehearsalEngine.start(content.rehearsal)
        answeredTaxCode = false
        answeredPermit = false
        hasAssignedCode = false
        lastChange = CardChange()
        try? store.deleteAll()
    }

    private func persist() { try? store.save(state) }

    #if DEBUG
    /// Screenshot helper. `-demoBranch notApplied|appliedWithReceipt|hasPermit|notSure` picks the permit answer.
    func prefillForScreenshots(upTo chapter: Chapter) {
        let args = ProcessInfo.processInfo.arguments
        let permit: PermitAnswer = args.firstIndex(of: "-demoBranch").flatMap { i in
            i + 1 < args.count ? PermitAnswer.allCases.first { "\($0)" == args[i + 1] } : nil
        } ?? .appliedWithReceipt
        if chapter.rawValue >= Chapter.explain.rawValue {
            answerTaxCode(.firstRequest)
            answerPermit(permit)
        }
        if chapter.rawValue >= Chapter.rehearse.rawValue, let first = honestChoices.first {
            choose(first.id)
        }
        if chapter.rawValue >= Chapter.close.rawValue { saveSupportQuestion() }
        go(to: chapter)
    }
    #endif
}

/// The difference an answer made to the card's own sentences (the closing question never changes).
struct CardChange: Equatable, Sendable {
    var added: [String] = []
    var removed: [String] = []

    init() {}
    init(from old: PhraseCard, to new: PhraseCard) {
        let before = old.sentences.filter { $0.topic != .closing }.map(\.text)
        let after = new.sentences.filter { $0.topic != .closing }.map(\.text)
        added = after.filter { !before.contains($0) }
        removed = before.filter { !after.contains($0) }
    }

    var isEmpty: Bool { added.isEmpty && removed.isEmpty }

    /// A short VoiceOver announcement of what changed, not the whole card.
    var announcement: String {
        var parts: [String] = []
        if !added.isEmpty { parts.append("Card now says: " + added.joined(separator: " ")) }
        if !removed.isEmpty { parts.append("No longer says: " + removed.joined(separator: " ")) }
        return parts.isEmpty ? "Nothing changed on the card." : parts.joined(separator: " ")
    }
}
