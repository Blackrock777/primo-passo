import Foundation

// User state: what the student told us. Kept separate from editorial content.
//
// Authority rules (schema v2):
// - StudentProfile holds only route facts (where, situation, stay, arrival).
// - Task progress lives only in `progress`; `nil` status = not answered, `.notStarted` = explicitly reset.
// - Card assertions live only in `facts`; `nil` = unknown, never treated as "no".
// - Document possession lives only in `facts.documents`, shared by the card and every checklist.

enum City: String, Codable, CaseIterable, Sendable { case turin, other }
enum Institution: String, Codable, CaseIterable, Sendable { case polito, otherTurinInstitution, unknown }

/// Situation questions — we never infer status or language from nationality.
enum Situation: String, Codable, CaseIterable, Sendable {
    case nonEUStudyVisaD        // non-EU, first arrival on a type D study visa
    case euEEASwiss
    case existingItalianPermit
    case mobilityFromEUCountry  // already holds a permit from another EU country
    case otherOrUnsure
}

enum StayLength: String, Codable, CaseIterable, Sendable { case moreThan90Days, upTo90Days, unsure }

struct StudentProfile: Codable, Equatable, Sendable {
    var city: City?
    var institution: Institution?
    var situation: Situation?
    var stayLength: StayLength?
    var arrivalDay: CalendarDay?

    init(city: City? = nil, institution: Institution? = nil, situation: Situation? = nil,
         stayLength: StayLength? = nil, arrivalDay: CalendarDay? = nil) {
        self.city = city; self.institution = institution; self.situation = situation
        self.stayLength = stayLength; self.arrivalDay = arrivalDay
    }

    /// Only an explicit PoliTO answer unlocks PoliTO-only services. Unknown does not.
    var isPoliTO: Bool { institution == .polito }
}

/// Confirmed facts behind the situation card. `nil` means unknown.
struct SituationFacts: Codable, Equatable, Sendable {
    var newlyArrived: Bool?
    var firstTaxCodeRequest: Bool?
    var permitApplicationSubmitted: Bool?
    var permitIssued: Bool?
    /// document ID -> true (have it) / false (missing). Absent = unknown.
    var documents: [String: Bool] = [:]

    init(newlyArrived: Bool? = nil, firstTaxCodeRequest: Bool? = nil, permitApplicationSubmitted: Bool? = nil,
         permitIssued: Bool? = nil, documents: [String: Bool] = [:]) {
        self.newlyArrived = newlyArrived; self.firstTaxCodeRequest = firstTaxCodeRequest
        self.permitApplicationSubmitted = permitApplicationSubmitted; self.permitIssued = permitIssued
        self.documents = documents
    }

    mutating func apply(_ patch: FactPatch) {
        if let v = patch.permitApplicationSubmitted { permitApplicationSubmitted = v }
        if let v = patch.permitIssued { permitIssued = v }
        if let d = patch.documentID, let have = patch.documentHave { documents[d] = have }
    }
}

enum TaskStatus: String, Codable, CaseIterable, Sendable {
    case notStarted, preparing, submitted, waiting, needsHelp, completed, notApplicable

    var label: String {
        switch self {
        case .notStarted: "Not started"
        case .preparing: "Preparing"
        case .submitted: "Submitted"
        case .waiting: "Waiting"
        case .needsHelp: "Needs help"
        case .completed: "Done"
        case .notApplicable: "Not needed"
        }
    }

    var symbol: String {
        switch self {
        case .notStarted: "circle"
        case .preparing: "circle.lefthalf.filled"
        case .submitted: "paperplane"
        case .waiting: "hourglass"
        case .needsHelp: "questionmark.circle"
        case .completed: "checkmark.circle"
        case .notApplicable: "minus.circle"
        }
    }

    /// Satisfies a prerequisite: the earlier step has been handed in or finished.
    var unblocksDependents: Bool {
        [.submitted, .waiting, .completed, .notApplicable].contains(self)
    }

    static func allowed(for kind: TaskKind) -> [TaskStatus] {
        switch kind {
        case .officialProcedure: [.notStarted, .preparing, .submitted, .waiting, .needsHelp, .completed, .notApplicable]
        case .preparation, .support: [.notStarted, .preparing, .needsHelp, .completed, .notApplicable]
        }
    }
}

