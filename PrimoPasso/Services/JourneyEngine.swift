import Foundation

enum ScopeReason: String, Codable, CaseIterable, Sendable {
    case euEEASwiss, shortStay, existingItalianPermit, euMobility, otherCity, unsureSituation
}

enum Route: Equatable, Sendable {
    /// Adult non-EU student, new arrival in Turin on a type D study visa, staying > 90 days.
    case supportedPilot
    case outOfScope(ScopeReason)
    /// Not enough answers yet to choose a route.
    case needsMoreInfo
}

/// Whether task guidance is the student's own (editable) or background reading (read-only).
enum TaskAccess: Equatable, Sendable {
    case personal
    case reference

    static func forRoute(_ route: Route) -> TaskAccess { route == .supportedPilot ? .personal : .reference }
}

struct NextAction: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case completeProfile
        case scope(ScopeReason)
        case appointment(UUID)
        case instruction(UUID)
        case getHelp(taskID: String)
        case task(taskID: String)
        case allClear
    }
    let kind: Kind
    let title: String
    let reason: String
}

struct NextActionPlan: Equatable, Sendable {
    let primary: NextAction
    /// At most two things that can happen at the same time.
    let parallel: [NextAction]
    /// Source-worded timing note; never a computed legal deadline.
    let timingNote: String?
}

/// Deterministic rules. No AI, no network. Everything here is unit-tested.
struct JourneyEngine: Sendable {
    let content: ContentPack

    /// Priority order for the supported pilot route.
    static let pilotOrder = ["tax-code", "permit-prepare", "health-cover", "permit-submit",
                             "questura-fingerprinting", "housing", "community"]

    // MARK: Route selection

    /// The route for the whole situation: a confirmed issued permit means the first-application
    /// guidance no longer applies, whatever the profile says.
    static func route(for state: JourneyState) -> Route {
        let r = route(for: state.profile)
        if r == .supportedPilot, state.facts.permitIssued == true { return .outOfScope(.existingItalianPermit) }
        return r
    }

    static func route(for p: StudentProfile) -> Route {
        if let s = p.situation {
            switch s {
            case .euEEASwiss: return .outOfScope(.euEEASwiss)
            case .existingItalianPermit: return .outOfScope(.existingItalianPermit)
            case .mobilityFromEUCountry: return .outOfScope(.euMobility)
            case .otherOrUnsure: return .outOfScope(.unsureSituation)
            case .nonEUStudyVisaD: break
            }
        }
        if p.city == .other { return .outOfScope(.otherCity) }
        if p.stayLength == .upTo90Days { return .outOfScope(.shortStay) }
        if p.stayLength == .unsure { return .outOfScope(.unsureSituation) }
        guard p.situation != nil, p.city != nil, p.stayLength != nil else { return .needsMoreInfo }
        return .supportedPilot
    }

    // MARK: Status

    /// The single source of truth is `state.progress`. Unanswered is treated as not started for gating only.
    static func gatingStatus(_ taskID: String, in state: JourneyState) -> TaskStatus {
        state.status(of: taskID) ?? .notStarted
    }

    func isBlocked(_ task: JourneyTask, in state: JourneyState) -> Bool {
        task.prerequisites.contains { !Self.gatingStatus($0, in: state).unblocksDependents }
    }

    /// Whether the student has a checklist item, reading shared document facts where linked.
    static func has(_ item: ChecklistItem, taskID: String, in state: JourneyState) -> Bool? {
        if let doc = item.documentID { return state.facts.documents[doc] }
        return state.progress[taskID]?.checklist[item.id]
    }

    /// Checklist readiness ("I have everything") — not the same as official completion.
    static func isChecklistReady(_ task: JourneyTask, in state: JourneyState) -> Bool {
        task.whatToBring.filter { !$0.isOptional }.allSatisfy { has($0, taskID: task.id, in: state) == true }
    }

    // MARK: Next action

