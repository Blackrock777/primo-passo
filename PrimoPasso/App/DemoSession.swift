import Foundation
import Observation

/// Everything the three-minute story changes lives here, in memory, with its own store.
/// It has no reference to the personal store, so finishing the demo cannot mark real tasks done.
/// It reuses the same card builder, transitions and engine as personal mode.
@MainActor @Observable
final class DemoSession {
    enum Chapter: Int, CaseIterable {
        case moment, words, rehearse, prepare, support, reflection

        var title: String {
            switch self {
            case .moment: "The moment"
            case .words: "Find the words"
            case .rehearse: "Rehearse the counter"
            case .prepare: "Prepare"
            case .support: "Find your people"
            case .reflection: "Your next move"
            }
        }
        /// Product pacing target, not a timer.
        var targetSeconds: Int {
            switch self {
            case .moment: 25
            case .words: 35
            case .rehearse: 40
            case .prepare: 25
            case .support: 25
            case .reflection: 20
            }
        }
    }

    let content: ContentPack
    let clock: AppClock
    let store: StateStore

    var chapter: Chapter = .moment
    private(set) var state: JourneyState
    var rehearsal: RehearsalState
    var rehearsalFactsApplied = false
    var permitPreparationRevealed = false
    /// Glossary terms the judge has decoded in the opening scene.
    var decodedTerms: Set<String> = []
    var sampleAppointment: Appointment? { state.appointments.first }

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
        s.progress["tax-code"] = TaskProgress(status: .preparing)
        return s
    }

    var facts: SituationFacts {
        get { state.facts }
        set { state.facts = newValue; persist() }
    }

    var phraseCard: PhraseCard { PhraseCardBuilder.build(facts: state.facts, library: content.phrases) }
    var checklistTask: JourneyTask? { content.task(content.story.demoChecklistTaskID) }

    func has(_ item: ChecklistItem) -> Bool? {
        guard let t = checklistTask else { return nil }
        return JourneyEngine.has(item, taskID: t.id, in: state)
    }

    var missingItems: [ChecklistItem] { (checklistTask?.whatToBring ?? []).filter { has($0) == false } }

    var nextActionPlan: NextActionPlan { JourneyEngine(content: content).plan(state: state, clock: clock) }

    func go(to c: Chapter) { chapter = c }
    func advance() { if let n = Chapter(rawValue: chapter.rawValue + 1) { go(to: n) } }
    func back() { if let p = Chapter(rawValue: chapter.rawValue - 1) { go(to: p) } }

    func setHas(_ have: Bool?, item: ChecklistItem) {
        guard let t = checklistTask else { return }
        StateTransitions.setHas(have, item: item, taskID: t.id, in: &state)
        persist()
    }

    // MARK: Rehearsal

    func choose(_ choiceID: String) {
        if let next = RehearsalEngine.choose(choiceID, state: rehearsal, scene: content.rehearsal) {
            rehearsal = next
            rehearsalFactsApplied = false
        }
    }

    func rehearsalBack() { rehearsal = RehearsalEngine.back(rehearsal); rehearsalFactsApplied = false }

    func restartRehearsal() { rehearsal = RehearsalEngine.start(content.rehearsal); rehearsalFactsApplied = false }

    /// The student explicitly confirms the facts their rehearsal answers proposed.
    func applyRehearsalFacts() {
        state.facts.apply(rehearsal.proposed)
        rehearsalFactsApplied = true
        persist()
    }

    // MARK: Support

    /// Fictional appointment three days from now at 10:30 Italy time. Never a real booking,
    /// never a system notification.
    func saveSampleAppointment() {
        let day = RomeTime.calendarDay(for: clock.now).adding(days: 3)
        state.appointments = [Appointment(id: UUID(), title: content.story.demoAppointmentTitle,
                                          place: content.story.demoAppointmentPlace, taskID: "tax-code",
                                          day: day, hour: 10, minute: 30, isSample: true,
                                          reminders: [.dayBeforeEvening, .morningOf])]
        persist()
    }

    var savedQuestions: [SavedQuestion] { state.savedQuestions }

    func saveQuestion(_ text: String, resourceID: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !state.savedQuestions.contains(where: { $0.text == trimmed }) else { return }
        state.savedQuestions.append(SavedQuestion(id: UUID(), resourceID: resourceID, text: trimmed))
        persist()
    }

    func reset() {
        chapter = .moment
        state = DemoSession.initialState(clock: clock)
        rehearsal = RehearsalEngine.start(content.rehearsal)
        rehearsalFactsApplied = false
        permitPreparationRevealed = false
        decodedTerms = []
        try? store.deleteAll()
    }

    private func persist() { try? store.save(state) }

    #if DEBUG
    func prefillForScreenshots(upTo chapter: Chapter) {
        if ProcessInfo.processInfo.arguments.contains("-decodeOne") { decodedTerms = [content.story.momentTermIDs[0]] }
        state.facts = SituationFacts(newlyArrived: true, firstTaxCodeRequest: true, permitIssued: false,
                                     documents: ["passport": true, "visa": true])
        if chapter.rawValue >= Chapter.rehearse.rawValue {
            choose("unsure")
        }
        if chapter.rawValue >= Chapter.prepare.rawValue {
            if let form = checklistTask?.whatToBring.first(where: { $0.id == "tc-form" }) { setHas(false, item: form) }
            permitPreparationRevealed = true
        }
        if chapter.rawValue >= Chapter.support.rawValue {
            saveSampleAppointment()
            saveQuestion("How did you request your first tax code?", resourceID: "pisa")
        }
        go(to: chapter)
    }
    #endif
}
