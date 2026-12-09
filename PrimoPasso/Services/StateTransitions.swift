import Foundation

/// The only way task statuses change. Keeps tasks, card facts and dependent steps consistent.
///
/// Rules:
/// - Submitting the permit kit implies the kit was prepared, and records the confirmed fact "submitted".
///   It never implies the permit was issued.
/// - Completing preparation does NOT imply submission.
/// - Attending fingerprinting implies submission happened.
/// - Explicitly resetting submission to "not started" records "not submitted" and clears later steps.
/// - Having a tax code means the student is no longer requesting a first one.
enum StateTransitions {
    enum TransitionError: Error, Equatable { case notAllowed(TaskStatus, TaskKind), unknownTask(String) }

    static func setStatus(_ status: TaskStatus?, for taskID: String, in state: inout JourneyState,
                          content: ContentPack) throws {
        guard let task = content.task(taskID) else { throw TransitionError.unknownTask(taskID) }
        if let status, !TaskStatus.allowed(for: task.kind).contains(status) {
            throw TransitionError.notAllowed(status, task.kind)
        }
        let previous = state.status(of: taskID)
        state.progress[taskID, default: TaskProgress()].status = status

        switch (taskID, status) {
        case ("permit-submit", .submitted?), ("permit-submit", .waiting?), ("permit-submit", .completed?):
            markPrepared(&state)
            state.facts.permitApplicationSubmitted = true
        case ("permit-submit", .notStarted?), ("permit-submit", .preparing?):
            // An explicit "not handed in yet" answer: the card must not say "submitted" or "I have a permit".
            state.facts.permitApplicationSubmitted = false
            if state.facts.permitIssued == true { state.facts.permitIssued = nil }
            state.progress["questura-fingerprinting", default: TaskProgress()].status = nil
        case ("questura-fingerprinting", .waiting?), ("questura-fingerprinting", .completed?),
             ("questura-fingerprinting", .submitted?):
            markPrepared(&state)
            if !gating("permit-submit", state).unblocksDependents {
                state.progress["permit-submit", default: TaskProgress()].status = .completed
            }
            state.facts.permitApplicationSubmitted = true
        case ("tax-code", .completed?):
            state.facts.firstTaxCodeRequest = false
        case ("tax-code", _) where previous == .completed && state.facts.firstTaxCodeRequest == false:
            // "No longer requesting a first code" came only from "done"; undoing "done" makes it unknown again.
            state.facts.firstTaxCodeRequest = nil
        default:
            break
        }
    }

    /// Writes the student's card facts and keeps My Journey in step with them.
    /// Progress is written only on the supported first-application route, where those tasks are the student's own.
    ///
    /// Rules:
    /// - When two facts contradict, the one just changed wins and the other becomes unknown (never invented).
    /// - Withdrawing a confirmation ("Not sure") makes the status it implied unanswered. The app keeps no
    ///   separate history, so it does not keep a status that the student no longer confirms.
    /// - A confirmed issued permit takes the student off the first-application route
    ///   (`JourneyEngine.route(for: JourneyState)`); recorded progress stays, read-only.
    static func setFacts(_ new: SituationFacts, in state: inout JourneyState, content: ContentPack) throws {
        let old = state.facts
        var facts = new
        if facts.permitIssued == true && facts.permitApplicationSubmitted == false {
            if old.permitIssued != true { facts.permitApplicationSubmitted = nil } else { facts.permitIssued = nil }
        }
        state.facts = facts
        try writeThrough(from: old, in: &state, content: content)
    }

    /// Brings task progress in line with card facts that changed since `old`.
    private static func writeThrough(from old: SituationFacts, in state: inout JourneyState, content: ContentPack) throws {
        let facts = state.facts
        guard JourneyEngine.route(for: state.profile) == .supportedPilot, facts.permitIssued != true else { return }

        if facts.permitApplicationSubmitted != old.permitApplicationSubmitted {
            let inProgress = submittedInProgress(state)
            switch facts.permitApplicationSubmitted {
            case true?:
                if !inProgress { try setStatus(.submitted, for: "permit-submit", in: &state, content: content) }
            case false?:
                if inProgress { try setStatus(.notStarted, for: "permit-submit", in: &state, content: content) }
            case nil:
                if old.permitApplicationSubmitted == true && inProgress {
                    state.progress["permit-submit", default: TaskProgress()].status = nil
                    state.progress["questura-fingerprinting", default: TaskProgress()].status = nil
                } else if old.permitApplicationSubmitted == false,
                          [.notStarted, .preparing].contains(state.status(of: "permit-submit")) {
                    state.progress["permit-submit", default: TaskProgress()].status = nil
                }
            }
        }
        if facts.firstTaxCodeRequest == true && old.firstTaxCodeRequest != true && state.status(of: "tax-code") == .completed {
            // "I would like to request my first tax code" contradicts "Done": the status is unknown again.
            state.progress["tax-code", default: TaskProgress()].status = nil
        }
    }