    func plan(state: JourneyState, clock: AppClock) -> NextActionPlan {
        switch Self.route(for: state) {
        case .needsMoreInfo:
            return NextActionPlan(
                primary: NextAction(kind: .completeProfile, title: "Tell us your situation",
                                    reason: "A few answers decide which guidance applies to you. You can skip anything you are unsure about."),
                parallel: [], timingNote: nil)
        case .outOfScope(let reason):
            let msg = content.scopeMessages.first { $0.reason == reason }
            return NextActionPlan(
                primary: NextAction(kind: .scope(reason), title: msg?.title ?? "This guide may not fit your situation",
                                    reason: msg?.body ?? "Ask your university's international office which steps apply to you."),
                parallel: [], timingNote: nil)
        case .supportedPilot:
            break
        }

        let now = clock.now
        let tasks = Self.pilotOrder.compactMap(content.task)
        var primary: NextAction?

        // 1. An upcoming recorded appointment in the next 7 days becomes primary,
        //    with anything staff asked the student to bring to it.
        let window: TimeInterval = 7 * 24 * 3600
        var dated: [(Appointment, Date)] = []
        for a in state.appointments {
            if let d = a.date, d > now, d.timeIntervalSince(now) <= window { dated.append((a, d)) }
        }
        dated.sort { (lhs: (Appointment, Date), rhs: (Appointment, Date)) in lhs.1 < rhs.1 }
        if let (appt, date) = dated.first {
            let bring = state.instructions
                .filter { !$0.resolved && $0.kind == .bringDocument && $0.forAppointmentID == appt.id }
                .map { thing(for: $0) }
            let prep = bring.isEmpty ? " Check what to bring the day before."
                : " Staff asked you to bring: \(bring.joined(separator: "; "))."
            primary = NextAction(kind: .appointment(appt.id), title: "Prepare for: \(appt.title)",
                                 reason: "You recorded this for \(RomeTime.format(date)) (Italy time).\(prep)")
        }

        // 2. Something staff asked for comes next: their instruction for this case beats generic guidance.
        //    Earliest "ready by" first, then oldest first. Notes are a record, not an action.
        if primary == nil, let instruction = Self.openInstructions(state).first {
            primary = instructionAction(instruction)
        }

        // 3. Anything marked "needs help" turns into a help action, not a dead end.
        if primary == nil, let stuck = tasks.first(where: { state.status(of: $0.id) == .needsHelp }) {
            primary = NextAction(kind: .getHelp(taskID: stuck.id), title: "Get help with: \(stuck.shortTitle)",
                                 reason: "You marked this as needing help. These people can tell you the next step.")
        }

        // 4. Actionable tasks in priority order. Prerequisites gate; parallel tasks do not.
        let actionable = tasks.filter { t in
            let s = state.status(of: t.id)
            return (s == nil || s == .notStarted || s == .preparing) && !isBlocked(t, in: state)
        }
        let taskActions = actionable.map { t in
            NextAction(kind: .task(taskID: t.id), title: t.shortTitle, reason: Self.reason(for: t.id))
        }
        if primary == nil { primary = taskActions.first }
        let parallel = taskActions.filter { $0 != primary }.prefix(2)

        let fallback = NextAction(kind: .allClear, title: "Keep your papers together",
                                  reason: "Nothing is waiting on you right now. Keep receipts and appointment letters in one place.")
        return NextActionPlan(primary: primary ?? fallback, parallel: Array(parallel),
                              timingNote: timingNote(state: state, clock: clock))
    }

    /// Instructions that still ask the student to do something, in the order Today shows them.
    static func openInstructions(_ state: JourneyState) -> [StaffInstruction] {
        state.instructions
            .filter { !$0.resolved && $0.kind != .note && !hasRecordedFollowUp($0, state) }
            .enumerated()
            .sorted { a, b in
                switch (a.element.prepareBy, b.element.prepareBy) {
                case let (x?, y?) where x != y: return x < y
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.offset < b.offset
                }
            }
            .map(\.element)
    }

