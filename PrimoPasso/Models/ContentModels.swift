import Foundation

// Editorial content: authored, bundled, read-only. Never mixed with user state.

enum EditorialStatus: String, Codable, Sendable {
    case reviewedByAuthor    // a person checked it against the source
    case checkedByAssistant  // an AI assistant compared it with the live source; awaiting human review
    case needsReview         // not re-checked in the latest pass

    var label: String {
        switch self {
        case .reviewedByAuthor: "Checked by a person"
        case .checkedByAssistant: "Compared by an AI assistant; not yet checked by a person"
        case .needsReview: "Needs review"
        }
    }
}

struct SourceRecord: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let issuer: String
    let url: URL
    /// Geographic / institutional scope, e.g. "Italy — national" or "Politecnico di Torino students".
    let scope: String
    /// ISO date (yyyy-MM-dd) the source was last read for this content. A reading date, not a verification date.
    let researchDate: String
    let editorialStatus: EditorialStatus
    let note: String?
    /// ISO date a person checked the app's claims against this page. Only set after that really happened;
    /// never refreshed by a build. Required when `editorialStatus` is `reviewedByAuthor`.
    let humanCheckedOn: String?

    /// What the app says about how far to trust this source's summary.
    var checkLine: String {
        if editorialStatus == .reviewedByAuthor, let d = humanCheckedOn { return "Checked by a person on \(d)" }
        return "Read \(researchDate) · \(editorialStatus.label)"
    }
}

struct ChecklistItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let detail: String?
    /// The preparation / help action shown when the student does not have this yet.
    let ifMissing: String
    let optional: Bool?
    /// Links the item to a shared document fact, so the checklist and the situation card cannot disagree.
    let documentID: String?
    /// Extra detail shown only to PoliTO students. The requirement itself applies to everyone.
    let poliToNote: String?

    var isOptional: Bool { optional ?? false }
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
    let glossaryIDs: [String]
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
    case listedOnOfficialPage  // contact details come from the cited official page
    case toBeConfirmed         // no verified current channel in this app
}

struct ContactDetail: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case email, address, web }
    let label: String
    let value: String
    let kind: Kind
    let sourceID: String

    /// Sending an email or opening a booking page needs a connection; an address does not.
    var requiresInternet: Bool { kind != .address }
}

struct SupportResource: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let kind: ResourceKind
    let summary: String
    let whyItHelps: String
    let offers: [String]
    let provenance: Provenance
    let contactVerification: ContactVerification
    let contactNote: String
    let contacts: [ContactDetail]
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

struct GlossaryTerm: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let term: String
    /// Plain-language English explanation written by the app's author.
    let plain: String
    let detail: String?
    /// Related sources (the explanation itself is editorial).
    let sourceIDs: [String]
}

struct ScopeMessage: Codable, Hashable, Sendable {
    let reason: ScopeReason
    let title: String
    let body: String
    let suggestions: [String]
}

struct DocumentOption: Codable, Identifiable, Hashable, Sendable {
    let id: String
    /// Used inside the situation-card sentence, e.g. "my passport".
    let label: String
    /// Used in lists and controls, e.g. "Passport".
    let title: String
}

struct PhraseLibrary: Codable, Hashable, Sendable {
    let newlyArrived: String
    let firstTaxCode: String
    let permitSubmitted: String
    let permitNotApplied: String
    let permitNotIssued: String
    let permitIssued: String
    let documentsIntro: String
    let closingQuestion: String
    let writeDownRequest: String
    let documents: [DocumentOption]
}

/// Facts a rehearsal choice can propose. Applied to the card only when the student confirms.
struct FactPatch: Codable, Hashable, Sendable {
    var permitApplicationSubmitted: Bool?
    var permitIssued: Bool?
    var documentID: String?
    var documentHave: Bool?

