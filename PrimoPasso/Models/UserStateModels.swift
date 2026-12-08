import Foundation

// User state: what the student told us. Kept separate from editorial content.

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

enum PermitStage: String, Codable, CaseIterable, Sendable {
    case notStarted, preparingKit, submitted, fingerprintingAttended, unsure
}

enum HealthCoverStatus: String, Codable, CaseIterable, Sendable {
    case none, preparing, haveEvidence, unsure
}

enum AccommodationStatus: String, Codable, CaseIterable, Sendable {
    case secured, temporary, searching
}

struct StudentProfile: Codable, Equatable, Sendable {
    var city: City?
    var institution: Institution?
    var situation: Situation?
    var stayLength: StayLength?
    var arrivalDay: CalendarDay?
    var hasOfficialTaxCode: Bool?
    var permitStage: PermitStage?
    var healthCover: HealthCoverStatus?
    var accommodation: AccommodationStatus?

    init(city: City? = nil, institution: Institution? = nil, situation: Situation? = nil,
         stayLength: StayLength? = nil, arrivalDay: CalendarDay? = nil, hasOfficialTaxCode: Bool? = nil,
         permitStage: PermitStage? = nil, healthCover: HealthCoverStatus? = nil,
         accommodation: AccommodationStatus? = nil) {
        self.city = city; self.institution = institution; self.situation = situation
        self.stayLength = stayLength; self.arrivalDay = arrivalDay
        self.hasOfficialTaxCode = hasOfficialTaxCode; self.permitStage = permitStage
        self.healthCover = healthCover; self.accommodation = accommodation
    }

    var isPoliTO: Bool { institution == .polito }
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
}

struct TaskProgress: Codable, Equatable, Sendable {
    var status: TaskStatus
    /// checklist item ID -> student says they have it
    var checklist: [String: Bool]

    init(status: TaskStatus = .notStarted, checklist: [String: Bool] = [:]) {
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
    var reminders: [ReminderOffset]

    var date: Date? { RomeTime.date(day: day, hour: hour, minute: minute) }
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
    let id: UUID
    var resourceID: String
    var text: String
}

/// The whole persisted personal state. Versioned for non-destructive migration.
struct JourneyState: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int = JourneyState.currentSchemaVersion
    var profile = StudentProfile()
    var progress: [String: TaskProgress] = [:]
    var appointments: [Appointment] = []
    var savedQuestions: [SavedQuestion] = []
}
