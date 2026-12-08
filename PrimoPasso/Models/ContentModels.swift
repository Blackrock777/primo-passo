import Foundation

// Editorial content: authored, bundled, read-only. Never mixed with user state.

enum EditorialStatus: String, Codable, Sendable {
    case reviewed       // checked against the source on the research date
    case needsReview    // drafted, not yet re-checked
}

struct SourceRecord: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let issuer: String
    let url: URL
    /// Geographic / institutional scope, e.g. "Italy — national" or "Politecnico di Torino students".
    let scope: String
    /// ISO date (yyyy-MM-dd) the source was last read for this content.
    let researchDate: String
    let editorialStatus: EditorialStatus
    let note: String?
}

struct ChecklistItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let detail: String?
    /// The preparation / help action shown when the student does not have this yet.
    let ifMissing: String
    let optional: Bool?
    let poliToOnly: Bool?

    var isOptional: Bool { optional ?? false }
    var isPoliToOnly: Bool { poliToOnly ?? false }
}

struct TaskStep: Codable, Hashable, Sendable {
    let text: String
    let poliToOnly: Bool?
    var isPoliToOnly: Bool { poliToOnly ?? false }
}

enum TaskKind: String, Codable, Sendable {
    case preparation        // readiness is decided by the student (e.g. kit ready)
    case officialProcedure  // only an office can complete it; app tracks submitted/waiting
    case support            // finding people and places
}

struct JourneyTask: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let shortTitle: String
    let summary: String
    let symbol: String
    let kind: TaskKind
    /// Tasks that must be submitted/completed before this one is actionable.
    let prerequisites: [String]
    /// Tasks that can proceed at the same time (shown as such in the UI).
    let parallelWith: [String]
    let whyItMatters: String
    let whatToBring: [ChecklistItem]
    let whatToDo: [TaskStep]
    let whatToSay: String?
    let whatHappensNext: String
    let costNote: String?
    let sourceIDs: [String]
    let resourceIDs: [String]
}

enum ResourceKind: String, Codable, Sendable {
    case community, immigrationHelp, housing
}

enum Provenance: String, Codable, Sendable {
    case official           // published by the institution itself
    case institutionListed  // listed in a university directory; not a guarantee
    case studentAssociation // identity/purpose from a hosted document
}

enum ContactVerification: String, Codable, Sendable {
    case viaOfficialPage   // contact details live on the cited official page
    case toBeConfirmed     // no verified current channel in this app
}

struct SupportResource: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let kind: ResourceKind
    let summary: String
    let offers: [String]
    let provenance: Provenance
    let contactVerification: ContactVerification
    let contactNote: String
    let sourceIDs: [String]
    let poliToOnly: Bool
    let suggestedQuestions: [String]
}

struct HelpTopic: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let summary: String
    let keywords: [String]
    let taskIDs: [String]
    let resourceIDs: [String]
}

struct ScopeMessage: Codable, Hashable, Sendable {
    let reason: ScopeReason
    let title: String
    let body: String
    let suggestions: [String]
}

struct DocumentOption: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let label: String
}

struct PhraseLibrary: Codable, Hashable, Sendable {
    let newlyArrived: String
    let firstTaxCode: String
    let permitNotIssued: String
    let permitSubmittedNotIssued: String
    let documentsIntro: String
    let closingQuestion: String
    let writeDownRequest: String
    let documents: [DocumentOption]
}

struct StoryContent: Codable, Hashable, Sendable {
    let momentParagraphs: [String]
    let demoStudentName: String
    let demoStudentDescription: String
    let demoChecklistTaskID: String
    let demoAppointmentTitle: String
    let demoAppointmentPlace: String
    let reflectionTitle: String
    let reflectionBody: String
}

struct ContentPack: Codable, Sendable {
    static let supportedSchemaVersion = 1

    let schemaVersion: Int
    let contentVersion: String
    let locale: String
    let researchDate: String
    let sources: [SourceRecord]
    let tasks: [JourneyTask]
    let resources: [SupportResource]
    let helpTopics: [HelpTopic]
    let scopeMessages: [ScopeMessage]
    let phrases: PhraseLibrary
    let story: StoryContent
}