    /// A "come back" instruction is acted on only while the appointment it points to still exists.
    static func hasRecordedFollowUp(_ i: StaffInstruction, _ state: JourneyState) -> Bool {
        guard i.kind == .attendAppointment, let id = i.followUpAppointmentID else { return false }
        return state.appointments.contains { $0.id == id }
    }

    /// The student's own words, plus the shared document name if they picked one.
    func thing(for i: StaffInstruction) -> String {
        let doc = i.documentID.flatMap { content.document($0)?.title }
        switch (doc, i.detail.isEmpty ? nil : i.detail) {
        case let (d?, detail?): return "\(d) (\(detail))"
        case let (d?, nil): return d
        case let (nil, detail?): return detail
        case (nil, nil): return "the document staff asked for"
        }
    }

    /// What Today shows for a recorded instruction. Built only from what the student recorded:
    /// no date is inferred and nothing is treated as submitted, issued or in hand.
    func instructionAction(_ i: StaffInstruction) -> NextAction? {
        let recorded = "You recorded this after a visit on \(i.recordedOn.day)/\(i.recordedOn.month)/\(i.recordedOn.year)."
        switch i.kind {
        case .bringDocument:
            let ready = i.prepareBy.map { " You chose to have it ready by \($0.day)/\($0.month)/\($0.year)." } ?? ""
            return NextAction(kind: .instruction(i.id), title: "Bring: \(thing(for: i))", reason: recorded + ready)
        case .attendAppointment:
            let what = i.detail.isEmpty ? "" : " for: \(i.detail)"
            if i.recordedAppointmentMissing == true {
                return NextAction(kind: .instruction(i.id), title: "Record the date of your next appointment",
                                  reason: "Staff asked you to come back\(what). The appointment you recorded for this is no longer in the app. Record it again, or mark this done if it is no longer needed.")
            }
            return NextAction(kind: .instruction(i.id), title: "Record the date of your next appointment",
                              reason: "Staff asked you to come back\(what). Copy the exact date and time from your paperwork; the app does not guess it.")
        case .askUniversityDesk:
            return NextAction(kind: .instruction(i.id),
                              title: i.detail.isEmpty ? "Ask a person or office what to do next" : "Ask: \(i.detail)",
                              reason: recorded + " Your question is also saved in Help.")
        case .note:
            return nil
        }
    }

    static func reason(for taskID: String) -> String {
        switch taskID {
        case "tax-code": "Many everyday steps ask for an official tax code."
        case "permit-prepare": "You can prepare the permit kit now — it does not wait for the tax code."
        case "health-cover": "A health-insurance receipt copy is part of the permit kit."
        case "permit-submit": "Your kit is ready to hand in at a post-office counter."
        case "questura-fingerprinting": "Attend the Questura appointment shown on your paperwork."
        case "housing": "A stable address makes later steps easier."
        default: "People who have done this before can help."
        }
    }

    /// Uses the sources' own wording. Never computes a legal deadline date.
    func timingNote(state: JourneyState, clock: AppClock) -> String? {
        if Self.gatingStatus("permit-submit", in: state).unblocksDependents { return nil }
        let base = "PoliTO and the Polizia di Stato say first arrivals apply for the permit within 8 working days of arriving in Italy. This is about applying, not receiving the permit."
        guard let arrival = state.profile.arrivalDay else {
            return base + " Act promptly and confirm your timing with the university desk."
        }
        let today = RomeTime.calendarDay(for: clock.now)
        let days = RomeTime.calendarDaysBetween(arrival, today)
        if days < 0 {
            return base + " You have not arrived yet, so you can prepare documents now."
        }
        if days > 30 {
            return "Your arrival date is outside the period this guide is written for. Ask the university immigration desk or a Patronato which steps apply now."
        }
        return base + " Act promptly — ask the university desk if you are unsure how this applies to you."
    }
}
