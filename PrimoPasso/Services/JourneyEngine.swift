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

struct NextAction: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case completeProfile
        case scope(ScopeReason)
        case appointment(UUID)
        case getHelp(taskID: String)
        case task(taskID: String)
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

    /// Explicit progress wins; otherwise derive a starting point from onboarding answers.
    func effectiveStatus(of taskID: String, profile p: StudentProfile,
                         progress: [String: TaskProgress]) -> TaskStatus {
        if let explicit = progress[taskID]?.status, explicit != .notStarted { return explicit }
        switch taskID {
        case "tax-code":
            return p.hasOfficialTaxCode == true ? .notApplicable : .notStarted
        case "permit-prepare":
            switch p.permitStage {
            case .submitted, .fingerprintingAttended: return .completed
            case .preparingKit: return .preparing
            default: return .notStarted
            }
        case "permit-submit":
            switch p.permitStage {
            case .submitted: return .submitted
            case .fingerprintingAttended: return .waiting
            default: return .notStarted
            }
        case "questura-fingerprinting":
            return p.permitStage == .fingerprintingAttended ? .waiting : .notStarted
        case "health-cover":
            switch p.healthCover {
            case .haveEvidence: return .completed
            case .preparing: return .preparing
            default: return .notStarted
            }
        case "housing":
            return p.accommodation == .secured ? .completed : .notStarted
        default:
            return .notStarted
        }
    }

    func isBlocked(_ task: JourneyTask, profile: StudentProfile,
                   progress: [String: TaskProgress]) -> Bool {
        task.prerequisites.contains { !effectiveStatus(of: $0, profile: profile, progress: progress).unblocksDependents }
    }

    /// Checklist readiness ("I have everything") — not the same as official completion.
    static func isChecklistReady(_ task: JourneyTask, progress: TaskProgress?, isPoliTO: Bool) -> Bool {
        let required = task.whatToBring.filter { !$0.isOptional && (isPoliTO || !$0.isPoliToOnly) }
        return required.allSatisfy { progress?.checklist[$0.id] == true }
    }

    // MARK: Next action

    func plan(profile: StudentProfile, progress: [String: TaskProgress],
              appointments: [Appointment], clock: AppClock) -> NextActionPlan {
        switch Self.route(for: profile) {
        case .needsMoreInfo:
            return NextActionPlan(
                primary: NextAction(kind: .completeProfile, title: "Tell us your situation",
                                    reason: "A few answers decide which guidance applies to you. You can skip anything you are unsure about."),
                parallel: [], timingNote: nil)
        case .outOfScope(let reason):
            let msg = content.scopeMessages.first { $0.reason == reason }
            return NextActionPlan(
                primary: NextAction(kind: .scope(reason), title: msg?.title ?? "This guide may not fit your situation",
                                    reason: msg?.body ?? "Ask your university's international student office which steps apply to you."),
                parallel: [], timingNote: nil)
        case .supportedPilot:
            break
        }

        let now = clock.now
        let tasks = Self.pilotOrder.compactMap { id in content.tasks.first { $0.id == id } }
        var primary: NextAction?

        // 1. An upcoming recorded appointment in the next 7 days becomes primary.
        let window: TimeInterval = 7 * 24 * 3600
        var dated: [(Appointment, Date)] = []
        for a in appointments {
            if let d = a.date, d > now, d.timeIntervalSince(now) <= window { dated.append((a, d)) }
        }
        dated.sort { (lhs: (Appointment, Date), rhs: (Appointment, Date)) in lhs.1 < rhs.1 }
        if let (appt, date) = dated.first {
            primary = NextAction(kind: .appointment(appt.id), title: "Prepare for: \(appt.title)",
                                 reason: "You recorded this for \(RomeTime.format(date)) (Italy time). Check your documents the day before.")
        }

        // 2. Anything marked "needs help" turns into a help action, not a dead end.
        if primary == nil, let stuck = tasks.first(where: {
            effectiveStatus(of: $0.id, profile: profile, progress: progress) == .needsHelp
        }) {
            primary = NextAction(kind: .getHelp(taskID: stuck.id), title: "Get help with: \(stuck.shortTitle)",
                                 reason: "You marked this as needing help. A university desk or student group can tell you the next step.")
        }

        // 3. Actionable tasks in priority order. Prerequisites gate; parallel tasks do not.
        let actionable = tasks.filter { t in
            let s = effectiveStatus(of: t.id, profile: profile, progress: progress)
            return [.notStarted, .preparing].contains(s) && !isBlocked(t, profile: profile, progress: progress)
        }
        let taskActions = actionable.map { t in
            NextAction(kind: .task(taskID: t.id), title: t.shortTitle, reason: reason(for: t, profile: profile))
        }
        if primary == nil { primary = taskActions.first }
        let parallel = taskActions.filter { $0 != primary }.prefix(2)

        let fallback = NextAction(kind: .getHelp(taskID: "community"), title: "Keep your papers together",
                                  reason: "Nothing is waiting on you right now. Keep receipts and appointment letters in one place.")
        return NextActionPlan(primary: primary ?? fallback, parallel: Array(parallel),
                              timingNote: timingNote(profile: profile, clock: clock))
    }

    private func reason(for task: JourneyTask, profile: StudentProfile) -> String {
        switch task.id {
        case "tax-code": "Many everyday steps ask for an official tax code."
        case "permit-prepare": "You can prepare the permit kit now — it does not wait for the tax code."
        case "health-cover": "Health-cover evidence is part of the permit kit."
        case "permit-submit": "Your kit is ready to hand in at a participating post office."
        case "questura-fingerprinting": "Attend the Questura appointment shown on your post-office paperwork."
        case "housing": "A stable address makes later steps easier."
        default: "People who have done this before can help."
        }
    }

    /// Uses the source's own wording. Never computes a legal deadline date.
    func timingNote(profile: StudentProfile, clock: AppClock) -> String? {
        let permitDone = [.submitted, .fingerprintingAttended].contains(profile.permitStage)
        guard !permitDone else { return nil }
        let base = "Source wording for this route: apply for the residence permit within eight working days of arrival in Italy. This is about applying, not receiving the permit."
        guard let arrival = profile.arrivalDay else {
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
