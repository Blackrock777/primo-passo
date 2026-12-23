import SwiftUI

@main
struct PrimoPassoApp: App {
    @State private var model = makeModel()

    private static func makeModel() -> AppModel {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-temporaryJourney") || args.contains("-seedPersonal") {
            return AppModel(personalStore: InMemoryStateStore())
        }
        #endif
        return AppModel()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, RomeTime.displayLocale)
                .environment(\.timeZone, RomeTime.timeZone)
                .tint(.azzurro)
        }
    }
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
}

@MainActor @Observable
final class AppModel {
    enum Mode { case launch, story, journey }

    enum StoreHealth: Equatable {
        case ok
        /// Saved by a newer app version. Nothing is written until the student decides.
        case newerVersionLocked(Int)
        /// Could not be read or moved aside. Nothing is written until the student decides.
        case unavailable(String)
    }

    let content: ContentRepository?
    let loadError: String?
    let clock: AppClock
    let personalStore: StateStore
    let reminders: ReminderService
    private(set) var personal = JourneyState()
    private(set) var storeHealth: StoreHealth = .ok
    var notice: AppNotice?
    /// Reminder changes are queued behind a system call that has not answered yet. Shown on Today.
    private(set) var remindersWaiting = false
    /// Chosen reminders that are not scheduled (e.g. the app closed before they were added) and
    /// need the student's go-ahead. Shown on Today with "Set them now".
    private(set) var remindersNeedRetry = false
    private var queueObserver: Task<Void, Never>?
    var mode: Mode = .launch
    var demo: DemoSession?

    init(personalStore: StateStore = FileStateStore.personalDefault(),
         scheduler: NotificationScheduler? = nil,
         clock: AppClock = SystemClock(),
         contentBundle: Bundle = .main) {
        self.personalStore = personalStore
        self.clock = clock
        self.reminders = ReminderService(scheduler: scheduler ?? SystemNotificationScheduler(), clock: clock)
        do {
            content = try ContentRepository.loadBundled(bundle: contentBundle); loadError = nil
        } catch {
            content = nil; loadError = String(describing: error)
        }
        loadPersonal()
        #if DEBUG
        applyScreenshotArguments()
        #endif
    }

    private func loadPersonal() {
        do {
            var loaded = try personalStore.load()
            if StateRepair.repairOrphanFollowUps(&loaded) {
                try? personalStore.save(loaded)   // best effort; the repair is applied again next launch if not saved
            }
            personal = loaded
            storeHealth = .ok
        } catch StoreError.newerSchema(let v) {
            personal = JourneyState()
            storeHealth = .newerVersionLocked(v)
        } catch StoreError.recoveredFromUnreadableFile(let name) {
            personal = JourneyState()
            storeHealth = .ok
            notice = AppNotice(title: "Your saved data could not be read",
                               message: "It was kept as \"\(name)\" on this device and you are starting fresh. Delete my local data removes it.")
        } catch {
            personal = JourneyState()
            storeHealth = .unavailable(String(describing: error))
        }
    }

    var engine: JourneyEngine? { content.map { JourneyEngine(content: $0.pack) } }
    var route: Route { JourneyEngine.route(for: personal) }
    var taskAccess: TaskAccess { TaskAccess.forRoute(route) }
    var canWrite: Bool { storeHealth == .ok }

    var lockedMessage: String {
        switch storeHealth {
        case .ok: ""
        case .newerVersionLocked(let v):
            "Your saved journey was made by a newer version of Primo Passo (format \(v)). It has not been changed. Update the app, or choose \"Start fresh\" to keep that file aside and begin again."
        case .unavailable(let why):
            "Your saved journey could not be opened, so nothing will be saved until you decide what to do. (\(why))"
        }
    }

    // MARK: Writing personal state

    /// Applies a change and saves it. The in-memory state changes only if the save succeeded.
    @discardableResult
    func commit(_ change: (inout JourneyState) throws -> Void) -> Bool {
        guard canWrite else {
            notice = AppNotice(title: "Not saved", message: lockedMessage)
            return false
        }
        var draft = personal
        do { try change(&draft) } catch {
            notice = AppNotice(title: "That change is not possible", message: String(describing: error))
            return false
        }
        do {
            try personalStore.save(draft)
            personal = draft
            return true
        } catch {
            notice = AppNotice(title: "Couldn't save",
                               message: "Your change was not saved and has been undone. Try again. (\(error))")
            return false
        }
    }

