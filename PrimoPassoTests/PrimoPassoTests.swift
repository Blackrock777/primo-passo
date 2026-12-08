import Foundation
import Testing
@testable import PrimoPasso

private func loadContent() throws -> ContentPack {
    try ContentRepository.loadBundled(bundle: Bundle(for: AppModel.self)).pack
}

private let pilot = StudentProfile(city: .turin, institution: .polito, situation: .nonEUStudyVisaD,
                                   stayLength: .moreThan90Days, hasOfficialTaxCode: false, permitStage: .notStarted)

private func clock(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> FixedClock {
    FixedClock(now: RomeTime.date(day: CalendarDay(year: y, month: m, day: d), hour: h, minute: 0)!)
}

// MARK: Content integrity

@Suite struct ContentIntegrity {
    @Test func bundledContentValidates() throws {
        let pack = try loadContent()
        #expect(ContentRepository.validate(pack).isEmpty)
        #expect(pack.locale == "en")
    }

    @Test func everySourceHasScopeAndReviewDate() throws {
        for s in try loadContent().sources {
            #expect(!s.scope.isEmpty)
            #expect(s.researchDate.count == 10)
        }
    }

    @Test func pisaHasNoInventedContactChannel() throws {
        let pisa = try #require(try loadContent().resources.first { $0.id == "pisa" })
        #expect(pisa.contactVerification == .toBeConfirmed)
        #expect(!pisa.contactNote.lowercased().contains("t.me"))
        #expect(!pisa.contactNote.lowercased().contains("http"))
    }

    @Test func validatorCatchesBrokenReferencesAndCycles() throws {
        let data = try Data(contentsOf: Bundle(for: AppModel.self).url(forResource: "content-en", withExtension: "json")!)
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var tasks = try #require(json["tasks"] as? [[String: Any]])
        tasks[0]["sourceIDs"] = ["does-not-exist"]
        tasks[0]["prerequisites"] = ["permit-submit"]   // tax-code -> permit-submit -> permit-prepare: no cycle yet
        if let i = tasks.firstIndex(where: { $0["id"] as? String == "permit-prepare" }) {
            tasks[i]["prerequisites"] = ["tax-code"]      // now a cycle
        }
        json["tasks"] = tasks
        let broken = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: ContentError.self) { try ContentRepository.load(data: broken) }
        let pack = try JSONDecoder().decode(ContentPack.self, from: broken)
        let problems = ContentRepository.validate(pack)
        #expect(problems.contains { $0.contains("missing source does-not-exist") })
        #expect(problems.contains { $0.contains("cycle") })
    }
}

// MARK: Route selection

@Suite struct RouteSelection {
    @Test func pilotRouteIsSupported() {
        #expect(JourneyEngine.route(for: pilot) == .supportedPilot)
    }

    @Test(arguments: [
        (Situation.euEEASwiss, ScopeReason.euEEASwiss),
        (.existingItalianPermit, .existingItalianPermit),
        (.mobilityFromEUCountry, .euMobility),
        (.otherOrUnsure, .unsureSituation),
    ])
    func otherSituationsAreOutOfScope(situation: Situation, reason: ScopeReason) {
        var p = pilot; p.situation = situation
        #expect(JourneyEngine.route(for: p) == .outOfScope(reason))
    }

    @Test func otherCityAndShortStayAreOutOfScope() {
        var city = pilot; city.city = .other
        #expect(JourneyEngine.route(for: city) == .outOfScope(.otherCity))
        var short = pilot; short.stayLength = .upTo90Days
        #expect(JourneyEngine.route(for: short) == .outOfScope(.shortStay))
    }

    @Test func emptyProfileNeedsMoreInfo() {
        #expect(JourneyEngine.route(for: StudentProfile()) == .needsMoreInfo)
    }

    @Test func outOfScopeNeverGetsThePermitChecklist() throws {
        let engine = JourneyEngine(content: try loadContent())
        var p = pilot; p.situation = .euEEASwiss
        let plan = engine.plan(profile: p, progress: [:], appointments: [], clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .scope(.euEEASwiss))
        #expect(plan.parallel.isEmpty)
        #expect(plan.timingNote == nil)
    }
}

// MARK: Next action & dependencies

@Suite struct NextActionRules {
    @Test func taxCodeDoesNotGatePermitPreparation() throws {
        let engine = JourneyEngine(content: try loadContent())
        let plan = engine.plan(profile: pilot, progress: [:], appointments: [], clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .task(taskID: "tax-code"))
        #expect(plan.parallel.contains { $0.kind == .task(taskID: "permit-prepare") })
        #expect(plan.parallel.count <= 2)
    }