    func merged(with other: FactPatch?) -> FactPatch {
        guard let other else { return self }
        var m = self
        if let v = other.permitApplicationSubmitted { m.permitApplicationSubmitted = v }
        if let v = other.permitIssued { m.permitIssued = v }
        if let d = other.documentID { m.documentID = d; m.documentHave = other.documentHave }
        return m
    }

    var isEmpty: Bool { permitApplicationSubmitted == nil && permitIssued == nil && documentID == nil }
}

struct RehearsalChoice: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let next: String
    /// Facts this choice proposes for the card (state change).
    let patch: FactPatch?
    /// Facts the label itself states, e.g. "I have a receipt" needs the receipt. Eligibility only; changes nothing.
    let requires: FactPatch?
}

struct RehearsalNode: Codable, Identifiable, Hashable, Sendable {
    enum Speaker: String, Codable, Sendable { case staff, student, guide }
    let id: String
    let speaker: Speaker
    let text: String
    let note: String?
    let glossaryIDs: [String]
    let isEnd: Bool?
    let choices: [RehearsalChoice]
    /// Facts a student line states as true, so it is only reached when they are confirmed.
    let claims: FactPatch?

    var ends: Bool { isEnd ?? false }
}

struct RehearsalScene: Codable, Hashable, Sendable {
    let disclaimer: String
    let setting: String
    let startNodeID: String
    let nodes: [RehearsalNode]

    func node(_ id: String) -> RehearsalNode? { nodes.first { $0.id == id } }
}

/// One authored "next move" for a branch of the demo. Chosen by confirmed facts, never generated.
/// What a source says (`sourcedNote`) is kept apart from what the app suggests (`suggestion`).
struct DemoMove: Codable, Hashable, Sendable {
    let action: String
    /// Only what the listed sources support.
    let sourcedNote: String
    /// The app's own advice. Shown with a "Primo Passo suggests" label, never as a source's words.
    let suggestion: String
    let taskID: String?
    let sourceIDs: [String]
    /// A question the student can save for a real support person. Neutral about unconfirmed facts.
    let supportQuestion: String
}

struct StoryContent: Codable, Hashable, Sendable {
    /// Authored from Kapil's account of his own experience. Draft wording: Kapil approves it.
    let creatorOpeningParagraphs: [String]
    let creatorClosingParagraphs: [String]
    let demoStudentName: String
    /// The fictional sample's scope (type D study visa, PoliTO). Never Kapil's history.
    let demoStudentDescription: String
    /// Short label shown before the encounter; the full note is under "About this scene".
    let sceneLabel: String
    let momentReconstructionNote: String
    let momentStaffLine: String
    let momentStaffLineEnglish: String
    let momentTermIDs: [String]
    let explainIntro: String
    /// What the student can honestly say when the permit question is unanswered.
    let unsureAnswer: String
    /// Keyed by `DemoBranch.rawValue`.
    let nextMoves: [String: DemoMove]
    let supportPeopleNote: String
    /// The closing bookend: the same counter, now prepared.
    let bookendTitle: String
    let bookendStaffLine: String
    let bookendNote: String

    var creatorParagraphs: [String] { creatorOpeningParagraphs + creatorClosingParagraphs }
}

struct ContentPack: Codable, Sendable {
    static let supportedSchemaVersion = 2

    let schemaVersion: Int
    let contentVersion: String
    let locale: String
    let researchDate: String
    let sources: [SourceRecord]
    let glossary: [GlossaryTerm]
    let tasks: [JourneyTask]
    let resources: [SupportResource]
    let helpTopics: [HelpTopic]
    let scopeMessages: [ScopeMessage]
    let phrases: PhraseLibrary
    let rehearsal: RehearsalScene
    let story: StoryContent

    func task(_ id: String) -> JourneyTask? { tasks.first { $0.id == id } }
    func term(_ id: String) -> GlossaryTerm? { glossary.first { $0.id == id } }
    func source(_ id: String) -> SourceRecord? { sources.first { $0.id == id } }
    func document(_ id: String) -> DocumentOption? { phrases.documents.first { $0.id == id } }
}