    /// Explicit recovery: keeps the unreadable/newer file's bytes aside and starts a fresh journey.
    func startFreshKeepingOldFile() {
        do {
            let name = try personalStore.preserveCurrentFile(reason: "kept")
            personal = JourneyState()
            storeHealth = .ok
            notice = AppNotice(title: "Started fresh",
                               message: name.map { "Your previous file was kept as \"\($0)\"." } ?? "There was no previous file to keep.")
        } catch {
            notice = AppNotice(title: "Couldn't start fresh",
                               message: "The previous file could not be kept aside, so nothing was changed. (\(error))")
        }
    }

    func deletePersonalData() async -> Bool {
        do {
            try personalStore.deleteAll()
        } catch {
            notice = AppNotice(title: "Couldn't delete", message: "Your data is still on this device. Try again. (\(error))")
            return false
        }
        // Clear memory before any suspension point, so a save that runs while reminders are being
        // removed starts from the empty state and cannot write the deleted data back.
        let removed = personal.appointments
        personal = JourneyState()
        storeHealth = .ok
        for a in removed { reminders.cancel(a.id) }
        let cleaned = await reminders.reconcile { [weak self] in self?.personal.appointments ?? [] } != .waiting
        remindersNeedRetry = false
        let reminderNote = cleaned ? ""
            : " Removing their scheduled reminders is waiting for the system. It finishes on its own, or the next time you open the app."
        notice = AppNotice(title: "Deleted",
                           message: "Your answers, progress, appointments, notes and recovery copies were removed from this device." + reminderNote)
        if !cleaned { watchReminderQueue() }
        return true
    }

    /// At launch: removes reminders nobody wants, and re-adds chosen ones that an interrupted add or
    /// edit left missing or out of date, if permission was already given. Never prompts.
    /// Recovery depends on the system answering; if it does not, `remindersWaiting` says so.
    func reconcileReminders() async {
        guard canWrite else { return }
        apply(await reminders.reconcile(current: { [weak self] in self?.personal.appointments ?? [] }, restore: true))
    }

    /// "Set them now": the student asked, so scheduling may show the permission prompt.
    func retryReminders() async {
        for a in personal.appointments where !a.isSample && !reminders.plannedReminders(for: a).isEmpty {
            if await reminders.sync(a) == .delayed { watchReminderQueue(); return }
        }
        apply(await reminders.reconcile(current: { [weak self] in self?.personal.appointments ?? [] }, restore: true))
    }

    private func apply(_ repair: ReminderRepair) {
        switch repair {
        case .done, .notificationsOff: remindersNeedRetry = false
        case .needsRetry: remindersNeedRetry = true
        case .waiting: watchReminderQueue()
        }
    }

    /// Shows `remindersWaiting` while queued reminder work is stuck behind the system, and clears it
    /// when the queue has drained. One observer at a time, however many changes are queued.
    func watchReminderQueue() {
        guard queueObserver == nil else { return }
        queueObserver = Task { [weak self] in
            guard let self else { return }
            if !(await reminders.settled()) {
                remindersWaiting = true
                await reminders.drained()
                remindersWaiting = false
            }
            queueObserver = nil
        }
    }

    // MARK: Profile, facts, tasks

    func updateProfile(_ profile: StudentProfile, answers: ProgressAnswers) -> Bool {
        guard let pack = content?.pack else { return false }
        return commitJourney { s in
            s.profile = profile
            // Progress answers describe pilot-route tasks; they are only recorded when those tasks apply.
            if JourneyEngine.route(for: s) == .supportedPilot {
                try StateTransitions.alignProgressWithFacts(&s, content: pack)
                try answers.apply(to: &s, content: pack)
            }
        }
    }

    /// Card facts go through the same transitions as task statuses, so the card and My Journey agree.
    func updateFacts(_ facts: SituationFacts) -> Bool {
        guard let pack = content?.pack else { return false }
        return commitJourney { try StateTransitions.setFacts(facts, in: &$0, content: pack) }
    }

    /// Every change that can set task statuses goes through here, so the reminder consequence is the
    /// same whichever screen made it: an appointment for a step that is now done or not applicable
    /// stops reminding. (Its record stays.)
    private func commitJourney(_ change: (inout JourneyState) throws -> Void) -> Bool {
        var cancelled: [UUID] = []
        let ok = commit { s in
            let before = s
            try change(&s)
            cancelled = Self.clearRemindersForNewlyFinishedTasks(&s, before: before)
        }
        if ok && !cancelled.isEmpty { cancelled.forEach(reminders.cancel); watchReminderQueue() }
        return ok
    }

    /// Only steps that became done or not applicable in this change: a reminder the student chose
    /// later for an already-finished step is their decision and is left alone.
    static func clearRemindersForNewlyFinishedTasks(_ s: inout JourneyState, before: JourneyState) -> [UUID] {
        let finished: Set<TaskStatus> = [.completed, .notApplicable]
        var cancelled: [UUID] = []
        for i in s.appointments.indices {
            guard let task = s.appointments[i].taskID, !s.appointments[i].reminders.isEmpty,
                  let now = s.status(of: task), finished.contains(now),
                  before.status(of: task).map({ !finished.contains($0) }) ?? true else { continue }
            s.appointments[i].reminders = []
            cancelled.append(s.appointments[i].id)
        }
        return cancelled
    }