    @Test func submitIsBlockedUntilKitReadyButStillBrowsable() throws {
        let content = try loadContent()
        let engine = JourneyEngine(content: content)
        let submit = try #require(content.tasks.first { $0.id == "permit-submit" })
        #expect(engine.isBlocked(submit, profile: pilot, progress: [:]))
        let ready = ["permit-prepare": TaskProgress(status: .completed)]
        #expect(!engine.isBlocked(submit, profile: pilot, progress: ready))
    }

    @Test func submittedIsNotCompleted() throws {
        let engine = JourneyEngine(content: try loadContent())
        var p = pilot; p.permitStage = .submitted
        #expect(engine.effectiveStatus(of: "permit-submit", profile: p, progress: [:]) == .submitted)
        #expect(engine.effectiveStatus(of: "questura-fingerprinting", profile: p, progress: [:]) == .notStarted)
    }

    @Test func existingTaxCodeIsUsedNotDuplicated() throws {
        let engine = JourneyEngine(content: try loadContent())
        var p = pilot; p.hasOfficialTaxCode = true
        let plan = engine.plan(profile: p, progress: [:], appointments: [], clock: clock(2027, 2, 10))
        #expect(plan.primary.kind != .task(taskID: "tax-code"))
        #expect(!plan.parallel.contains { $0.kind == .task(taskID: "tax-code") })
    }

    @Test func needsHelpBecomesHelpAction() throws {
        let engine = JourneyEngine(content: try loadContent())
        let plan = engine.plan(profile: pilot, progress: ["permit-prepare": TaskProgress(status: .needsHelp)],
                               appointments: [], clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .getHelp(taskID: "permit-prepare"))
    }

    @Test func upcomingAppointmentBecomesPrimary() throws {
        let engine = JourneyEngine(content: try loadContent())
        let appt = Appointment(id: UUID(), title: "Questura", place: "", taskID: nil,
                               day: CalendarDay(year: 2027, month: 2, day: 12), hour: 10, minute: 0,
                               isSample: false, reminders: [])
        let plan = engine.plan(profile: pilot, progress: [:], appointments: [appt], clock: clock(2027, 2, 10))
        #expect(plan.primary.kind == .appointment(appt.id))
        let past = engine.plan(profile: pilot, progress: [:], appointments: [appt], clock: clock(2027, 2, 13))
        #expect(past.primary.kind != .appointment(appt.id))
    }

    @Test func timingNeverFabricatesADeadline() throws {
        let engine = JourneyEngine(content: try loadContent())
        let unknown = try #require(engine.timingNote(profile: pilot, clock: clock(2027, 2, 10)))
        #expect(unknown.contains("eight working days"))
        var late = pilot; late.arrivalDay = CalendarDay(year: 2026, month: 12, day: 1)
        let lateNote = try #require(engine.timingNote(profile: late, clock: clock(2027, 2, 10)))
        #expect(lateNote.contains("outside the period"))
        var recent = pilot; recent.arrivalDay = CalendarDay(year: 2026, month: 12, day: 30)
        let recentNote = try #require(engine.timingNote(profile: recent, clock: clock(2027, 1, 2)))
        // No computed date like "by 9 January" appears.
        #expect(!recentNote.contains("January"))
        #expect(!recentNote.contains("by "))
    }
}

// MARK: Phrase card

@Suite struct PhraseCardBranches {
    @Test func baseCardMatchesAuthoredText() throws {
        let lib = try loadContent().phrases
        let card = PhraseCardBuilder.build(facts: PhraseFacts(newlyArrived: true, firstTaxCode: true, permitNotIssued: true,
                                                              documentIDs: ["visa", "passport"]), library: lib)
        #expect(card.text == "I am a newly arrived international student. I would like to request my first Italian tax code. My residence permit has not yet been issued. These are the documents I currently have: my passport and my study visa. Could you tell me which procedure applies to my situation?")
        #expect(card.followUp == "Could you write down the missing document or next step?")
    }

    @Test func submittedOnlyWhenExplicitlyRecorded() throws {
        let lib = try loadContent().phrases
        let notSubmitted = PhraseCardBuilder.build(facts: PhraseFacts(permitNotIssued: true), library: lib)
        #expect(!notSubmitted.text.contains("submitted"))
        let submitted = PhraseCardBuilder.build(facts: PhraseFacts(permitNotIssued: true, permitApplicationSubmitted: true), library: lib)
        #expect(submitted.text.contains("I have submitted my residence-permit application."))
    }

