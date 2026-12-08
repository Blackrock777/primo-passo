import Foundation
import Observation

/// Everything the three-minute story changes lives here, in memory, with its own store.
/// It has no reference to the personal store, so finishing the demo cannot mark real tasks done.
@MainActor @Observable
final class DemoSession {
    enum Chapter: Int, CaseIterable {
        case moment, words, prepare, remember, people, reflection

        var title: String {
            switch self {
            case .moment: "The moment"
            case .words: "Find the words"
            case .prepare: "Prepare"
            case .remember: "Remember the next step"
            case .people: "Find your people"
            case .reflection: "Reflection"
            }
        }
    }

    let content: ContentPack
    let clock: AppClock
    let store: StateStore

    var chapter: Chapter = .moment
    var facts = PhraseFacts()
    var checklist: [String: Bool] = [:]
    var permitPreparationRevealed = false
    var sampleAppointment: Appointment?
    var savedQuestions: [SavedQuestion] = []

    init(content: ContentPack, clock: AppClock = SystemClock(), store: StateStore = InMemoryStateStore()) {
        self.content = content
        self.clock = clock
        self.store = store
    }

    /// The demo student is a PoliTO student on the supported route; dates are relative to today.
    var demoProfile: StudentProfile {
        StudentProfile(city: .turin, institution: .polito, situation: .nonEUStudyVisaD,
                       stayLength: .moreThan90Days,
                       arrivalDay: RomeTime.calendarDay(for: clock.now).adding(days: -2),
                       hasOfficialTaxCode: false, permitStage: .notStarted,
                       healthCover: .preparing, accommodation: .temporary)
    }

    var phraseCard: PhraseCard { PhraseCardBuilder.build(facts: facts, library: content.phrases) }

    var checklistTask: JourneyTask? { content.tasks.first { $0.id == content.story.demoChecklistTaskID } }

    var missingItems: [ChecklistItem] {
        (checklistTask?.whatToBring ?? []).filter { checklist[$0.id] == false }
    }

    var nextActionPlan: NextActionPlan {
        let progress = ["tax-code": TaskProgress(status: .preparing, checklist: checklist)]
        return JourneyEngine(content: content).plan(profile: demoProfile, progress: progress,
                                                    appointments: sampleAppointment.map { [$0] } ?? [],
                                                    clock: clock)
    }

    func go(to c: Chapter) { chapter = c; persist() }
    func advance() { if let n = Chapter(rawValue: chapter.rawValue + 1) { go(to: n) } }
    func back() { if let p = Chapter(rawValue: chapter.rawValue - 1) { go(to: p) } }

    func toggleDocument(_ id: String) {
        if let i = facts.documentIDs.firstIndex(of: id) { facts.documentIDs.remove(at: i) }
        else { facts.documentIDs.append(id) }
    }

    func setChecklist(_ itemID: String, have: Bool) {
        checklist[itemID] = have
        persist()
    }

    /// Fictional appointment three days from now at 10:30 Italy time. Never a real booking,
    /// never a system notification.
    func saveSampleAppointment() {
        let day = RomeTime.calendarDay(for: clock.now).adding(days: 3)
        sampleAppointment = Appointment(id: UUID(), title: content.story.demoAppointmentTitle,
                                        place: content.story.demoAppointmentPlace, taskID: "tax-code",
                                        day: day, hour: 10, minute: 30, isSample: true,
                                        reminders: [.dayBeforeEvening, .morningOf])
        persist()
    }

    func saveQuestion(_ text: String, resourceID: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !savedQuestions.contains(where: { $0.text == trimmed }) else { return }
        savedQuestions.append(SavedQuestion(id: UUID(), resourceID: resourceID, text: trimmed))
        persist()
    }

    func reset() {
        chapter = .moment
        facts = PhraseFacts()
        checklist = [:]
        permitPreparationRevealed = false
        sampleAppointment = nil
        savedQuestions = []
        try? store.deleteAll()
    }

    private func persist() {
        var progress: [String: TaskProgress] = [:]
        if !checklist.isEmpty { progress["tax-code"] = TaskProgress(status: .preparing, checklist: checklist) }
        try? store.save(JourneyState(profile: demoProfile, progress: progress,
                                     appointments: sampleAppointment.map { [$0] } ?? [],
                                     savedQuestions: savedQuestions))
    }
}