    @discardableResult
    func setStatus(_ status: TaskStatus?, for taskID: String) -> Bool {
        guard let pack = content?.pack else { return false }
        guard taskAccess == .personal else {
            notice = AppNotice(title: "Reference only", message: "This step is background reading for your situation, so it cannot be tracked here.")
            return false
        }
        return commitJourney { try StateTransitions.setStatus(status, for: taskID, in: &$0, content: pack) }
    }

    @discardableResult
    func setHas(_ have: Bool?, item: ChecklistItem, taskID: String) -> Bool {
        guard taskAccess == .personal else {
            notice = AppNotice(title: "Reference only", message: "This checklist is background reading for your situation.")
            return false
        }
        return commit { StateTransitions.setHas(have, item: item, taskID: taskID, in: &$0) }
    }

    // MARK: Appointments

    /// Records (never books) an appointment, then replaces its reminders.
    /// Returns nil if the appointment was not saved.
    func saveAppointment(_ appt: Appointment) async -> ReminderOutcome? {
        switch appt.resolution {
        case .nonexistent:
            notice = AppNotice(title: "That time does not exist", message: "Clocks in Italy go forward that night, so this time never happens. Check your confirmation.")
            return nil
        case .invalid:
            notice = AppNotice(title: "Check the date", message: "That date or time is not valid.")
            return nil
        default: break
        }
        var stored = appt
        stored.isSample = false
        guard commit({ s in
            if let i = s.appointments.firstIndex(where: { $0.id == stored.id }) { s.appointments[i] = stored }
            else { s.appointments.append(stored) }
        }) else { return nil }
        let outcome = await reminders.sync(stored)
        if outcome == .delayed { watchReminderQueue() }
        return outcome
    }

    /// What happens to a "come back" instruction whose recorded appointment is deleted.
    enum FollowUpOnDelete {
        /// The visit still has to happen: ask for the new date again (the default).
        case recordAgain
        /// The follow-up is no longer needed: keep the instruction done.
        case noLongerNeeded
    }

    /// The "come back" instruction this appointment was recorded for, if any.
    func followUpInstruction(for appointmentID: UUID) -> StaffInstruction? {
        personal.instructions.first { $0.kind == .attendAppointment && $0.followUpAppointmentID == appointmentID }
    }

    @discardableResult
    func deleteAppointment(_ id: UUID, followUp: FollowUpOnDelete = .recordAgain) -> Bool {
        guard commit({ s in
            s.appointments.removeAll { $0.id == id }
            // Never leave an instruction pointing at an appointment that no longer exists.
            for i in s.instructions.indices where s.instructions[i].followUpAppointmentID == id {
                s.instructions[i].followUpAppointmentID = nil
                s.instructions[i].resolved = followUp == .noLongerNeeded
            }
            for i in s.instructions.indices where s.instructions[i].forAppointmentID == id {
                s.instructions[i].forAppointmentID = nil   // still to bring, no longer tied to that visit
            }
        }) else { return false }
        reminders.cancel(id)
        watchReminderQueue()
        return true
    }

    // MARK: After the visit, questions

    @discardableResult
    func addInstruction(_ kind: StaffInstruction.Kind, detail: String, documentID: String? = nil, taskID: String? = nil,
                        prepareBy: CalendarDay? = nil, forAppointmentID: UUID? = nil) -> UUID? {
        let item = StaffInstruction(id: UUID(), kind: kind, detail: detail.trimmingCharacters(in: .whitespacesAndNewlines),
                                    taskID: taskID, documentID: kind == .bringDocument ? documentID : nil,
                                    recordedOn: RomeTime.calendarDay(for: clock.now), resolved: false,
                                    forAppointmentID: kind == .bringDocument ? forAppointmentID : nil,
                                    prepareBy: kind == .bringDocument ? prepareBy : nil)
        return commit { $0.instructions.append(item) } ? item.id : nil
    }

    /// Reopening a "come back" instruction means "I need to record this again": its link is cleared,
    /// so Today asks for the date. The appointment recorded earlier stays in the list.
    @discardableResult
    func setInstructionResolved(_ id: UUID, _ resolved: Bool) -> Bool {
        commit { s in
            guard let i = s.instructions.firstIndex(where: { $0.id == id }) else { return }
            s.instructions[i].resolved = resolved
            s.instructions[i].recordedAppointmentMissing = nil   // the student has decided
            if !resolved && s.instructions[i].kind == .attendAppointment { s.instructions[i].followUpAppointmentID = nil }
        }
    }