    @Test func onlyPossessedDocumentsAppear() throws {
        let lib = try loadContent().phrases
        let none = PhraseCardBuilder.build(facts: PhraseFacts(newlyArrived: true), library: lib)
        #expect(!none.text.contains("documents I currently have"))
        let one = PhraseCardBuilder.build(facts: PhraseFacts(documentIDs: ["passport"]), library: lib)
        #expect(one.text.contains("I currently have: my passport."))
        #expect(!one.text.contains("visa"))
    }
}

// MARK: Persistence & demo isolation

@Suite struct Persistence {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("pp-\(UUID().uuidString)/state.json")
    }

    @Test func personalStateSurvivesReload() throws {
        let url = tempURL()
        var s = JourneyState(); s.profile = pilot
        s.progress["tax-code"] = TaskProgress(status: .submitted)
        try FileStateStore(url: url).save(s)
        let reloaded = try FileStateStore(url: url).load()
        #expect(reloaded == s)
    }

    @Test func newerSchemaIsNotOverwritten() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 99}"#.utf8).write(to: url)
        #expect(throws: StoreError.newerSchema(99)) { try FileStateStore(url: url).load() }
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test func corruptFileIsBackedUpNotDeleted() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        #expect(try FileStateStore(url: url).load() == JourneyState())
        let siblings = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        #expect(siblings.contains { $0.contains("corrupt") })
    }

    @MainActor @Test func completingTheDemoDoesNotTouchPersonalState() throws {
        let personal = InMemoryStateStore(JourneyState())
        let demoStore = InMemoryStateStore()
        let session = DemoSession(content: try loadContent(), clock: clock(2027, 2, 10), store: demoStore)
        for item in session.checklistTask?.whatToBring ?? [] { session.setChecklist(item.id, have: true) }
        session.saveSampleAppointment()
        session.saveQuestion("Who can help?", resourceID: "pisa")
        session.go(to: .reflection)
        #expect(personal.saveCount == 0)
        #expect(try personal.load() == JourneyState())
        #expect(demoStore.saveCount > 0)
        #expect(session.sampleAppointment?.isSample == true)
        session.reset()
        #expect(try demoStore.load() == JourneyState())
    }
}

// MARK: Europe/Rome calendar semantics

@Suite struct RomeCalendar {
    private func appt(_ y: Int, _ m: Int, _ d: Int, _ h: Int) -> Appointment {
        Appointment(id: UUID(), title: "x", place: "", taskID: nil, day: CalendarDay(year: y, month: m, day: d),
                    hour: h, minute: 0, isSample: false, reminders: ReminderOffset.allCases)
    }

    @Test func dayBeforeCrossesYearBoundary() throws {
        let a = appt(2027, 1, 1, 10)
        let r = try #require(RomeTime.reminderDate(for: a, offset: .dayBeforeEvening))
        let c = RomeTime.calendar.dateComponents([.year, .month, .day, .hour], from: r)
        #expect((c.year, c.month, c.day, c.hour) == (2026, 12, 31, 18))
    }

    @Test func springForwardKeepsWallClockTimes() throws {
        // DST starts in Italy on 28 March 2027 at 02:00.
        let a = appt(2027, 3, 28, 10)
        let reminder = try #require(RomeTime.reminderDate(for: a, offset: .dayBeforeEvening))
        let start = try #require(a.date)
        #expect(RomeTime.calendar.component(.hour, from: start) == 10)
        #expect(start.timeIntervalSince(reminder) == 15 * 3600)   // not 16: one hour skipped
    }

    @Test func fallBackKeepsWallClockTimes() throws {
        // DST ends on 31 October 2027 at 03:00.
        let a = appt(2027, 10, 31, 10)
        let reminder = try #require(RomeTime.reminderDate(for: a, offset: .dayBeforeEvening))
        #expect(try #require(a.date).timeIntervalSince(reminder) == 17 * 3600)
    }

    @Test func calendarDaysAcrossYearEnd() {
        #expect(RomeTime.calendarDaysBetween(CalendarDay(year: 2026, month: 12, day: 30),
                                             CalendarDay(year: 2027, month: 1, day: 2)) == 3)
    }

    @Test func earlyAppointmentHasNoMorningReminder() {
        #expect(RomeTime.reminderDate(for: appt(2027, 2, 1, 8), offset: .morningOf) == nil)
    }
}