struct TaskProgress: Codable, Equatable, Sendable {
    /// nil = the student has not answered.
    var status: TaskStatus?
    /// checklist item ID -> have it. Only for items without a shared documentID.
    var checklist: [String: Bool]

    init(status: TaskStatus? = nil, checklist: [String: Bool] = [:]) {
        self.status = status; self.checklist = checklist
    }
}

struct Appointment: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var title: String
    var place: String
    var taskID: String?
    /// Stored as a Europe/Rome wall-clock time, never as an absolute offset.
    var day: CalendarDay
    var hour: Int
    var minute: Int
    /// True for the fictional demo appointment. Sample appointments are never scheduled as notifications.
    var isSample: Bool
    /// Reminders the student chose. Kept in the app even if notifications are denied.
    var reminders: [ReminderOffset]

    var resolution: LocalTimeResolution { RomeTime.resolve(day: day, hour: hour, minute: minute) }
    var date: Date? { resolution.date }
}

enum ReminderOffset: String, Codable, CaseIterable, Sendable {
    case dayBeforeEvening   // 18:00 on the previous calendar day
    case morningOf          // 08:00 on the same calendar day

    var label: String {
        switch self {
        case .dayBeforeEvening: "Evening before (18:00)"
        case .morningOf: "Morning of the appointment (08:00)"
        }
    }
}

struct SavedQuestion: Codable, Identifiable, Equatable, Sendable {
    /// A question the student wrote themselves, not tied to one service.
    static let ownQuestion = ""
    let id: UUID
    var resourceID: String
    var text: String
}

/// Something staff told the student to do, recorded by the student after a visit.
/// Shown separately from the app's sourced guidance.
struct StaffInstruction: Codable, Identifiable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case bringDocument, attendAppointment, askUniversityDesk, note

        var label: String {
            switch self {
            case .bringDocument: "Bring a document"
            case .attendAppointment: "Come back for an appointment"
            case .askUniversityDesk: "Ask a person or office"
            case .note: "Not sure, or something else: save a note"
            }
        }
        var symbol: String {
            switch self {
            case .bringDocument: "doc.badge.plus"
            case .attendAppointment: "calendar.badge.plus"
            case .askUniversityDesk: "person.crop.circle.badge.questionmark"
            case .note: "note.text"
            }
        }
    }
    let id: UUID
    var kind: Kind
    var detail: String
    var taskID: String?
    var documentID: String?
    var recordedOn: CalendarDay
    /// Done means the student acted on it. It never marks an official step complete.
    var resolved: Bool
    /// "Come back for an appointment": the appointment the student recorded from their paperwork.
    var followUpAppointmentID: UUID? = nil
    /// "Bring a document": the upcoming visit it is for, chosen by the student (optional).
    var forAppointmentID: UUID? = nil
    /// "Bring a document": when the student wants it ready (optional, their choice, never computed).
    var prepareBy: CalendarDay? = nil
    /// Set by the load-time repair when a "come back" was marked done by recording an appointment
    /// that no longer exists (data from Stage 6). Cleared as soon as the student decides.
    var recordedAppointmentMissing: Bool? = nil
}

/// The whole persisted personal state. Versioned for non-destructive migration.
struct JourneyState: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 2

    var schemaVersion: Int = JourneyState.currentSchemaVersion
    var profile = StudentProfile()
    var facts = SituationFacts()
    var progress: [String: TaskProgress] = [:]
    var appointments: [Appointment] = []
    var savedQuestions: [SavedQuestion] = []
    var instructions: [StaffInstruction] = []

    func status(of taskID: String) -> TaskStatus? { progress[taskID]?.status }
}

extension JourneyState {
    /// Tolerant decoding: a missing collection decodes as empty instead of failing the whole file.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? JourneyState.currentSchemaVersion
        profile = try c.decodeIfPresent(StudentProfile.self, forKey: .profile) ?? StudentProfile()
        facts = try c.decodeIfPresent(SituationFacts.self, forKey: .facts) ?? SituationFacts()
        progress = try c.decodeIfPresent([String: TaskProgress].self, forKey: .progress) ?? [:]
        appointments = try c.decodeIfPresent([Appointment].self, forKey: .appointments) ?? []
        savedQuestions = try c.decodeIfPresent([SavedQuestion].self, forKey: .savedQuestions) ?? []
        instructions = try c.decodeIfPresent([StaffInstruction].self, forKey: .instructions) ?? []
    }
}
