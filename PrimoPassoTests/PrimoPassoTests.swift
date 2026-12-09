import Foundation
import Testing
@testable import PrimoPasso

// MARK: - Helpers

private let bundle = Bundle(for: AppModel.self)

private func loadContent() throws -> ContentPack {
    try ContentRepository.loadBundled(bundle: bundle).pack
}

private func rawContentJSON() throws -> [String: Any] {
    let data = try Data(contentsOf: try #require(bundle.url(forResource: "content-en", withExtension: "json")))
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private let pilotProfile = StudentProfile(city: .turin, institution: .polito, situation: .nonEUStudyVisaD,
                                          stayLength: .moreThan90Days)

private func pilotState() -> JourneyState { var s = JourneyState(); s.profile = pilotProfile; return s }

private func clock(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> FixedClock {
    FixedClock(now: RomeTime.date(day: CalendarDay(year: y, month: m, day: d), hour: h, minute: 0)!)
}

private func tempURL() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("pp-\(UUID().uuidString)/personal-state.json")
}

/// Holds async work at a known point, so a test can act while it is suspended.
@MainActor
final class Gate {
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false
    var waiting: Int { waiters.count }
    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }
    func open() { isOpen = true; waiters.forEach { $0.resume() }; waiters = [] }
    func untilWaiting(_ n: Int = 1) async { while waiters.count < n { await Task.yield() } }
}

@MainActor
final class FakeScheduler: NotificationScheduler {
    var auth: ReminderAuthorization = .notDetermined
    var grant = true
    var requestCount = 0
    var pending: [String: Date] = [:]
    var authorizationGate: Gate?
    var pendingGate: Gate?
    var addGate: Gate?
    /// Identifiers whose `add` throws, to test partial scheduling.
    var failingIDs: Set<String> = []

    func authorization() async -> ReminderAuthorization { await authorizationGate?.wait(); return auth }
    var requestGate: Gate?
    func requestAuthorization() async -> Bool {
        requestCount += 1
        await requestGate?.wait()
        auth = grant ? .authorized : .denied
        return grant
    }
    func pendingFireDates() async -> [String: Date?] { await pendingGate?.wait(); return pending.mapValues { $0 } }
    func add(id: String, title: String, body: String, fireDate: Date) async throws {
        await addGate?.wait()
        if failingIDs.contains(id) { throw Boom() }
        pending[id] = fireDate
    }
    func remove(ids: [String]) { ids.forEach { pending[$0] = nil } }
}

final class FailingStore: StateStore, @unchecked Sendable {
    var state: JourneyState
    var failSave = true
    var failDelete = true
    init(_ s: JourneyState = JourneyState()) { state = s }
    func load() throws -> JourneyState { state }
    func save(_ s: JourneyState) throws { if failSave { throw StoreError.writeFailed("disk full") }; state = s }
    func deleteAll() throws { if failDelete { throw StoreError.deleteFailed("locked") }; state = JourneyState() }
    func preserveCurrentFile(reason: String) throws -> String? { nil }
}

@MainActor
private func makeModel(_ store: StateStore, scheduler: FakeScheduler = FakeScheduler(),
                       clock: AppClock = clock(2027, 2, 10)) -> AppModel {
    AppModel(personalStore: store, scheduler: scheduler, clock: clock, contentBundle: bundle)
}

// MARK: - Content integrity

@Suite struct ContentIntegrity {
    @Test func bundledContentValidates() throws {
        let pack = try loadContent()
        #expect(ContentRepository.validate(pack).isEmpty)
        #expect(pack.locale == "en")
    }

    @Test func everySourceHasScopeReviewDateAndHonestStatus() throws {
        for s in try loadContent().sources {
            #expect(!s.scope.isEmpty)
            #expect(s.researchDate.count == 10)
            // No source is labelled human-reviewed until a person has done it.
            #expect(s.editorialStatus != .reviewedByAuthor)
        }
    }

    @Test func pisaHasNoInventedContactChannel() throws {
        let pisa = try #require(try loadContent().resources.first { $0.id == "pisa" })
        #expect(pisa.contactVerification == .toBeConfirmed)
        #expect(pisa.contacts.isEmpty)
        #expect(!pisa.contactNote.lowercased().contains("t.me"))
        #expect(!pisa.contactNote.lowercased().contains("http"))
    }

    @Test func duplicateTaskIDsAreReportedNotTrapped() throws {
        var json = try rawContentJSON()
        var tasks = try #require(json["tasks"] as? [[String: Any]])
        tasks.append(tasks[0])
        json["tasks"] = tasks
        let pack = try JSONDecoder().decode(ContentPack.self, from: JSONSerialization.data(withJSONObject: json))
        let problems = ContentRepository.validate(pack)   // must not crash
        #expect(problems.contains { $0.contains("duplicate task id tax-code") })
    }

    @Test func validatorCatchesBrokenReferencesAndCycles() throws {
        var json = try rawContentJSON()
        var tasks = try #require(json["tasks"] as? [[String: Any]])
        tasks[0]["sourceIDs"] = ["does-not-exist"]
        tasks[0]["prerequisites"] = ["permit-prepare"]
        if let i = tasks.firstIndex(where: { $0["id"] as? String == "permit-prepare" }) { tasks[i]["prerequisites"] = ["tax-code"] }
        json["tasks"] = tasks
        let data = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: ContentError.self) { try ContentRepository.load(data: data) }
        let problems = ContentRepository.validate(try JSONDecoder().decode(ContentPack.self, from: data))
        #expect(problems.contains { $0.contains("missing source does-not-exist") })
        #expect(problems.contains { $0.contains("cycle") })
    }

    @Test func rehearsalDeadEndsAreReported() throws {
        var json = try rawContentJSON()
        var r = try #require(json["rehearsal"] as? [String: Any])
        var nodes = try #require(r["nodes"] as? [[String: Any]])
        nodes[0]["choices"] = []
        r["nodes"] = nodes; json["rehearsal"] = r
        let pack = try JSONDecoder().decode(ContentPack.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(ContentRepository.validate(pack).contains { $0.contains("dead end") })
    }

    @Test func correctedRequirementsArePresent() throws {
        let pack = try loadContent()
        let fp = try #require(pack.task("questura-fingerprinting"))
        #expect(fp.whatToBring.contains { $0.title.contains("4 identical passport photos") })
        let kit = try #require(pack.task("permit-prepare"))
        #expect(kit.whatToBring.contains { $0.title.hasPrefix("2 copies") && $0.detail == "A4 paper." })
        let tax = try #require(pack.task("tax-code"))
        #expect(tax.whatToDo.contains { $0.text.contains("duplicate") && $0.text.contains("lost or stolen") })
        #expect(!(try #require(pack.task("housing"))).whatToDo.contains { $0.text.hasPrefix("Never pay") })
    }
}

// MARK: - Route, scope and institution

@Suite struct RouteAndScope {
    @Test func pilotRouteIsSupported() { #expect(JourneyEngine.route(for: pilotProfile) == .supportedPilot) }

    @Test(arguments: [
        (Situation.euEEASwiss, ScopeReason.euEEASwiss),
        (.existingItalianPermit, .existingItalianPermit),
        (.mobilityFromEUCountry, .euMobility),
        (.otherOrUnsure, .unsureSituation),
    ])
    func otherSituationsAreOutOfScope(situation: Situation, reason: ScopeReason) {
        var p = pilotProfile; p.situation = situation
        #expect(JourneyEngine.route(for: p) == .outOfScope(reason))
        #expect(TaskAccess.forRoute(JourneyEngine.route(for: p)) == .reference)
    }

    @Test func incompleteProfileIsReferenceOnly() {
        #expect(JourneyEngine.route(for: StudentProfile()) == .needsMoreInfo)
        #expect(TaskAccess.forRoute(.needsMoreInfo) == .reference)
    }

    @Test func outOfScopePlanHasNoChecklistOrTiming() throws {
        let engine = JourneyEngine(content: try loadContent())
        var s = pilotState(); s.profile.situation = .euEEASwiss
        let plan = engine.plan(state: s, clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .scope(.euEEASwiss))
        #expect(plan.parallel.isEmpty)
        #expect(plan.timingNote == nil)
    }

    @MainActor @Test func outOfScopeCannotEditTasksOrChecklists() throws {
        var seeded = JourneyState(); seeded.profile.situation = .existingItalianPermit
        let store = InMemoryStateStore(seeded)
        let model = makeModel(store)
        let item = try #require(model.content?.task("permit-prepare")?.whatToBring.first)
        #expect(!model.setStatus(.preparing, for: "permit-prepare"))
        #expect(!model.setHas(true, item: item, taskID: "permit-prepare"))
        #expect(model.personal.progress.isEmpty)
        #expect(store.saveCount == 0)
    }

    @MainActor @Test func incompleteProfileCannotEditTasks() {
        let model = makeModel(InMemoryStateStore())
        #expect(!model.setStatus(.completed, for: "tax-code"))
    }

    @Test func unknownInstitutionDoesNotUnlockPoliToServices() throws {
        let repo = try ContentRepository.loadBundled(bundle: bundle)
        var p = pilotProfile
        p.institution = .unknown
        #expect(!repo.resources(for: p).contains { $0.poliToOnly })
        p.institution = nil
        #expect(!repo.resources(for: p).contains { $0.poliToOnly })
        // Help topics use the same rule as the directory.
        let topic = try #require(repo.pack.helpTopics.first { $0.id == "community" })
        #expect(!repo.resources(topic.resourceIDs, for: p).contains { $0.id == "pisa" })
        p.institution = .polito
        #expect(repo.resources(topic.resourceIDs, for: p).contains { $0.id == "pisa" })
    }

    @Test func otherInstitutionsKeepEssentialRequirements() throws {
        let pack = try loadContent()
        // Requirements are never filtered by institution; only PoliTO notes are.
        #expect(pack.task("tax-code")!.whatToBring.contains { $0.id == "tc-form" })
        #expect(pack.task("permit-prepare")!.whatToBring.contains { $0.id == "pk-enrolment" })
    }
}

// MARK: - Next action

@Suite struct NextActionRules {
    @Test func taxCodeDoesNotGatePermitPreparation() throws {
        let plan = JourneyEngine(content: try loadContent()).plan(state: pilotState(), clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .task(taskID: "tax-code"))
        #expect(plan.parallel.contains { $0.kind == .task(taskID: "permit-prepare") })
        #expect(plan.parallel.count <= 2)
    }

    @Test func submitBlockedUntilKitReady() throws {
        let content = try loadContent()
        let engine = JourneyEngine(content: content)
        let submit = try #require(content.task("permit-submit"))
        var s = pilotState()
        #expect(engine.isBlocked(submit, in: s))
        s.progress["permit-prepare"] = TaskProgress(status: .completed)
        #expect(!engine.isBlocked(submit, in: s))
    }

    @Test func needsHelpBecomesHelpAction() throws {
        var s = pilotState(); s.progress["permit-prepare"] = TaskProgress(status: .needsHelp)
        let plan = JourneyEngine(content: try loadContent()).plan(state: s, clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .getHelp(taskID: "permit-prepare"))
    }

    @Test func recordedStaffInstructionBecomesPrimary() throws {
        var s = pilotState()
        let i = StaffInstruction(id: UUID(), kind: .bringDocument, detail: "Certificate of enrolment",
                                 recordedOn: CalendarDay(year: 2027, month: 2, day: 9), resolved: false)
        s.instructions = [i]
        let plan = JourneyEngine(content: try loadContent()).plan(state: s, clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .instruction(i.id))
        s.instructions[0].resolved = true
        #expect(JourneyEngine(content: try loadContent()).plan(state: s, clock: clock(2027, 2, 10)).primary.kind != .instruction(i.id))
    }

    @Test func upcomingAppointmentBecomesPrimaryAndExpires() throws {
        let engine = JourneyEngine(content: try loadContent())
        var s = pilotState()
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil,
                               day: CalendarDay(year: 2027, month: 2, day: 12), hour: 10, minute: 0, isSample: false, reminders: [])
        s.appointments = [appt]
        #expect(engine.plan(state: s, clock: clock(2027, 2, 10)).primary.kind == .appointment(appt.id))
        #expect(engine.plan(state: s, clock: clock(2027, 2, 13)).primary.kind != .appointment(appt.id))
    }

    @Test func timingNeverFabricatesADeadline() throws {
        let engine = JourneyEngine(content: try loadContent())
        let unknown = try #require(engine.timingNote(state: pilotState(), clock: clock(2027, 2, 10)))
        #expect(unknown.contains("8 working days"))
        var late = pilotState(); late.profile.arrivalDay = CalendarDay(year: 2026, month: 12, day: 1)
        #expect(try #require(engine.timingNote(state: late, clock: clock(2027, 2, 10))).contains("outside the period"))
        var recent = pilotState(); recent.profile.arrivalDay = CalendarDay(year: 2026, month: 12, day: 30)
        let note = try #require(engine.timingNote(state: recent, clock: clock(2027, 1, 2)))
        #expect(!note.contains("January") && !note.contains("by "))
        var submitted = pilotState(); submitted.progress["permit-submit"] = TaskProgress(status: .submitted)
        #expect(engine.timingNote(state: submitted, clock: clock(2027, 2, 10)) == nil)
    }
}

// MARK: - Status transitions

@Suite struct Transitions {
    @Test func submittingImpliesPreparedButNotIssued() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setStatus(.submitted, for: "permit-submit", in: &s, content: pack)
        #expect(s.status(of: "permit-prepare") == .completed)
        #expect(s.facts.permitApplicationSubmitted == true)
        #expect(s.facts.permitIssued == nil)
        #expect(s.status(of: "questura-fingerprinting") == nil)
    }

    @Test func completingPreparationDoesNotImplySubmission() throws {
        var s = pilotState()
        try StateTransitions.setStatus(.completed, for: "permit-prepare", in: &s, content: try loadContent())
        #expect(s.status(of: "permit-submit") == nil)
        #expect(s.facts.permitApplicationSubmitted == nil)
    }

    @Test func explicitResetDiffersFromUnanswered() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setStatus(.waiting, for: "questura-fingerprinting", in: &s, content: pack)
        try StateTransitions.setStatus(.notStarted, for: "permit-submit", in: &s, content: pack)
        #expect(s.status(of: "permit-submit") == .notStarted)
        #expect(s.facts.permitApplicationSubmitted == false)
        #expect(s.status(of: "questura-fingerprinting") == nil)
        try StateTransitions.setStatus(nil, for: "health-cover", in: &s, content: pack)
        #expect(s.status(of: "health-cover") == nil)
    }

    @Test func preparationTasksCannotBeSubmitted() throws {
        var s = pilotState()
        #expect(throws: StateTransitions.TransitionError.self) {
            try StateTransitions.setStatus(.submitted, for: "permit-prepare", in: &s, content: try loadContent())
        }
    }

    @Test(arguments: PermitStageAnswer.allCases)
    func progressAnswersRoundTrip(stage: PermitStageAnswer) throws {
        var s = pilotState()
        let answers = ProgressAnswers(hasOfficialTaxCode: true, permitStage: stage, healthCover: .arranging, housing: .secured)
        try answers.apply(to: &s, content: try loadContent())
        #expect(ProgressAnswers.derive(from: s) == answers)
    }

    @Test func skippedAnswersNeverEraseProgress() throws {
        var s = pilotState()
        s.progress["health-cover"] = TaskProgress(status: .completed)
        try ProgressAnswers().apply(to: &s, content: try loadContent())
        #expect(s.status(of: "health-cover") == .completed)
        #expect(ProgressAnswers.derive(from: pilotState()) == ProgressAnswers())
    }

    @Test func v1FilesMigrateWithoutInventingAnswers() throws {
        let v1 = #"""
        {"schemaVersion":1,"profile":{"city":"turin","situation":"nonEUStudyVisaD","stayLength":"moreThan90Days",
         "hasOfficialTaxCode":true,"permitStage":"submitted","healthCover":"unsure"},
         "progress":{"housing":{"status":"notStarted","checklist":{}},"health-cover":{"status":"needsHelp","checklist":{}}},
         "appointments":[],"savedQuestions":[]}
        """#
        let s = try StateMigrator.migrate(Data(v1.utf8))
        #expect(s.schemaVersion == 2)
        #expect(s.status(of: "tax-code") == .completed)
        #expect(s.status(of: "permit-submit") == .submitted)
        #expect(s.facts.permitApplicationSubmitted == true)
        #expect(s.facts.permitIssued == nil)
        #expect(s.status(of: "housing") == nil)              // v1 default, not an answer
        #expect(s.status(of: "health-cover") == .needsHelp)  // explicit v1 answer kept
    }
}

@Suite @MainActor struct FactsAndProgressAgree {
    @Test func cardAnswerUpdatesMyJourneyAndBack() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: true)))
        #expect(model.personal.status(of: "permit-submit") == .submitted)
        #expect(model.personal.status(of: "permit-prepare") == .completed)
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: false)))
        #expect(model.personal.status(of: "permit-submit") == .notStarted)
        #expect(model.setStatus(.submitted, for: "permit-submit"))
        #expect(model.setStatus(.preparing, for: "permit-submit"))
        #expect(model.personal.facts.permitApplicationSubmitted == false)
        let card = PhraseCardBuilder.build(facts: model.personal.facts, library: try loadContent().phrases)
        #expect(!card.text.contains("I have submitted"))
    }

    @Test func issuedAndNotAppliedCannotBothStand() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: false), in: &s, content: pack)
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: false, permitIssued: true), in: &s, content: pack)
        #expect(s.facts.permitIssued == true && s.facts.permitApplicationSubmitted == nil)   // the newer answer wins
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: false, permitIssued: true), in: &s, content: pack)
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: false, permitIssued: true), in: &s, content: pack)
        #expect(!(s.facts.permitIssued == true && s.facts.permitApplicationSubmitted == false))
    }

    @Test func firstTaxCodeAndDoneDoNotContradict() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setStatus(.completed, for: "tax-code", in: &s, content: pack)
        #expect(s.facts.firstTaxCodeRequest == false)
        try StateTransitions.setStatus(.preparing, for: "tax-code", in: &s, content: pack)
        #expect(s.facts.firstTaxCodeRequest == nil)             // "done" was undone, so unknown again
        try StateTransitions.setStatus(.completed, for: "tax-code", in: &s, content: pack)
        try StateTransitions.setFacts(SituationFacts(firstTaxCodeRequest: true), in: &s, content: pack)
        #expect(s.status(of: "tax-code") == nil)
    }

    @Test func referenceRoutesKeepFactsWithoutTrackingTasks() throws {
        var s = JourneyState(); s.profile.situation = .euEEASwiss
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: true), in: &s, content: try loadContent())
        #expect(s.facts.permitApplicationSubmitted == true)
        #expect(s.progress.isEmpty)
    }

    @Test(arguments: [("notStarted", "submitted", true), ("submitted", "preparing", false), ("preparingKit", "waiting", true)])
    func migratedV1StatusesAndFactsAgree(stage: String, submitStatus: String, submitted: Bool) throws {
        let v1 = """
        {"schemaVersion":1,"profile":{"city":"turin","situation":"nonEUStudyVisaD","stayLength":"moreThan90Days","permitStage":"\(stage)"},
         "progress":{"permit-submit":{"status":"\(submitStatus)","checklist":{}}}}
        """
        let s = try StateMigrator.migrate(Data(v1.utf8))
        #expect(s.facts.permitApplicationSubmitted == submitted)
        if submitted { #expect(s.status(of: "permit-prepare") == .completed) }
    }
}

// MARK: - Situation card

@Suite struct SituationCard {
    @Test func baseCardMatchesAuthoredText() throws {
        let lib = try loadContent().phrases
        let facts = SituationFacts(newlyArrived: true, firstTaxCodeRequest: true, permitIssued: false,
                                   documents: ["visa": true, "passport": true])
        let card = PhraseCardBuilder.build(facts: facts, library: lib)
        #expect(card.text == "I am a newly arrived international student. I would like to request my first Italian tax code. My residence permit has not yet been issued. These are the documents I currently have: my passport and my study visa. Could you tell me which procedure applies to my situation?")
        #expect(card.followUp == "Could you write down the missing document or next step?")
        #expect(card.sentences.allSatisfy { !$0.because.isEmpty })
    }

    @Test func submittedDoesNotAlsoAssertNotIssued() throws {
        let card = PhraseCardBuilder.build(facts: SituationFacts(permitApplicationSubmitted: true), library: try loadContent().phrases)
        #expect(card.text.contains("I have submitted my residence-permit application."))
        #expect(!card.text.contains("not yet been issued"))
    }

    @Test func submittedAndNotIssuedNeedBothConfirmations() throws {
        let card = PhraseCardBuilder.build(facts: SituationFacts(permitApplicationSubmitted: true, permitIssued: false),
                                           library: try loadContent().phrases)
        #expect(card.text.contains("submitted") && card.text.contains("not yet been issued"))
    }

    @Test func unknownIsNotNo() throws {
        let card = PhraseCardBuilder.build(facts: SituationFacts(), library: try loadContent().phrases)
        #expect(card.assertionCount == 0)
        #expect(!card.text.contains("not"))
    }

    @Test func issuedPermitSuppressesContradictions() throws {
        let card = PhraseCardBuilder.build(facts: SituationFacts(permitApplicationSubmitted: false, permitIssued: true),
                                           library: try loadContent().phrases)
        #expect(card.text.contains("I have a residence permit."))
        #expect(!card.text.contains("not yet applied"))
    }

    @Test func checklistMissingRemovesDocumentFromCard() throws {
        let pack = try loadContent()
        var s = pilotState()
        s.facts.documents = ["passport": true, "visa": true]
        let passportItem = try #require(pack.task("permit-submit")?.whatToBring.first { $0.documentID == "passport" })
        StateTransitions.setHas(false, item: passportItem, taskID: "permit-submit", in: &s)
        let card = PhraseCardBuilder.build(facts: s.facts, library: pack.phrases)
        #expect(!card.text.contains("passport"))
        #expect(card.text.contains("my study visa"))
    }

    @Test func broadChecklistItemsNeverConfirmAPassport() throws {
        let pack = try loadContent()
        var s = pilotState()
        // "Passport or national ID" and "All original documents" are not the passport fact.
        for (task, id) in [("tax-code", "tc-passport"), ("questura-fingerprinting", "qf-originals")] {
            let item = try #require(pack.task(task)?.whatToBring.first { $0.id == id })
            #expect(item.documentID == nil, "\(id)")
            StateTransitions.setHas(true, item: item, taskID: task, in: &s)
        }
        #expect(s.facts.documents["passport"] == nil)
        #expect(!PhraseCardBuilder.build(facts: s.facts, library: pack.phrases).text.contains("passport"))
        for t in pack.tasks {
            for item in t.whatToBring where item.documentID != nil {
                #expect(!item.title.contains(" or ") && !item.title.hasPrefix("All "), "\(item.id) is too broad to share a fact")
            }
        }
    }

    @Test func sentencesCarryTheirMeaning() throws {
        let card = PhraseCardBuilder.build(facts: SituationFacts(newlyArrived: true, firstTaxCodeRequest: true,
                                                                 permitApplicationSubmitted: true, permitIssued: false),
                                           library: try loadContent().phrases)
        #expect(card.sentences(about: [.permit]).map(\.text) == ["I have submitted my residence-permit application.",
                                                                "My residence permit has not yet been issued."])
        #expect(card.sentences(about: [.closing]).count == 1)
    }
}

// MARK: - Rehearsal

@Suite struct Rehearsal {
    @Test func everyPathEndsAndNoneScoresTheStudent() throws {
        let scene = try loadContent().rehearsal
        var frontier = [RehearsalEngine.start(scene)]
        var endings = 0
        while let s = frontier.popLast() {
            let node = try #require(scene.node(s.nodeID))
            #expect(s.history.count < 12)
            if node.ends { endings += 1; continue }
            for c in node.choices { frontier.append(try #require(RehearsalEngine.choose(c.id, state: s, scene: scene))) }
        }
        #expect(endings >= 4)
    }

    @Test func havingAPermitNeverProposesFirstApplicationFacts() throws {
        let scene = try loadContent().rehearsal
        var s = RehearsalEngine.start(scene)
        s = try #require(RehearsalEngine.choose("have-permit", state: s, scene: scene))
        #expect(s.proposed.permitIssued == true)
        #expect(s.proposed.permitApplicationSubmitted == nil)
    }

    @Test func uncertaintyBranchExplainsTheDistinction() throws {
        let scene = try loadContent().rehearsal
        let s = try #require(RehearsalEngine.choose("unsure", state: RehearsalEngine.start(scene), scene: scene))
        let node = try #require(scene.node(s.nodeID))
        #expect(Set(node.glossaryIDs).isSuperset(of: ["permesso", "application", "ricevuta"]))
        #expect(s.proposed.isEmpty)
    }

    @Test func noneOfTheseDoesNotClaimNoApplication() throws {
        let scene = try loadContent().rehearsal
        var s = RehearsalEngine.start(scene)
        s = try #require(RehearsalEngine.choose("unsure", state: s, scene: scene))
        s = try #require(RehearsalEngine.choose("unsure-none", state: s, scene: scene))
        #expect(s.proposed.isEmpty)
        #expect(s.proposed.permitApplicationSubmitted == nil)
    }

    @Test func nothingIsHandedOverUnlessPossessionIsConfirmed() throws {
        let scene = try loadContent().rehearsal
        for n in scene.nodes { #expect(!n.text.localizedCaseInsensitiveContains("here it is"), "\(n.id)") }
        for n in scene.nodes {
            for c in n.choices where c.label.localizedCaseInsensitiveContains("with me") && c.label.hasPrefix("Yes") {
                #expect(c.patch?.documentHave == true, "\(c.id) claims the document is with the student")
            }
        }
    }

    @Test func everyQuestionHasAnHonestAnswerForSomeoneUnsure() throws {
        let scene = try loadContent().rehearsal
        for n in scene.nodes where !n.ends {
            #expect(!RehearsalEngine.honestChoices(n, facts: SituationFacts(), scene: scene).isEmpty, "\(n.id)")
        }
    }

    @Test func missingReceiptBranchAndBackAreExact() throws {
        let scene = try loadContent().rehearsal
        var s = RehearsalEngine.start(scene)
        s = try #require(RehearsalEngine.choose("submitted", state: s, scene: scene))
        s = try #require(RehearsalEngine.choose("submitted-continue", state: s, scene: scene))
        let beforeReceipt = s
        s = try #require(RehearsalEngine.choose("receipt-no", state: s, scene: scene))
        #expect(s.proposed.documentID == "permit-receipt" && s.proposed.documentHave == false)
        #expect(RehearsalEngine.back(s) == beforeReceipt)
    }
}

// MARK: - Persistence & recovery

@Suite struct Persistence {
    @Test func personalStateSurvivesReload() throws {
        let url = tempURL()
        var s = pilotState(); s.progress["tax-code"] = TaskProgress(status: .submitted)
        s.facts.documents["passport"] = true
        try FileStateStore(url: url).save(s)
        #expect(try FileStateStore(url: url).load() == s)
    }

    @MainActor @Test func newerSchemaIsProtectedThroughAppModel() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data(#"{"schemaVersion": 99, "futureField": true}"#.utf8)
        try original.write(to: url)
        let model = makeModel(FileStateStore(url: url))
        #expect(model.storeHealth == .newerVersionLocked(99))
        #expect(!model.updateFacts(SituationFacts(newlyArrived: true)))
        #expect(!model.saveQuestion("Hello?", resourceID: "pisa"))
        #expect(try Data(contentsOf: url) == original)     // bytes untouched after edit attempts
        model.startFreshKeepingOldFile()                      // explicit decision
        #expect(model.storeHealth == .ok)
        let kept = FileStateStore(url: url).recoveryFiles()
        #expect(kept.count == 1)
        #expect(try Data(contentsOf: kept[0]) == original)
        #expect(model.updateFacts(SituationFacts(newlyArrived: true)))
    }

    @MainActor @Test func unreadableFilesGetUniqueBackups() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        for _ in 0..<2 {
            try Data("not json".utf8).write(to: url)
            let model = makeModel(FileStateStore(url: url))
            #expect(model.notice != nil)
            #expect(model.storeHealth == .ok)
        }
        #expect(FileStateStore(url: url).recoveryFiles().count == 2)
    }

    @Test func backupFailurePropagates() throws {
        let url = tempURL()
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
        #expect {
            try FileStateStore(url: url).load()
        } throws: { error in
            if case StoreError.backupFailed = error { return true } else { return false }
        }
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @MainActor @Test func failedSaveIsReportedAndNotKept() {
        var seeded = JourneyState(); seeded.profile = pilotProfile
        let model = makeModel(FailingStore(seeded))
        #expect(!model.setStatus(.preparing, for: "tax-code"))
        #expect(model.personal.status(of: "tax-code") == nil)
        #expect(model.notice?.title == "Couldn't save")
    }

    @MainActor @Test func failedDeleteKeepsDataAndSaysSo() async {
        var seeded = JourneyState(); seeded.profile = pilotProfile
        let model = makeModel(FailingStore(seeded))
        #expect(await model.deletePersonalData() == false)
        #expect(model.personal.profile == pilotProfile)
        #expect(model.notice?.title == "Couldn't delete")
    }

    @MainActor @Test func saveDuringDeleteCannotRestoreDeletedData() async throws {
        var seeded = pilotState()
        seeded.savedQuestions = [SavedQuestion(id: UUID(), resourceID: "pisa", text: "Old question")]
        let store = InMemoryStateStore(seeded)
        let fake = FakeScheduler(); fake.pendingGate = Gate()
        let model = makeModel(store, scheduler: fake)
        let deleting = Task { await model.deletePersonalData() }
        await fake.pendingGate?.untilWaiting()                // delete is suspended, removing reminders
        #expect(model.saveQuestion("New question", resourceID: SavedQuestion.ownQuestion))
        fake.pendingGate?.open()
        #expect(await deleting.value)
        let saved = try store.load()
        #expect(saved.savedQuestions.map(\.text) == ["New question"])
        #expect(saved.profile == StudentProfile())
    }

    @Test func deleteRemovesRecoveryCopies() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let store = FileStateStore(url: url)
        _ = try? store.load()
        try store.save(pilotState())
        #expect(store.recoveryFiles().count == 1)
        try store.deleteAll()
        #expect(store.recoveryFiles().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @MainActor @Test func demoThroughProductionPathsLeavesPersonalDataAlone() throws {
        var seeded = pilotState()
        seeded.progress["tax-code"] = TaskProgress(status: .preparing)
        seeded.facts.newlyArrived = true
        let store = InMemoryStateStore(seeded)
        let model = makeModel(store)
        model.startStory()
        let demo = try #require(model.demo)
        demo.answerTaxCode(.firstRequest)
        demo.answerPermit(.hasPermit)
        demo.facts.documents["passport"] = true
        demo.choose("have-permit")
        demo.saveSupportQuestion()
        demo.go(to: .close)
        demo.reset()
        model.returnToLaunch()
        model.startStory()
        model.startJourney()
        #expect(store.saveCount == 0)
        #expect(try store.load() == seeded)
        #expect(model.personal == seeded)
        #expect(model.demo == nil)
    }
}

// MARK: - Appointments & reminders

@Suite @MainActor struct Reminders {
    private func appt(day: Int = 20, hour: Int = 10, reminders: [ReminderOffset] = ReminderOffset.allCases,
                      task: String? = nil, id: UUID = UUID()) -> Appointment {
        Appointment(id: id, title: "Questura", place: "", taskID: task, day: CalendarDay(year: 2027, month: 2, day: day),
                    hour: hour, minute: 0, isSample: false, reminders: reminders)
    }

    private func pilotModel(_ fake: FakeScheduler) -> AppModel { makeModel(InMemoryStateStore(pilotState()), scheduler: fake) }

    @Test func choosingRemindersAsksOnceAndSchedulesDeterministically() async {
        let fake = FakeScheduler()
        let model = pilotModel(fake)
        let a = appt()
        #expect(await model.saveAppointment(a) == .scheduled(2))
        #expect(fake.requestCount == 1)
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: a.id)))
    }

    @Test func noReminderNoPermissionPrompt() async {
        let fake = FakeScheduler()
        let model = pilotModel(fake)
        #expect(await model.saveAppointment(appt(reminders: [])) == .noneRequested)
        #expect(fake.requestCount == 0)
        #expect(model.personal.appointments.count == 1)
    }

    @Test func editingReplacesWithoutDuplicates() async throws {
        let fake = FakeScheduler()
        let model = pilotModel(fake)
        var a = appt()
        _ = await model.saveAppointment(a)
        a.day = CalendarDay(year: 2027, month: 2, day: 25)
        a.reminders = [.dayBeforeEvening]
        #expect(await model.saveAppointment(a) == .scheduled(1))
        #expect(fake.pending.count == 1)
        let fire = try #require(fake.pending[ReminderService.identifier(a.id, .dayBeforeEvening)])
        #expect(RomeTime.calendarDay(for: fire) == CalendarDay(year: 2027, month: 2, day: 24))
        #expect(model.personal.appointments.count == 1)
    }

    @Test func deletingAndCompletingCancel() async {
        let fake = FakeScheduler()
        let model = pilotModel(fake)
        let a = appt(), b = appt(day: 22, task: "permit-submit")
        _ = await model.saveAppointment(a)
        _ = await model.saveAppointment(b)
        #expect(model.deleteAppointment(a.id))
        await model.reminders.idle()                       // cancels run in order, after earlier scheduling
        #expect(fake.pending.keys.allSatisfy { !$0.contains(a.id.uuidString) })
        #expect(model.setStatus(.completed, for: "permit-submit"))
        await model.reminders.idle()
        #expect(fake.pending.isEmpty)
        #expect(model.personal.appointments.first?.reminders.isEmpty == true)
    }

    @Test func deniedPermissionStillSavesAppointment() async {
        let fake = FakeScheduler(); fake.grant = false
        let model = pilotModel(fake)
        #expect(await model.saveAppointment(appt()) == .denied)
        #expect(model.personal.appointments.count == 1)
        #expect(model.personal.appointments[0].reminders.count == 2)   // in-app reminders kept
        #expect(fake.pending.isEmpty)
    }

    @Test func pastRemindersAreSkipped() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        // now = 10 Feb 09:00; appointment 10 Feb 10:00 → both reminders already passed.
        let model = pilotModel(fake)
        #expect(await model.saveAppointment(appt(day: 10)) == .nothingInFuture)
        #expect(fake.pending.isEmpty)
    }

    @Test func samplesNeverScheduleOrAsk() async {
        let fake = FakeScheduler()
        let service = ReminderService(scheduler: fake, clock: clock(2027, 2, 10))
        var a = appt(); a.isSample = true
        #expect(await service.sync(a) == .sampleNotScheduled)
        #expect(fake.requestCount == 0 && fake.pending.isEmpty)
    }

    @Test func nonexistentLocalTimeIsRejected() async {
        let fake = FakeScheduler()
        let model = pilotModel(fake)
        var a = appt(); a.day = CalendarDay(year: 2027, month: 3, day: 28); a.hour = 2; a.minute = 30
        #expect(await model.saveAppointment(a) == nil)
        #expect(model.personal.appointments.isEmpty)
    }

    @Test func deleteDuringPermissionCheckSchedulesNothing() async {
        let fake = FakeScheduler(); fake.authorizationGate = Gate()
        let model = pilotModel(fake)
        let a = appt()
        let saving = Task { await model.saveAppointment(a) }
        await fake.authorizationGate?.untilWaiting()
        #expect(model.deleteAppointment(a.id))
        fake.authorizationGate?.open()
        #expect(await saving.value == .superseded)
        #expect(fake.pending.isEmpty)
    }

    @Test func olderEditCannotOverwriteNewerReminders() async {
        let fake = FakeScheduler(); fake.authorizationGate = Gate()
        let model = pilotModel(fake)
        var a = appt()
        let first = Task { await model.saveAppointment(a) }
        await fake.authorizationGate?.untilWaiting(1)
        a.reminders = [.morningOf]
        let second = Task { await model.saveAppointment(a) }
        while model.personal.appointments.first?.reminders != [.morningOf] { await Task.yield() }
        fake.authorizationGate?.open()
        #expect(await first.value == .superseded)
        #expect(await second.value == .scheduled(1))
        #expect(Array(fake.pending.keys) == [ReminderService.identifier(a.id, .morningOf)])
    }

    // Codex race A: the old sync is suspended inside its first add when the appointment is deleted.
    @Test func deleteDuringFirstAddLeavesNoOrphan() async {
        let fake = FakeScheduler(); fake.auth = .authorized; fake.addGate = Gate()
        let model = pilotModel(fake)
        let a = appt()                                   // two reminders
        let saving = Task { await model.saveAppointment(a) }
        await fake.addGate?.untilWaiting()
        #expect(model.deleteAppointment(a.id))
        fake.addGate?.open()
        #expect(await saving.value == .superseded)
        await model.reminders.idle()
        #expect(fake.pending.isEmpty)
    }

    // Codex race B: a newer edit must not lose its reminder to the older sync's cleanup.
    @Test func newerEditSurvivesAnOlderSuspendedAdd() async {
        let fake = FakeScheduler(); fake.auth = .authorized; fake.addGate = Gate()
        let model = pilotModel(fake)
        var a = appt(reminders: [.morningOf])
        let first = Task { await model.saveAppointment(a) }
        await fake.addGate?.untilWaiting()
        a.reminders = [.morningOf, .dayBeforeEvening]
        let second = Task { await model.saveAppointment(a) }
        while model.personal.appointments.first?.reminders.count != 2 { await Task.yield() }
        fake.addGate?.open()
        _ = await first.value
        #expect(await second.value == .scheduled(2))
        await model.reminders.idle()
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: a.id)))
    }

    @Test func reconcileNeverRemovesAnAppointmentSavedDuringIt() async {
        let fake = FakeScheduler(); fake.auth = .authorized; fake.pendingGate = Gate()
        let model = pilotModel(fake)
        let reconciling = Task { await model.reconcileReminders() }
        await fake.pendingGate?.untilWaiting()
        let a = appt()
        let saving = Task { await model.saveAppointment(a) }
        while model.personal.appointments.isEmpty { await Task.yield() }
        fake.pendingGate?.open()
        await reconciling.value
        #expect(await saving.value == .scheduled(2))
        await model.reminders.idle()
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: a.id)))
    }

    @Test func partialSchedulingIsUndoneAndReportedAsFailed() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        let model = pilotModel(fake)
        let a = appt()
        fake.failingIDs = [ReminderService.identifier(a.id, .morningOf)]
        guard case .failed = await model.saveAppointment(a) else { Issue.record("expected failure"); return }
        #expect(fake.pending.isEmpty)
        #expect(model.personal.appointments.first?.reminders.count == 2)   // still shown inside the app
    }

    @Test func reconcileRemovesOrphans() async {
        let fake = FakeScheduler()
        fake.pending = ["appt-\(UUID().uuidString)-morningOf": Date(), "other-app-thing": Date()]
        let service = ReminderService(scheduler: fake, clock: clock(2027, 2, 10))
        await service.reconcile { [] }
        #expect(Array(fake.pending.keys) == ["other-app-thing"])
    }
}

// MARK: - Europe/Rome calendar and English formatting

@Suite struct RomeCalendar {
    private func appt(_ y: Int, _ m: Int, _ d: Int, _ h: Int) -> Appointment {
        Appointment(id: UUID(), title: "x", place: "", taskID: nil, day: CalendarDay(year: y, month: m, day: d),
                    hour: h, minute: 0, isSample: false, reminders: ReminderOffset.allCases)
    }

    @Test func dayBeforeCrossesYearBoundary() throws {
        let r = try #require(RomeTime.reminderDate(for: appt(2027, 1, 1, 10), offset: .dayBeforeEvening))
        let c = RomeTime.calendar.dateComponents([.year, .month, .day, .hour], from: r)
        #expect((c.year, c.month, c.day, c.hour) == (2026, 12, 31, 18))
    }

    @Test func springForwardKeepsWallClockTimes() throws {
        let a = appt(2027, 3, 28, 10)   // DST starts 28 March 2027
        let start = try #require(a.date)
        let reminder = try #require(RomeTime.reminderDate(for: a, offset: .dayBeforeEvening))
        #expect(RomeTime.calendar.component(.hour, from: start) == 10)
        #expect(start.timeIntervalSince(reminder) == 15 * 3600)
    }

    @Test func fallBackKeepsWallClockTimes() throws {
        let a = appt(2027, 10, 31, 10)  // DST ends 31 October 2027
        let reminder = try #require(RomeTime.reminderDate(for: a, offset: .dayBeforeEvening))
        #expect(try #require(a.date).timeIntervalSince(reminder) == 17 * 3600)
    }

    @Test func nonexistentAmbiguousAndInvalidTimes() {
        #expect(RomeTime.resolve(day: CalendarDay(year: 2027, month: 3, day: 28), hour: 2, minute: 30) == .nonexistent)
        if case .ambiguous = RomeTime.resolve(day: CalendarDay(year: 2027, month: 10, day: 31), hour: 2, minute: 30) {} else {
            Issue.record("02:30 on 31 Oct 2027 should be ambiguous")
        }
        #expect(RomeTime.resolve(day: CalendarDay(year: 2027, month: 2, day: 31), hour: 10, minute: 0) == .invalid)
        if case .valid = RomeTime.resolve(day: CalendarDay(year: 2027, month: 2, day: 10), hour: 10, minute: 0) {} else {
            Issue.record("10:00 should be valid")
        }
    }

    @Test func calendarDaysAcrossYearEnd() {
        #expect(RomeTime.calendarDaysBetween(CalendarDay(year: 2026, month: 12, day: 30), CalendarDay(year: 2027, month: 1, day: 2)) == 3)
    }

    @Test func formattingIsEnglishAndItalyTime() throws {
        let d = try #require(RomeTime.date(day: CalendarDay(year: 2026, month: 12, day: 31), hour: 18, minute: 0))
        let s = RomeTime.format(d, style: .complete)
        #expect(s.contains("Thursday") && s.contains("December") && s.contains("18:00"))
    }
}

// MARK: - Stage 4: worry routing, opening scene

private struct FakeClassifier: WorryClassifier {
    var status: ClassifierAvailability = .available
    var answer: String?
    var error: (any Error)?
    var delay: Duration = .zero
    /// Simulates a model call that keeps running after it is cancelled.
    var ignoresCancellation = false
    var calls: InFlightCounter?
    func availability() async -> ClassifierAvailability { status }
    func classify(_ worry: String, topics: [HelpTopic]) async throws -> String? {
        calls?.begin()
        if ignoresCancellation {
            let d = delay
            await Task.detached { try? await Task.sleep(for: d) }.value
        } else if delay > .zero { try await Task.sleep(for: delay) }
        if let error { throw error }
        return answer
    }
}
private struct Boom: Error {}

@Suite @MainActor struct WorryRouting {
    @Test func everyModelTopicIsABundledHelpTopic() throws {
        let ids = Set(try loadContent().helpTopics.map(\.id))
        for t in WorryTopic.allCases where t != .noneOfThese { #expect(ids.contains(t.rawValue), "\(t.rawValue)") }
        #expect(ids.count == WorryTopic.allCases.count - 1)
    }

    @Test func onDeviceAnswerIsUsedWhenItIsABundledTopic() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing"))
        await r.submit("where do I sleep", topics: topics)
        #expect(r.outcome == .matched(topicID: "housing", method: .onDevice))
    }

    @Test func inventedTopicIsDiscardedAndKeywordsTakeOver() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "visa-lottery"))
        await r.submit("I need a fiscale code", topics: topics)
        #expect(r.outcome == .matched(topicID: "first-tax-code", method: .keywords))
    }

    @Test func unavailableModelUsesKeywords() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(status: .unavailable("off"), answer: "housing"))
        await r.submit("questura fingerprint photos", topics: topics)
        #expect(r.outcome == .matched(topicID: "fingerprinting", method: .keywords))
    }

    @Test func errorAndTimeoutFallBack() async throws {
        let topics = try loadContent().helpTopics
        let failing = WorryRouter(classifier: FakeClassifier(error: Boom()))
        await failing.submit("asl health insurance", topics: topics)
        #expect(failing.outcome == .matched(topicID: "health", method: .keywords))
        let slow = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .seconds(5)), timeout: .milliseconds(50))
        await slow.submit("nothing relevant here", topics: topics)
        #expect(slow.outcome == .noMatch(note: "The on-device model took too long."))
    }

    @Test func timeoutHoldsEvenWhenTheModelIgnoresCancellation() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .seconds(3), ignoresCancellation: true),
                            timeout: .milliseconds(50))
        let started = ContinuousClock.now
        await r.submit("nothing relevant here", topics: topics)
        #expect(ContinuousClock.now - started < .seconds(1))
        #expect(r.outcome == .noMatch(note: "The on-device model took too long."))
    }

    @Test func cancellationNeverLeavesTheScreenWorking() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .seconds(5)), timeout: .seconds(10))
        let lookup = Task { await r.submit("where do I sleep", topics: topics) }
        while r.outcome != .working { await Task.yield() }
        lookup.cancel()
        await lookup.value
        #expect(r.outcome == .idle)
    }

    @Test func editingTheQuestionClearsTheOldAnswer() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing"))
        await r.submit("where do I sleep", topics: topics)
        r.textChanged("where do I sleep ")                 // same question
        #expect(r.outcome == .matched(topicID: "housing", method: .onDevice))
        r.textChanged("where do I sleep tonight")
        #expect(r.outcome == .idle)
    }

    @Test func aLateAnswerForAnEditedQuestionIsDropped() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .milliseconds(200)))
        let lookup = Task { await r.submit("where do I sleep", topics: topics) }
        while r.outcome != .working { await Task.yield() }
        r.textChanged("questura photos")
        await lookup.value
        #expect(r.outcome == .idle)
    }

    @Test func ambiguousKeywordsAreNotGuessed() throws {
        let topics = try loadContent().helpTopics
        #expect(KeywordMatcher.match("lost", topics: topics) == nil)        // tax-code duplicate vs missing document
        #expect(KeywordMatcher.match("", topics: topics) == nil)
        #expect(KeywordMatcher.match("pisa community", topics: topics)?.id == "community")
    }

    @Test func timeoutReturnsAnImmediateResult() async throws {
        #expect(try await WorryRouter.withTimeout(.seconds(5)) { 42 } == 42)
    }

    @Test func cancellationBeforeTheGateIsInstalledStillThrows() async {
        let t = Task {
            try await WorryRouter.withTimeout(.seconds(5)) { try await Task.sleep(for: .seconds(5)); return 1 }
        }
        t.cancel()
        let started = ContinuousClock.now
        await #expect(throws: CancellationError.self) { try await t.value }
        #expect(ContinuousClock.now - started < .seconds(1))
    }

    @Test func competingResultAndTimeoutResumeExactlyOnce() async {
        for _ in 0..<200 {
            do {
                let v = try await WorryRouter.withTimeout(.zero) { 7 }
                #expect(v == 7)
            } catch {
                #expect(error is WorryRouter.TimedOut)
            }
        }
    }

    @Test func aStuckModelCallIsNotRepeatedForLaterQuestions() async throws {
        let topics = try loadContent().helpTopics
        let calls = InFlightCounter()
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .milliseconds(600),
                                                       ignoresCancellation: true, calls: calls),
                            timeout: .milliseconds(50))
        await r.submit("nothing relevant here", topics: topics)       // times out; the model keeps running
        #expect(r.modelWork.count == 1)
        await r.submit("questura fingerprint photos", topics: topics)
        #expect(r.outcome == .matched(topicID: "fingerprinting", method: .keywords))
        #expect(calls.count == 1)                                     // no second model call was started
        while r.modelWork.count > 0 { try await Task.sleep(for: .milliseconds(20)) }
        await r.submit("where do I sleep", topics: topics)
        #expect(calls.count == 2)                                     // the model is used again once free
    }

    @Test func leavingTheScreenCancelsTheOwnedLookup() async throws {
        let topics = try loadContent().helpTopics
        let r = WorryRouter(classifier: FakeClassifier(answer: "housing", delay: .seconds(5)), timeout: .seconds(10))
        r.start("where do I sleep", topics: topics)
        while r.outcome != .working { await Task.yield() }
        r.cancel()
        #expect(r.outcome == .idle)
        while r.modelWork.count > 0 { await Task.yield() }            // the cancelled model call really ends
    }

    @Test func emptyInputStaysIdle() async throws {
        let r = WorryRouter(classifier: nil)
        await r.submit("   ", topics: try loadContent().helpTopics)
        #expect(r.outcome == .idle)
    }
}

@Suite struct OpeningScene {
    @Test func momentTermsAreGlossaryEntries() throws {
        let p = try loadContent()
        #expect(!p.story.momentTermIDs.isEmpty)
        for id in p.story.momentTermIDs { #expect(p.term(id) != nil, "\(id)") }
        #expect(p.story.momentReconstructionNote.contains("not a transcript"))
    }

    /// Design targets only. Real timing comes from the usability test in docs/USABILITY-TEST.md.
    @Test func designTargetsFitTheStoryAndButtonsSayWhatHappens() {
        let total = DemoSession.Chapter.allCases.map(\.targetSeconds).reduce(0, +)
        #expect((150...170).contains(total))
        let labels = DemoSession.Chapter.allCases.map(\.forwardLabel)
        #expect(Set(labels).count == labels.count)
        #expect(!labels.contains("Continue"))
    }
}

@Suite @MainActor struct DemoStory {
    private func session() throws -> DemoSession {
        DemoSession(content: try loadContent(), clock: clock(2027, 2, 10))
    }

    @Test func branchFollowsConfirmedFacts() {
        #expect(DemoBranch.from(SituationFacts()) == .unsure)
        #expect(DemoBranch.from(SituationFacts(permitApplicationSubmitted: false)) == .notApplied)
        #expect(DemoBranch.from(SituationFacts(permitApplicationSubmitted: true)) == .submitted)
        #expect(DemoBranch.from(SituationFacts(permitApplicationSubmitted: true, permitIssued: true)) == .issued)
        #expect(DemoBranch.from(SituationFacts(firstTaxCodeRequest: false, permitIssued: true), hasAssignedCode: true) == .hasTaxCode)
        #expect(DemoBranch.from(SituationFacts(firstTaxCodeRequest: false, permitIssued: true)) == .issued)
    }

    @Test(arguments: [(DemoSession.PermitAnswer.notApplied, DemoBranch.notApplied),
                      (.appliedWithReceipt, .submitted), (.hasPermit, .issued), (.notSure, .unsure)])
    func everyAnswerLeadsToItsOwnNextMove(answer: DemoSession.PermitAnswer, branch: DemoBranch) throws {
        let d = try session()
        d.answerTaxCode(.firstRequest)
        d.answerPermit(answer)
        #expect(d.permitAnswer == answer)
        #expect(d.branch == branch)
        let move = try #require(d.move)
        // Permit preparation is advised only when no application has been made.
        #expect(move.action.contains("permit kit") == (branch == .notApplied))
    }

    @Test func theAnswerIsChosenByMeaningNotPosition() throws {
        let d = try session()
        d.answerTaxCode(.firstRequest)
        d.answerPermit(.appliedWithReceipt)
        #expect(d.permitAnswerText == "I have submitted my residence-permit application. My residence permit has not yet been issued. These are the documents I currently have: my permit-application receipt.")
        #expect(!d.permitAnswerText.contains("tax code"))
        d.answerPermit(.notSure)
        #expect(d.permitAnswerText == d.content.story.unsureAnswer)
    }

    @Test func rehearsalOffersOnlyHonestAnswers() throws {
        let d = try session()
        d.answerPermit(.hasPermit)
        #expect(d.honestChoices.map(\.id) == ["have-permit", "unsure"])
        d.answerPermit(.notSure)
        #expect(d.honestChoices.map(\.id) == ["unsure"])
        d.choose("submitted")                                  // not offered, so refused
        #expect(d.rehearsal.nodeID == "start")
        d.choose("unsure")
        #expect(d.honestChoices.map(\.id) == ["unsure-still"])     // "none with me" is not confirmed either
    }

    @Test func receiptPossessionMustBeConfirmedToHandItOver() throws {
        let d = try session()
        d.answerPermit(.appliedWithReceipt)
        d.choose("submitted"); d.choose("submitted-continue")
        #expect(d.honestChoices.map(\.id) == ["receipt-yes", "receipt-unsure"])
        d.facts.documents["permit-receipt"] = nil               // changed in "More details"
        #expect(d.rehearsal.nodeID == "start")                  // facts changed: the rehearsal starts again
    }

    @Test func alreadyHavingATaxCodeChangesTheNextMove() throws {
        let d = try session()
        d.answerTaxCode(.alreadyHasOne)
        d.answerPermit(.notApplied)
        #expect(d.branch == .hasTaxCode)
        #expect(d.move?.action.contains("already has") == true)
    }

    @Test func newSentencesAreMarked() throws {
        let d = try session()
        d.answerTaxCode(.firstRequest)
        #expect(d.newSentences == ["I would like to request my first Italian tax code."])
        d.answerPermit(.appliedWithReceipt)
        #expect(d.newSentences.count == 3)                      // submitted, not issued, receipt
        d.answerTaxCode(.notSure)
        #expect(d.newSentences.isEmpty)
        #expect(d.taxCodeAnswer == .notSure)
    }
}

@Suite struct ReadAloud {
    @Test func aLateCancellationFromOldPlaybackIsIgnored() {
        let old = [NSObject(), NSObject()], new = [NSObject(), NSObject()]
        var batch = SpeechBatch()
        batch.start(old.map(ObjectIdentifier.init))
        batch.stop()
        batch.start(new.map(ObjectIdentifier.init))
        batch.cancelled(ObjectIdentifier(old[0]))               // delivered after the new playback began
        #expect(batch.isSpeaking)
        batch.finished(ObjectIdentifier(new[0]))
        #expect(batch.isSpeaking)
        batch.finished(ObjectIdentifier(new[1]))
        #expect(!batch.isSpeaking)
        withExtendedLifetime(old) {}
    }
}

@Suite struct HonestRehearsal {
    private let scene: RehearsalScene
    init() throws { scene = try ContentRepository.loadBundled(bundle: Bundle(for: AppModel.self)).pack.rehearsal }

    private func unsureNodeChoices(_ facts: SituationFacts) throws -> [String] {
        RehearsalEngine.honestChoices(try #require(scene.node("unsure")), facts: facts, scene: scene).map(\.id)
    }

    @Test func receiptKnownTrueFalseAndUnknownThroughTheUncertaintyBranch() throws {
        #expect(try unsureNodeChoices(SituationFacts(permitApplicationSubmitted: true, documents: ["permit-receipt": true]))
                == ["unsure-receipt", "unsure-still"])
        #expect(try unsureNodeChoices(SituationFacts(documents: ["permit-receipt": false])) == ["unsure-none", "unsure-still"])
        #expect(try unsureNodeChoices(SituationFacts()) == ["unsure-still"])
        // A receipt alone does not let Sam claim an application the card has not confirmed.
        #expect(try unsureNodeChoices(SituationFacts(documents: ["permit-receipt": true])) == ["unsure-still"])
    }

    /// Every combination of permit facts: no dead ends, and no offered choice leads to a line the facts contradict.
    @Test func everyFactCombinationHasHonestPathsToAnEnd() throws {
        let values: [Bool?] = [true, false, nil]
        for submitted in values { for issued in values { for receipt in values {
            var f = SituationFacts(permitApplicationSubmitted: submitted, permitIssued: issued)
            f.documents["permit-receipt"] = receipt
            var frontier = [RehearsalEngine.start(scene)]
            var ends = 0
            while let s = frontier.popLast() {
                let node = try #require(scene.node(s.nodeID))
                if node.ends { ends += 1; continue }
                let choices = RehearsalEngine.honestChoices(node, facts: f, scene: scene)
                #expect(!choices.isEmpty, "dead end at \(node.id) for \(f)")
                for c in choices {
                    #expect(RehearsalEngine.isConfirmed(scene.node(c.next)?.claims, facts: f))
                    frontier.append(try #require(RehearsalEngine.choose(c.id, state: s, scene: scene)))
                }
            }
            #expect(ends > 0)
        } } }
    }
}

@Suite @MainActor struct Stage5cFacts {
    @Test func withdrawingAConfirmationClearsTheStatusItImplied() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: true), in: &s, content: pack)
        try StateTransitions.setStatus(.waiting, for: "questura-fingerprinting", in: &s, content: pack)
        try StateTransitions.setFacts(SituationFacts(), in: &s, content: pack)            // "Not sure"
        #expect(s.status(of: "permit-submit") == nil)
        #expect(s.status(of: "questura-fingerprinting") == nil)
        #expect(JourneyEngine(content: pack).plan(state: s, clock: clock(2027, 2, 10)).primary.kind != .task(taskID: "questura-fingerprinting"))
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: false), in: &s, content: pack)
        #expect(s.status(of: "permit-submit") == nil)   // nothing was in progress, so nothing to reset
        try StateTransitions.setStatus(.notStarted, for: "permit-submit", in: &s, content: pack)
        try StateTransitions.setFacts(SituationFacts(), in: &s, content: pack)
        #expect(s.status(of: "permit-submit") == nil)
    }

    @Test func anIssuedPermitEndsFirstApplicationGuidanceButKeepsHistory() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: false)))
        #expect(model.personal.status(of: "permit-submit") == nil)
        #expect(model.setStatus(.notStarted, for: "permit-submit"))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: false, permitIssued: true)))
        #expect(model.route == .outOfScope(.existingItalianPermit))
        #expect(model.taskAccess == .reference)
        #expect(model.engine?.plan(state: model.personal, clock: model.clock).primary.kind == .scope(.existingItalianPermit))
        #expect(model.personal.status(of: "permit-submit") == .notStarted)        // kept, read-only
        #expect(!model.setStatus(.submitted, for: "permit-submit"))
    }

    @Test func returningToTheSupportedRouteRecordsWhatTheCardConfirms() throws {
        var start = JourneyState(); start.profile.situation = .euEEASwiss
        let model = makeModel(InMemoryStateStore(start))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: true)))
        #expect(model.personal.progress.isEmpty)
        #expect(model.updateProfile(pilotProfile, answers: ProgressAnswers()))
        #expect(model.personal.status(of: "permit-submit") == .submitted)
        #expect(model.personal.facts.permitApplicationSubmitted == true)
    }

    @Test func v1DocumentAnswersMigrateOnlyWhereTheMeaningIsTheSame() throws {
        let v1 = #"""
        {"schemaVersion":1,"profile":{"city":"turin","situation":"nonEUStudyVisaD","stayLength":"moreThan90Days"},
         "progress":{
          "questura-fingerprinting":{"status":"notStarted","checklist":{"qf-receipt":true,"qf-originals":true}},
          "permit-submit":{"status":"notStarted","checklist":{"ps-originals":false}},
          "permit-prepare":{"status":"notStarted","checklist":{"pk-enrolment":true}},
          "tax-code":{"status":"notStarted","checklist":{"tc-passport":true,"tc-visa":true}}}}
        """#
        let s = try StateMigrator.migrate(Data(v1.utf8))
        #expect(s.facts.documents["permit-receipt"] == true)
        #expect(s.facts.documents["passport"] == false)            // from "Original passport", not "Passport or national ID"
        #expect(s.facts.documents["visa"] == true)
        #expect(s.facts.documents["enrolment-certificate"] == nil)  // "Admission and enrolment evidence" is ambiguous
        #expect(s.facts.documents["admission-letter"] == nil)
        #expect(s.progress["permit-prepare"]?.checklist["pk-enrolment"] == true)   // kept, recoverable
        let pack = try loadContent()
        let receipt = try #require(pack.task("questura-fingerprinting")?.whatToBring.first { $0.id == "qf-receipt" })
        #expect(JourneyEngine.has(receipt, taskID: "questura-fingerprinting", in: s) == true)
    }
}

@Suite @MainActor struct Stage5cDemo {
    private func session() throws -> DemoSession { DemoSession(content: try loadContent(), clock: clock(2027, 2, 10)) }

    @Test func notAFirstRequestIsNotTheSameAsHavingACode() throws {
        let d = try session()
        d.facts.firstTaxCodeRequest = false                       // "No" in More details
        #expect(d.taxCodeAnswer == nil)
        #expect(d.branch != .hasTaxCode)
        d.answerTaxCode(.alreadyHasOne)
        #expect(d.branch == .hasTaxCode)
        d.answerTaxCode(.notSure)
        #expect(d.branch != .hasTaxCode)
    }

    @Test(arguments: DemoSession.PermitAnswer.allCases)
    func savedQuestionsDoNotAssumeAFirstRequest(answer: DemoSession.PermitAnswer) throws {
        let d = try session()
        d.answerTaxCode(.notSure)
        d.answerPermit(answer)
        let q = try #require(d.move?.supportQuestion)
        #expect(!q.localizedCaseInsensitiveContains("first"))
    }

    @Test func theChangeShowsWhatWasAddedAndRemoved() throws {
        let d = try session()
        d.answerPermit(.appliedWithReceipt)
        d.answerPermit(.notApplied)
        #expect(d.lastChange.added == ["I have not yet applied for a residence permit."])
        #expect(d.lastChange.removed.contains("I have submitted my residence-permit application."))
        #expect(d.lastChange.announcement.contains("No longer says"))
        d.answerPermit(.notSure)
        #expect(d.lastChange.added.isEmpty)
    }

    @Test func theMainButtonFollowsTheExchangeUntilItEnds() throws {
        let d = try session()
        d.answerTaxCode(.firstRequest)
        d.answerPermit(.notApplied)
        #expect(!d.rehearsalEnded)
        while !d.rehearsalEnded, let next = d.honestChoices.first { d.choose(next.id) }
        #expect(d.rehearsalEnded)
    }

    @Test func storyFieldsAreExplicitAndSourcedSeparately() throws {
        let story = try loadContent().story
        #expect(!story.creatorOpeningParagraphs.isEmpty && !story.creatorClosingParagraphs.isEmpty)
        for (_, m) in story.nextMoves {
            #expect(!m.sourcedNote.isEmpty && !m.suggestion.isEmpty && !m.sourceIDs.isEmpty)
            #expect(m.sourcedNote != m.suggestion)
        }
    }
}

// MARK: - Stage 6

@Suite @MainActor struct Stage6Reminders {
    private func appt(day: Int, reminders: [ReminderOffset] = ReminderOffset.allCases, task: String? = nil) -> Appointment {
        Appointment(id: UUID(), title: "Visit", place: "", taskID: task, day: CalendarDay(year: 2027, month: 2, day: day),
                    hour: 10, minute: 0, isSample: false, reminders: reminders)
    }
    private func model(_ fake: FakeScheduler, _ state: JourneyState = pilotState()) -> AppModel {
        makeModel(InMemoryStateStore(state), scheduler: fake)
    }

    @Test func aFailureDoesNotStopTheNextOperation() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        let m = model(fake)
        let a = appt(day: 20), b = appt(day: 21)
        fake.failingIDs = [ReminderService.identifier(a.id, .dayBeforeEvening)]
        guard case .failed = await m.saveAppointment(a) else { Issue.record("expected failure"); return }
        #expect(await m.saveAppointment(b) == .scheduled(2))
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: b.id)))
    }

    @Test func deletingThenRecordingANewAppointmentKeepsOnlyTheNewOne() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        let m = model(fake)
        let a = appt(day: 20), b = appt(day: 22)
        _ = await m.saveAppointment(a)
        #expect(m.deleteAppointment(a.id))
        #expect(await m.saveAppointment(b) == .scheduled(2))
        await m.reminders.idle()
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: b.id)))
    }

    /// A stalled system call is reported (`.delayed`) instead of hanging the screen, and the queue
    /// keeps its order: work behind it waits, then runs, and a delete still wins.
    @Test func aStalledSchedulerIsReportedAndTheQueueRecoversInOrder() async {
        let fake = FakeScheduler(); fake.auth = .authorized; fake.addGate = Gate()
        let m = model(fake)
        m.reminders.responseTimeout = .milliseconds(100)
        let a = appt(day: 20), b = appt(day: 21)
        #expect(await m.saveAppointment(a) == .delayed)
        #expect(await m.saveAppointment(b) == .delayed)       // queued behind the stalled call
        #expect(m.deleteAppointment(a.id))
        #expect(fake.pending.isEmpty)                         // nothing ran out of order
        fake.addGate?.open()
        await m.reminders.idle()
        #expect(Set(fake.pending.keys) == Set(ReminderService.identifiers(for: b.id)))
    }

    @Test func thePermissionPromptIsNotCutShort() async throws {
        let fake = FakeScheduler(); fake.requestGate = Gate()
        let m = model(fake)
        // Long enough for the prompt to appear before the first deadline, even under a loaded test run.
        // (If the system is slow *before* the prompt appears, `.delayed` is the honest answer.)
        m.reminders.responseTimeout = .milliseconds(400)
        let a = appt(day: 20)
        let saving = Task { await m.saveAppointment(a) }
        await fake.requestGate?.untilWaiting()
        try await Task.sleep(for: .milliseconds(1000))        // the student reads the prompt past two deadlines
        fake.requestGate?.open()
        let result = await saving.value
        #expect(result == .scheduled(2), "\(result)")
    }

    @Test func completingAStepFromTheProfileClearsItsRemindersLikeMyJourneyDoes() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        let m = model(fake)
        let a = appt(day: 20, task: "health-cover")
        #expect(await m.saveAppointment(a) == .scheduled(2))
        var answers = ProgressAnswers(); answers.healthCover = .haveEvidence
        #expect(m.updateProfile(pilotProfile, answers: answers))
        await m.reminders.idle()
        #expect(fake.pending.isEmpty)
        #expect(m.personal.appointments.first?.reminders.isEmpty == true)
        #expect(m.personal.appointments.count == 1)           // the record stays
    }

    @Test func aReminderChosenLaterForAFinishedStepIsLeftAlone() async {
        let fake = FakeScheduler(); fake.auth = .authorized
        let m = model(fake)
        #expect(m.setStatus(.completed, for: "health-cover"))
        let a = appt(day: 20, task: "health-cover")
        #expect(await m.saveAppointment(a) == .scheduled(2))
        #expect(m.updateFacts(SituationFacts(newlyArrived: true)))   // an unrelated edit
        await m.reminders.idle()
        #expect(fake.pending.count == 2)
    }
}

@Suite struct Stage6Rehearsal {
    private let scene: RehearsalScene
    init() throws { scene = try loadContent().rehearsal }

    /// Every fact a patch can state, found by reflection, so a new `FactPatch` property is noticed
    /// here without anyone updating this test. The 27-state walk covers exactly these.
    @Test func theWalkCoversEveryFactTheContentCanState() {
        var dims: Set<String> = []
        func unwrap(_ v: Any) -> Any? {
            let m = Mirror(reflecting: v)
            return m.displayStyle == .optional ? m.children.first?.value : v
        }
        func note(_ p: FactPatch?) {
            guard let p else { return }
            for child in Mirror(reflecting: p).children {
                guard let label = child.label, let value = unwrap(child.value) else { continue }
                dims.insert(label == "documentID" ? "document:\(value)" : label)
            }
        }
        for n in scene.nodes { note(n.claims); n.choices.forEach { note($0.patch); note($0.requires) } }
        #expect(dims == ["permitIssued", "permitApplicationSubmitted", "document:permit-receipt", "documentHave"])
    }

    // Meaning rules written by hand from the displayed words, independent of patch / requires / claims.
    // Every student line and every choice must appear in exactly one of these lists.
    // Limitation: these rules are keyed by ID. If the words under an existing ID change, a person must
    // re-read the rule; the test cannot understand new wording by itself.
    private static let receiptTrue: @Sendable (SituationFacts) -> Bool = { $0.documents["permit-receipt"] == true }
    private static let receiptFalse: @Sendable (SituationFacts) -> Bool = { $0.documents["permit-receipt"] == false }
    private static let factualChoices: [String: @Sendable (SituationFacts) -> Bool] = [
        "have-permit": { $0.permitIssued == true },                 // "I have the permit."
        "submitted": { $0.permitApplicationSubmitted == true },     // "I have submitted an application."
        "not-applied": { $0.permitApplicationSubmitted == false },  // "I have not applied yet."
        "unsure-receipt": receiptTrue,                              // "I have a receipt from the post office."
        "unsure-not-applied": { $0.permitApplicationSubmitted == false },
        "unsure-none": receiptFalse,                                // "I do not have the post-office receipt with me."
        "receipt-yes": receiptTrue,                                 // "Yes, I have it with me."
        "receipt-no": receiptFalse,                                 // "No, I did not bring it today."
    ]
    /// Uncertainty about the student's own knowledge, or a request: claims no fact.
    private static let nonAssertiveChoices: Set<String> = ["unsure", "unsure-still", "receipt-unsure"]
    private static let factualLines: [String: @Sendable (SituationFacts) -> Bool] = [
        "submitted": { $0.permitApplicationSubmitted == true },
        "not-applied": { $0.permitApplicationSubmitted == false },
        "have-permit": { $0.permitIssued == true },
        "missing": receiptFalse,                                    // "I do not have the receipt with me today."
        "none-with-me": receiptFalse,                               // "I do not have the post-office receipt with me."
    ]
    private static let nonAssertiveLines: Set<String> = ["still-unsure", "receipt-unsure", "next-step"]

    @Test func everyStudentLineAndChoiceIsClassified() {
        let choices = scene.nodes.flatMap(\.choices)
        for c in choices where c.label == "Next line" {
            #expect(!Self.factualChoices.keys.contains(c.id))   // "Next line" moves on; it says nothing
        }
        let choiceIDs = Set(choices.filter { $0.label != "Next line" }.map(\.id))
        #expect(Set(Self.factualChoices.keys).isDisjoint(with: Self.nonAssertiveChoices))   // exactly one class
        #expect(Set(Self.factualLines.keys).isDisjoint(with: Self.nonAssertiveLines))
        #expect(choiceIDs == Set(Self.factualChoices.keys).union(Self.nonAssertiveChoices))
        let lineIDs = Set(scene.nodes.filter { $0.speaker == .student }.map(\.id))
        #expect(lineIDs == Set(Self.factualLines.keys).union(Self.nonAssertiveLines))
        for id in Self.nonAssertiveLines { #expect(scene.node(id)?.claims == nil, "\(id)") }
    }

    @Test func noReachableLineOrOfferedChoiceSaysSomethingUnconfirmed() throws {
        let values: [Bool?] = [true, false, nil]
        for submitted in values { for issued in values { for receipt in values {
            var f = SituationFacts(permitApplicationSubmitted: submitted, permitIssued: issued)
            f.documents["permit-receipt"] = receipt
            var frontier = [RehearsalEngine.start(scene)], seen: Set<String> = []
            while let st = frontier.popLast() {
                guard seen.insert(st.nodeID).inserted else { continue }
                if let rule = Self.factualLines[st.nodeID] { #expect(rule(f), "line \(st.nodeID) reached with \(f)") }
                let node = try #require(scene.node(st.nodeID))
                for c in RehearsalEngine.honestChoices(node, facts: f, scene: scene) {
                    if let rule = Self.factualChoices[c.id] { #expect(rule(f), "choice \(c.id) offered with \(f)") }
                    frontier.append(try #require(RehearsalEngine.choose(c.id, state: st, scene: scene)))
                }
            }
        } } }
    }

    /// The narrowed line no longer says anything about papers other than the receipt.
    @Test func theNoReceiptLineIsAboutTheReceiptOnly() throws {
        let line = try #require(scene.node("none-with-me")).text.lowercased()
        let label = try #require(scene.nodes.flatMap(\.choices).first { $0.id == "unsure-none" }).label.lowercased()
        for text in [line, label] {
            #expect(text.contains("receipt"))
            #expect(!text.contains("any of these") && !text.contains("none of these"))
        }
    }
}

@Suite @MainActor struct Stage6DemoRehearsal {
    @Test func changingTheAnswerRestartsTheExchangeAndBackStaysHonest() throws {
        let d = DemoSession(content: try loadContent(), clock: clock(2027, 2, 10))
        d.answerTaxCode(.firstRequest)
        d.answerPermit(.appliedWithReceipt)
        while !d.rehearsalEnded, let c = d.honestChoices.first { d.choose(c.id) }
        d.rehearsalBack()
        #expect(!d.honestChoices.isEmpty)
        d.answerPermit(.notSure)                                   // changed mid-exchange
        #expect(d.rehearsal == RehearsalEngine.start(d.content.rehearsal))
        #expect(!d.honestChoices.contains { $0.id == "unsure-receipt" || $0.id == "receipt-yes" })
        d.restartRehearsal()
        for c in d.honestChoices { #expect(c.id != "receipt-yes" && c.id != "unsure-receipt") }
    }
}

@Suite @MainActor struct Stage6Facts {
    @Test func normalisingTwiceChangesNothing() throws {
        let pack = try loadContent()
        var s = pilotState()
        try StateTransitions.setFacts(SituationFacts(permitApplicationSubmitted: true), in: &s, content: pack)
        try StateTransitions.alignProgressWithFacts(&s, content: pack)
        let once = s
        try StateTransitions.alignProgressWithFacts(&s, content: pack)
        StateTransitions.alignFactsWithProgress(&s)
        #expect(s == once)
    }

    @Test func anUnrelatedEditDoesNotBringBackAWithdrawnAnswer() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: true)))
        #expect(model.updateFacts(SituationFacts()))                           // "Not sure"
        var f = model.personal.facts; f.documents["passport"] = true
        #expect(model.updateFacts(f))
        #expect(model.personal.facts.permitApplicationSubmitted == nil)
        #expect(model.personal.status(of: "permit-submit") == nil)
    }

    @Test func leavingTheSupportedRouteKeepsRecordsButNotTheChecklist() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        _ = model.addInstruction(.note, detail: "Desk closed on Friday")
        var other = pilotProfile; other.situation = .euEEASwiss
        #expect(model.updateProfile(other, answers: ProgressAnswers()))
        #expect(model.personal.instructions.count == 1)
        #expect(model.taskAccess == .reference)
        #expect(!model.setStatus(.completed, for: "tax-code"))
    }
}

@Suite @MainActor struct AfterTheVisit {
    private let engine: JourneyEngine
    init() throws { engine = JourneyEngine(content: try loadContent()) }

    @Test func aDocumentToBringBecomesTodaysStepInTheStudentsWords() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let id = try #require(model.addInstruction(.bringDocument, detail: "a copy", documentID: "visa"))
        let plan = engine.plan(state: model.personal, clock: model.clock)
        #expect(plan.primary.kind == .instruction(id))
        #expect(plan.primary.title == "Bring: Study visa (a copy)")
        #expect(model.personal.facts.documents["visa"] == nil)          // asked for is not "have it"
        #expect(model.setInstructionResolved(id, true))
        #expect(model.personal.facts.documents["visa"] == nil)          // done is not "have it" either
        #expect(model.personal.progress.isEmpty)                        // and completes no official step
        #expect(engine.plan(state: model.personal, clock: model.clock).primary.kind != .instruction(id))
    }

    @Test func theEarliestReadyByDateComesFirstAndNotesAreNotSteps() throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        _ = model.addInstruction(.note, detail: "Unsure what they said")
        let late = try #require(model.addInstruction(.bringDocument, detail: "photos", prepareBy: CalendarDay(year: 2027, month: 2, day: 25)))
        let soon = try #require(model.addInstruction(.bringDocument, detail: "copies", prepareBy: CalendarDay(year: 2027, month: 2, day: 12)))
        #expect(JourneyEngine.openInstructions(model.personal).map(\.id) == [soon, late])
        #expect(engine.plan(state: model.personal, clock: model.clock).primary.reason.contains("12/2/2027"))
    }

    @Test func comeBackLaterAsksForTheDateUntilTheAppointmentIsRecorded() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let id = try #require(model.addInstruction(.attendAppointment, detail: "fingerprints"))
        var plan = engine.plan(state: model.personal, clock: model.clock)
        #expect(plan.primary.title == "Record the date of your next appointment")
        #expect(plan.primary.reason.contains("does not guess"))
        // The editor was cancelled: nothing is linked, so the step stays on Today.
        #expect(!model.linkFollowUp(instructionID: id, appointmentID: UUID()))
        #expect(model.personal.instructions[0].followUpAppointmentID == nil && !model.personal.instructions[0].resolved)
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 3, day: 3),
                               hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(appt)
        #expect(model.linkFollowUp(instructionID: id, appointmentID: appt.id))
        #expect(model.personal.instructions[0].resolved)
        plan = engine.plan(state: model.personal, clock: model.clock)
        #expect(plan.primary.kind != .instruction(id))
    }

    @Test func anApproachingVisitListsWhatStaffAskedToBring() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 2, day: 14),
                               hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(appt)
        _ = model.addInstruction(.bringDocument, detail: "4 photos", forAppointmentID: appt.id)
        let plan = engine.plan(state: model.personal, clock: model.clock)
        #expect(plan.primary.kind == .appointment(appt.id))
        #expect(plan.primary.reason.contains("Staff asked you to bring: 4 photos"))
    }

    // Codex A: an editor opened before "Done" must not undo it, nor drop a follow-up link.
    @Test func anOlderEditorDraftCannotUndoDoneOrTheFollowUpLink() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let bring = try #require(model.addInstruction(.bringDocument, detail: "copy"))
        var draft = AppModel.InstructionEdit(try #require(model.personal.instructions.first { $0.id == bring }))
        #expect(model.setInstructionResolved(bring, true))                 // changed after the draft was made
        draft.detail = "  two copies  "
        #expect(model.editInstruction(bring, draft))
        let saved = try #require(model.personal.instructions.first { $0.id == bring })
        #expect(saved.resolved && saved.detail == "two copies" && saved.kind == .bringDocument)

        let back = try #require(model.addInstruction(.attendAppointment, detail: "fingerprints"))
        let stale = AppModel.InstructionEdit(try #require(model.personal.instructions.first { $0.id == back }))
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 3, day: 3),
                               hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(appt)
        #expect(model.linkFollowUp(instructionID: back, appointmentID: appt.id))
        #expect(model.editInstruction(back, stale))
        let linked = try #require(model.personal.instructions.first { $0.id == back })
        #expect(linked.followUpAppointmentID == appt.id && linked.resolved)
    }

    @Test func aFailedEditChangesNothing() throws {
        let store = FailingStore(pilotState()); store.failSave = false
        let model = makeModel(store)
        let id = try #require(model.addInstruction(.bringDocument, detail: "copy"))
        store.failSave = true
        #expect(!model.editInstruction(id, .init(detail: "changed", documentID: nil, prepareBy: nil, forAppointmentID: nil)))
        #expect(model.personal.instructions.first?.detail == "copy")
        #expect(model.notice != nil)
    }

    // Codex B: the follow-up lifecycle.
    private func recordedFollowUp(_ model: AppModel) async throws -> (UUID, Appointment) {
        let id = try #require(model.addInstruction(.attendAppointment, detail: "fingerprints"))
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 3, day: 3),
                               hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(appt)
        #expect(model.linkFollowUp(instructionID: id, appointmentID: appt.id))
        return (id, appt)
    }

    @Test func deletingTheRecordedAppointmentAsksForTheDateAgain() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let (id, appt) = try await recordedFollowUp(model)
        #expect(model.followUpInstruction(for: appt.id)?.id == id)
        #expect(model.deleteAppointment(appt.id, followUp: .recordAgain))
        let i = try #require(model.personal.instructions.first)
        #expect(!i.resolved && i.followUpAppointmentID == nil)
        #expect(engine.plan(state: model.personal, clock: model.clock).primary.title == "Record the date of your next appointment")
    }

    @Test func deletingItAsNoLongerNeededKeepsItDone() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let (id, appt) = try await recordedFollowUp(model)
        #expect(model.deleteAppointment(appt.id, followUp: .noLongerNeeded))
        let i = try #require(model.personal.instructions.first { $0.id == id })
        #expect(i.resolved && i.followUpAppointmentID == nil)
        #expect(JourneyEngine.openInstructions(model.personal).isEmpty)
    }

    @Test func reopeningMeansRecordItAgainAndKeepsTheOldAppointment() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let (id, appt) = try await recordedFollowUp(model)
        #expect(model.setInstructionResolved(id, false))
        #expect(model.personal.instructions.first?.followUpAppointmentID == nil)
        #expect(model.personal.appointments.contains { $0.id == appt.id })
        #expect(engine.plan(state: model.personal, clock: model.clock).primary.kind == .instruction(id))
    }

    @Test func aLinkToAMissingAppointmentNeverHidesAnOpenInstruction() throws {
        var s = pilotState()      // e.g. data written by an earlier build
        s.instructions = [StaffInstruction(id: UUID(), kind: .attendAppointment, detail: "", recordedOn: CalendarDay(year: 2027, month: 2, day: 9),
                                           resolved: false, followUpAppointmentID: UUID())]
        #expect(JourneyEngine.openInstructions(s).count == 1)
        #expect(engine.plan(state: s, clock: clock(2027, 2, 10)).primary.kind == .instruction(s.instructions[0].id))
    }

    @Test func recordingADifferentDateRelinks() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let (id, first) = try await recordedFollowUp(model)
        let second = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 3, day: 9),
                                 hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(second)
        #expect(model.linkFollowUp(instructionID: id, appointmentID: second.id))
        #expect(model.followUpInstruction(for: second.id)?.id == id && model.followUpInstruction(for: first.id) == nil)
        #expect(model.deleteAppointment(first.id))                       // the old one no longer affects it
        #expect(model.personal.instructions.first?.resolved == true)
    }

    @Test func deletingAVisitKeepsWhatToBringButUnlinksIt() async throws {
        let model = makeModel(InMemoryStateStore(pilotState()))
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 2, day: 14),
                               hour: 9, minute: 0, isSample: false, reminders: [])
        _ = await model.saveAppointment(appt)
        let id = try #require(model.addInstruction(.bringDocument, detail: "photos", forAppointmentID: appt.id))
        #expect(model.deleteAppointment(appt.id))
        let i = try #require(model.personal.instructions.first { $0.id == id })
        #expect(!i.resolved && i.forAppointmentID == nil)
    }

    @Test func aSavedStage6OrphanIsReopenedWithAnExplanationAndNothingElseChanges() throws {
        var s = pilotState()
        let orphan = StaffInstruction(id: UUID(), kind: .attendAppointment, detail: "fingerprints",
                                      recordedOn: CalendarDay(year: 2027, month: 2, day: 1), resolved: true,
                                      followUpAppointmentID: UUID())                  // appointment deleted by Stage 6
        let keptAppt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 3, day: 3),
                                   hour: 9, minute: 0, isSample: false, reminders: [])
        let linked = StaffInstruction(id: UUID(), kind: .attendAppointment, detail: "", recordedOn: CalendarDay(year: 2027, month: 2, day: 1),
                                      resolved: true, followUpAppointmentID: keptAppt.id)
        let doneBring = StaffInstruction(id: UUID(), kind: .bringDocument, detail: "photos",
                                         recordedOn: CalendarDay(year: 2027, month: 2, day: 1), resolved: true)
        s.appointments = [keptAppt]
        s.instructions = [orphan, linked, doneBring]
        let url = tempURL()
        try FileStateStore(url: url).save(s)                                          // a real saved file
        let model = makeModel(FileStateStore(url: url))
        let repaired = try #require(model.personal.instructions.first { $0.id == orphan.id })
        #expect(!repaired.resolved && repaired.followUpAppointmentID == nil && repaired.recordedAppointmentMissing == true)
        #expect(model.personal.instructions.first { $0.id == linked.id } == linked)    // untouched
        #expect(model.personal.instructions.first { $0.id == doneBring.id } == doneBring)
        let plan = engine.plan(state: model.personal, clock: model.clock)
        #expect(plan.primary.kind == .instruction(orphan.id))
        #expect(plan.primary.reason.contains("no longer in the app"))
        #expect(try FileStateStore(url: url).load().instructions.first { $0.id == orphan.id }?.resolved == false)   // saved
        #expect(model.setInstructionResolved(orphan.id, true))                         // dismissed explicitly
        #expect(model.personal.instructions.first { $0.id == orphan.id }?.recordedAppointmentMissing == nil)
    }

    @Test func instructionsSavedBeforeStage6StillLoad() throws {
        let json = #"{"id":"\#(UUID().uuidString)","kind":"bringDocument","detail":"x","recordedOn":{"year":2027,"month":2,"day":1},"resolved":false}"#
        let i = try JSONDecoder().decode(StaffInstruction.self, from: Data(json.utf8))
        #expect(i.prepareBy == nil && i.forAppointmentID == nil && i.followUpAppointmentID == nil)
    }
}

@Suite struct SourceTrust {
    @Test func aReadingDateIsNeverShownAsAPersonsCheck() throws {
        for s in try loadContent().sources where s.editorialStatus != .reviewedByAuthor {
            #expect(!s.checkLine.contains("Checked by a person"))
        }
    }
}

@Suite @MainActor struct ReminderLiveness {
    private func appt(day: Int) -> Appointment {
        Appointment(id: UUID(), title: "Visit", place: "", taskID: nil, day: CalendarDay(year: 2027, month: 2, day: day),
                    hour: 10, minute: 0, isSample: false, reminders: ReminderOffset.allCases)
    }

    /// A call that never returns: every caller still gets an answer in bounded time, the backlog is
    /// visible, and when the system finally answers, the work runs in order with no stale reminder.
    @Test func aNeverReturningCallIsBoundedVisibleAndRecoversCleanly() async throws {
        let fake = FakeScheduler(); fake.auth = .authorized; fake.addGate = Gate()
        let model = makeModel(InMemoryStateStore(pilotState()), scheduler: fake)
        model.reminders.responseTimeout = .milliseconds(100)
        let a = appt(day: 20)
        #expect(await model.saveAppointment(a) == .delayed)
        #expect(model.deleteAppointment(a.id))                       // returns at once
        #expect(await model.reminders.reconcile { [] } == .waiting)  // bounded, not finished
        while !model.remindersWaiting { try await Task.sleep(for: .milliseconds(20)) }
        fake.addGate?.open()                                         // the late completion arrives
        await model.reminders.drained()
        while model.remindersWaiting { try await Task.sleep(for: .milliseconds(20)) }
        #expect(fake.pending.isEmpty)                                // the late add was removed by the queued cancel
    }

    @Test func deletingAllDataAnswersEvenIfTheSystemIsStuck() async throws {
        let fake = FakeScheduler(); fake.auth = .authorized
        let model = makeModel(InMemoryStateStore(pilotState()), scheduler: fake)
        model.reminders.responseTimeout = .milliseconds(100)
        let a = appt(day: 20)
        #expect(await model.saveAppointment(a) == .scheduled(2))
        fake.pendingGate = Gate()
        #expect(await model.deletePersonalData())
        #expect(model.notice?.message.contains("waiting for the system") == true)
        #expect(model.personal.appointments.isEmpty)
        fake.pendingGate?.open()
        await model.reminders.drained()
        #expect(fake.pending.isEmpty)
    }

    // Restart recovery. Each test leaves the "system" (a fake that outlives the first launch) in the
    // exact state an interrupted operation would, then relaunches with a fresh model on the same store.
    private func relaunch(_ store: StateStore, system: FakeScheduler) async -> AppModel {
        let m = makeModel(store, scheduler: system)
        await m.reconcileReminders()
        return m
    }

    /// Interrupted deletion: a launch check was stuck, the delete's cancel queued behind it, the app quit.
    @Test func restartFinishesAnInterruptedDeletion() async throws {
        let store = InMemoryStateStore(pilotState())
        let system = FakeScheduler(); system.auth = .authorized
        let first = makeModel(store, scheduler: system)
        first.reminders.responseTimeout = .milliseconds(50)
        let a = appt(day: 20)
        #expect(await first.saveAppointment(a) == .scheduled(2))
        system.pendingGate = Gate()
        let stuck = Task { await first.reminders.reconcile { [] } }          // never answers
        await system.pendingGate?.untilWaiting()
        #expect(first.deleteAppointment(a.id))                                // cancel queued behind it
        #expect(system.pending.count == 2)                                    // the app quits here
        let after = FakeScheduler(); after.auth = .authorized; after.pending = system.pending
        let relaunched = await relaunch(store, system: after)
        #expect(after.pending.isEmpty)
        #expect(!relaunched.remindersNeedRetry)
        system.pendingGate?.open(); _ = await stuck.value
    }

    /// Interrupted initial scheduling: the first add never returned, nothing was scheduled.
    @Test func restartRestoresAnInterruptedFirstScheduling() async throws {
        let store = InMemoryStateStore(pilotState())
        let system = FakeScheduler(); system.auth = .authorized; system.addGate = Gate()
        let first = makeModel(store, scheduler: system)
        first.reminders.responseTimeout = .milliseconds(50)
        let a = appt(day: 20)
        #expect(await first.saveAppointment(a) == .delayed)
        #expect(system.pending.isEmpty)                                       // the app quits here
        let after = FakeScheduler(); after.auth = .authorized
        let relaunched = await relaunch(store, system: after)
        let planned = Dictionary(uniqueKeysWithValues: relaunched.reminders.plannedReminders(for: a).map {
            (ReminderService.identifier(a.id, $0.0), $0.1) })
        #expect(after.pending == planned)
        #expect(after.requestCount == 0)
        system.addGate?.open()
    }

    /// Interrupted date change: the edit was queued behind a stuck call; the old dates (same IDs) remained.
    @Test func restartReplacesRemindersLeftWithAnOldDate() async throws {
        let store = InMemoryStateStore(pilotState())
        let system = FakeScheduler(); system.auth = .authorized
        let first = makeModel(store, scheduler: system)
        first.reminders.responseTimeout = .milliseconds(50)
        var a = appt(day: 20)
        #expect(await first.saveAppointment(a) == .scheduled(2))
        system.pendingGate = Gate()
        let stuck = Task { await first.reminders.reconcile { [] } }
        await system.pendingGate?.untilWaiting()
        a.day = CalendarDay(year: 2027, month: 2, day: 24)
        #expect(await first.saveAppointment(a) == .delayed)                   // saved; reminders not moved
        let old = system.pending                                              // the app quits here
        let after = FakeScheduler(); after.auth = .authorized; after.pending = old
        let relaunched = await relaunch(store, system: after)
        let planned = Dictionary(uniqueKeysWithValues: relaunched.reminders.plannedReminders(for: a).map {
            (ReminderService.identifier(a.id, $0.0), $0.1) })
        #expect(Set(after.pending.keys) == Set(old.keys))                      // same IDs
        #expect(after.pending == planned)                                     // new dates
        system.pendingGate?.open(); _ = await stuck.value
    }

    /// Without permission, launch never prompts: it offers "Set them now", and only that may prompt.
    @Test func restartNeverPromptsAndOffersARetry() async throws {
        var state = pilotState()
        let a = appt(day: 20)
        state.appointments = [a]
        let store = InMemoryStateStore(state)
        let after = FakeScheduler()                                           // permission not yet asked
        let relaunched = await relaunch(store, system: after)
        #expect(after.requestCount == 0 && after.pending.isEmpty)
        #expect(relaunched.remindersNeedRetry)
        await relaunched.retryReminders()                                     // the student tapped it
        #expect(after.requestCount == 1 && after.pending.count == 2)
        #expect(!relaunched.remindersNeedRetry)
    }

    @Test func restartRespectsNotificationsBeingOff() async throws {
        var state = pilotState(); state.appointments = [appt(day: 20)]
        let after = FakeScheduler(); after.auth = .denied
        let relaunched = await relaunch(InMemoryStateStore(state), system: after)
        #expect(!relaunched.remindersNeedRetry && after.pending.isEmpty)
    }

    /// Only the request that opened the permission prompt waits past the deadline.
    @Test func aQueuedCallerDoesNotInheritThePromptException() async throws {
        let fake = FakeScheduler(); fake.requestGate = Gate()
        let model = makeModel(InMemoryStateStore(pilotState()), scheduler: fake)
        model.reminders.responseTimeout = .milliseconds(300)
        let a = appt(day: 20), b = appt(day: 21)
        let first = Task { await model.saveAppointment(a) }
        await fake.requestGate?.untilWaiting()
        #expect(await model.saveAppointment(b) == .delayed)          // queued behind the open prompt
        fake.requestGate?.open()
        #expect(await first.value == .scheduled(2))
        await model.reminders.drained()
        #expect(fake.pending.count == 4)
    }
}