    private static func submittedInProgress(_ state: JourneyState) -> Bool {
        gating("permit-submit", state).unblocksDependents
            || [.submitted, .waiting, .completed].contains(gating("questura-fingerprinting", state))
    }

    /// Facts can change while the student is on a reference route, where progress is not tracked.
    /// On returning to the supported route, record what the card already confirms.
    static func alignProgressWithFacts(_ state: inout JourneyState, content: ContentPack) throws {
        var implied = SituationFacts()
        implied.permitApplicationSubmitted = submittedInProgress(state) ? true
            : ([.notStarted, .preparing].contains(state.status(of: "permit-submit")) ? false : nil)
        if state.status(of: "tax-code") == .completed { implied.firstTaxCodeRequest = false }
        if state.facts.permitApplicationSubmitted == nil { implied.permitApplicationSubmitted = nil }   // unknown never erases
        if state.facts.firstTaxCodeRequest != true { implied.firstTaxCodeRequest = state.facts.firstTaxCodeRequest }
        try writeThrough(from: implied, in: &state, content: content)
    }

    /// Repairs facts that disagree with recorded progress. Used after migrating old files,
    /// where v1 kept the two separately and explicit statuses were applied after the summary answers.
    static func alignFactsWithProgress(_ state: inout JourneyState) {
        let submit = state.status(of: "permit-submit"), questura = state.status(of: "questura-fingerprinting")
        let attended: Set<TaskStatus> = [.submitted, .waiting, .completed]
        if let questura, attended.contains(questura) {
            markPrepared(&state)
            if !gating("permit-submit", state).unblocksDependents {
                state.progress["permit-submit", default: TaskProgress()].status = .completed
            }
            state.facts.permitApplicationSubmitted = true
        } else if let submit, attended.contains(submit) {
            markPrepared(&state)
            state.facts.permitApplicationSubmitted = true
        } else if submit == .notStarted || submit == .preparing {
            state.facts.permitApplicationSubmitted = false
            if state.facts.permitIssued == true { state.facts.permitIssued = nil }
        }
        if state.status(of: "tax-code") == .completed { state.facts.firstTaxCodeRequest = false }
    }

    private static func gating(_ id: String, _ s: JourneyState) -> TaskStatus { s.status(of: id) ?? .notStarted }

    private static func markPrepared(_ state: inout JourneyState) {
        let s = state.status(of: "permit-prepare")
        if s != .completed && s != .notApplicable {
            state.progress["permit-prepare", default: TaskProgress()].status = .completed
        }
    }

    /// Records whether the student has a checklist item. Document-linked items update the shared fact,
    /// so the situation card can never claim a document the checklist marks missing.
    static func setHas(_ have: Bool?, item: ChecklistItem, taskID: String, in state: inout JourneyState) {
        if let doc = item.documentID {
            state.facts.documents[doc] = have
        } else {
            state.progress[taskID, default: TaskProgress()].checklist[item.id] = have
        }
    }
}

// MARK: - Onboarding "progress so far" answers

enum PermitStageAnswer: String, CaseIterable, Sendable {
    case notStarted, preparingKit, submitted, fingerprintingAttended
}

enum HealthCoverAnswer: String, CaseIterable, Sendable { case notArranged, arranging, haveEvidence }
enum HousingAnswer: String, CaseIterable, Sendable { case secured, searching }

/// A view of task statuses phrased as onboarding questions. Derived from — and written back to —
/// `progress`, so the form can never disagree with My Journey.
struct ProgressAnswers: Equatable, Sendable {
    var hasOfficialTaxCode: Bool?
    var permitStage: PermitStageAnswer?
    var healthCover: HealthCoverAnswer?
    var housing: HousingAnswer?