    @discardableResult
    func deleteInstruction(_ id: UUID) -> Bool { commit { $0.instructions.removeAll { $0.id == id } } }

    /// The fields the instruction editor owns. Everything else (done, follow-up link, kind,
    /// recorded date) is read from the stored instruction at save time, so an editor opened
    /// earlier can never undo a change made since.
    struct InstructionEdit: Equatable {
        var detail: String
        var documentID: String?
        var prepareBy: CalendarDay?
        var forAppointmentID: UUID?

        init(detail: String, documentID: String?, prepareBy: CalendarDay?, forAppointmentID: UUID?) {
            self.detail = detail; self.documentID = documentID; self.prepareBy = prepareBy; self.forAppointmentID = forAppointmentID
        }
        init(_ i: StaffInstruction) {
            self.init(detail: i.detail, documentID: i.documentID, prepareBy: i.prepareBy, forAppointmentID: i.forAppointmentID)
        }
    }

    @discardableResult
    func editInstruction(_ id: UUID, _ edit: InstructionEdit) -> Bool {
        commit { s in
            guard let i = s.instructions.firstIndex(where: { $0.id == id }) else { return }
            s.instructions[i].detail = edit.detail.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.instructions[i].kind == .bringDocument {
                s.instructions[i].documentID = edit.documentID
                s.instructions[i].prepareBy = edit.prepareBy
                s.instructions[i].forAppointmentID = edit.forAppointmentID.flatMap { a in
                    s.appointments.contains { $0.id == a } ? a : nil
                }
            }
        }
    }

    /// "Come back for an appointment" is acted on once the student records that appointment.
    @discardableResult
    func linkFollowUp(instructionID: UUID, appointmentID: UUID) -> Bool {
        guard personal.instructions.contains(where: { $0.id == instructionID }),
              personal.appointments.contains(where: { $0.id == appointmentID }) else { return false }
        return commit { s in
            guard let i = s.instructions.firstIndex(where: { $0.id == instructionID }),
                  s.appointments.contains(where: { $0.id == appointmentID }) else { return }
            s.instructions[i].followUpAppointmentID = appointmentID
            s.instructions[i].resolved = true
            s.instructions[i].recordedAppointmentMissing = nil
        }
    }

    @discardableResult
    func saveQuestion(_ text: String, resourceID: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if personal.savedQuestions.contains(where: { $0.text == trimmed }) { return true }
        return commit { $0.savedQuestions.append(SavedQuestion(id: UUID(), resourceID: resourceID, text: trimmed)) }
    }

    @discardableResult
    func deleteQuestion(_ id: UUID) -> Bool { commit { $0.savedQuestions.removeAll { $0.id == id } } }

    // MARK: Modes

    func startStory() {
        guard let content else { return }
        // A fresh, isolated in-memory session every time. It never receives the personal store.
        demo = DemoSession(content: content.pack, clock: clock)
        mode = .story
    }

    func startJourney() { demo = nil; mode = .journey }
    func returnToLaunch() { mode = .launch; demo = nil }

    #if DEBUG
    /// Screenshot helper: `-demoChapter N` opens the story at chapter N with sample answers.
    private func applyScreenshotArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-seedPersonal"), personalStore is InMemoryStateStore { seedForScreenshots(); startJourney(); return }
        if args.contains("-openJourney") { startJourney(); return }
        guard let i = args.firstIndex(of: "-demoChapter"), i + 1 < args.count, let n = Int(args[i + 1]),
              let chapter = DemoSession.Chapter(rawValue: n) else { return }
        startStory()
        demo?.prefillForScreenshots(upTo: chapter)
    }

    /// Fictional student with a visit in nine days. Always use an isolated store.
    private func seedForScreenshots() {
        let now = RomeTime.calendarDay(for: clock.now)
        let visit = Appointment(id: UUID(), title: "Revenue Agency office", place: "", taskID: "tax-code",
                                day: now.adding(days: 9), hour: 9, minute: 30, isSample: false, reminders: [])
        _ = commit { s in
            s = JourneyState()
            s.profile = StudentProfile(city: .turin, institution: .polito, situation: .nonEUStudyVisaD,
                                       stayLength: .moreThan90Days, arrivalDay: now.adding(days: -3))
            s.facts = SituationFacts(newlyArrived: true, firstTaxCodeRequest: true, permitApplicationSubmitted: false)
            s.facts.documents["passport"] = true
            s.appointments = [visit]
        }
        _ = addInstruction(.bringDocument, detail: "a copy of the visa page", documentID: "visa",
                           prepareBy: now.adding(days: 2), forAppointmentID: visit.id)
    }
    #endif
}
