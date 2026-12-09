import SwiftUI

@main
struct PrimoPassoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, RomeTime.displayLocale)
                .environment(\.timeZone, RomeTime.timeZone)
                .tint(.ink)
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
            personal = try personalStore.load()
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
        await reminders.reconcile { [weak self] in self?.personal.appointments ?? [] }
        notice = AppNotice(title: "Deleted", message: "Your answers, progress, appointments, notes and recovery copies were removed from this device.")
        return true
    }

    /// Removes orphaned or duplicate pending reminders left from a previous run.
    func reconcileReminders() async {
        guard canWrite else { return }
        await reminders.reconcile { [weak self] in self?.personal.appointments ?? [] }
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
        if ok { cancelled.forEach(reminders.cancel) }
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
        return await reminders.sync(stored)
    }

    @discardableResult
    func deleteAppointment(_ id: UUID) -> Bool {
        guard commit({ $0.appointments.removeAll { $0.id == id } }) else { return false }
        reminders.cancel(id)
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

    @discardableResult
    func setInstructionResolved(_ id: UUID, _ resolved: Bool) -> Bool {
        commit { s in if let i = s.instructions.firstIndex(where: { $0.id == id }) { s.instructions[i].resolved = resolved } }
    }

    @discardableResult
    func deleteInstruction(_ id: UUID) -> Bool { commit { $0.instructions.removeAll { $0.id == id } } }

    /// Saves an edited instruction (detail, document, ready-by date, visit). Kind and recorded date stay.
    @discardableResult
    func updateInstruction(_ edited: StaffInstruction) -> Bool {
        commit { s in
            guard let i = s.instructions.firstIndex(where: { $0.id == edited.id }) else { return }
            var keep = edited
            keep.kind = s.instructions[i].kind
            keep.recordedOn = s.instructions[i].recordedOn
            keep.detail = edited.detail.trimmingCharacters(in: .whitespacesAndNewlines)
            s.instructions[i] = keep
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
        if args.contains("-seedPersonal") { seedForScreenshots(); startJourney(); return }
        if args.contains("-openJourney") { startJourney(); return }
        guard let i = args.firstIndex(of: "-demoChapter"), i + 1 < args.count, let n = Int(args[i + 1]),
              let chapter = DemoSession.Chapter(rawValue: n) else { return }
        startStory()
        demo?.prefillForScreenshots(upTo: chapter)
    }

    /// Screenshot helper (simulator only): a fictional pilot student with a confirmed card,
    /// one thing staff asked for, and a visit in four days. Replaces the simulator's personal data.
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