    static func derive(from s: JourneyState) -> ProgressAnswers {
        var a = ProgressAnswers()
        switch s.status(of: "tax-code") {
        case nil: a.hasOfficialTaxCode = nil
        case .completed?: a.hasOfficialTaxCode = true
        default: a.hasOfficialTaxCode = false
        }
        let q = s.status(of: "questura-fingerprinting"), sub = s.status(of: "permit-submit"), prep = s.status(of: "permit-prepare")
        if q == .waiting || q == .completed { a.permitStage = .fingerprintingAttended }
        else if sub == .submitted || sub == .waiting || sub == .completed { a.permitStage = .submitted }
        else if prep == .preparing || prep == .completed || prep == .needsHelp { a.permitStage = .preparingKit }
        else if prep == .notStarted || sub == .notStarted { a.permitStage = .notStarted }
        switch s.status(of: "health-cover") {
        case .completed?: a.healthCover = .haveEvidence
        case .preparing?, .needsHelp?: a.healthCover = .arranging
        case .notStarted?: a.healthCover = .notArranged
        default: a.healthCover = nil
        }
        switch s.status(of: "housing") {
        case .completed?: a.housing = .secured
        case .preparing?, .notStarted?, .needsHelp?: a.housing = .searching
        default: a.housing = nil
        }
        return a
    }

    /// Writes only answers that changed. "Skip" (nil) never erases existing progress.
    func apply(to state: inout JourneyState, content: ContentPack) throws {
        let current = ProgressAnswers.derive(from: state)
        if let t = hasOfficialTaxCode, t != current.hasOfficialTaxCode {
            try StateTransitions.setStatus(t ? .completed : .notStarted, for: "tax-code", in: &state, content: content)
        }
        if let p = permitStage, p != current.permitStage {
            switch p {
            case .notStarted:
                try StateTransitions.setStatus(.notStarted, for: "permit-prepare", in: &state, content: content)
                try StateTransitions.setStatus(.notStarted, for: "permit-submit", in: &state, content: content)
            case .preparingKit:
                try StateTransitions.setStatus(.preparing, for: "permit-prepare", in: &state, content: content)
                if StateTransitionsHelper.isSubmitted(state) {
                    try StateTransitions.setStatus(.notStarted, for: "permit-submit", in: &state, content: content)
                }
            case .submitted:
                try StateTransitions.setStatus(.submitted, for: "permit-submit", in: &state, content: content)
                state.progress["questura-fingerprinting", default: TaskProgress()].status = nil
            case .fingerprintingAttended:
                try StateTransitions.setStatus(.waiting, for: "questura-fingerprinting", in: &state, content: content)
            }
        }
        if let h = healthCover, h != current.healthCover {
            let s: TaskStatus = switch h { case .notArranged: .notStarted; case .arranging: .preparing; case .haveEvidence: .completed }
            try StateTransitions.setStatus(s, for: "health-cover", in: &state, content: content)
        }
        if let h = housing, h != current.housing {
            try StateTransitions.setStatus(h == .secured ? .completed : .preparing, for: "housing", in: &state, content: content)
        }
    }
}

private enum StateTransitionsHelper {
    static func isSubmitted(_ s: JourneyState) -> Bool {
        (s.status(of: "permit-submit") ?? .notStarted).unblocksDependents
    }
}

/// Repairs for saved data written by earlier builds. Each repair targets one exact known state.
enum StateRepair {
    /// Stage 6 resolved a "come back" instruction when its appointment was recorded, and deleting that
    /// appointment left the link and "done" behind, hiding the instruction for good. Only that exact
    /// state is changed: a "come back" instruction, done, linked to an appointment that is missing.
    /// It is reopened with an explanation, so the student records the date again or dismisses it.
    /// Other completed instructions are never touched.
    @discardableResult
    static func repairOrphanFollowUps(_ s: inout JourneyState) -> Bool {
        let existing = Set(s.appointments.map(\.id))
        var changed = false
        for i in s.instructions.indices {
            let item = s.instructions[i]
            guard item.kind == .attendAppointment, item.resolved,
                  let link = item.followUpAppointmentID, !existing.contains(link) else { continue }
            s.instructions[i].followUpAppointmentID = nil
            s.instructions[i].resolved = false
            s.instructions[i].recordedAppointmentMissing = true
            changed = true
        }
        return changed
    }
}
