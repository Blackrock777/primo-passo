import Foundation

enum StoreError: Error, Equatable {
    /// The file was written by a newer version of the app. It is left untouched.
    case newerSchema(Int)
    /// The file could not be read. It was moved aside (not deleted) to the named backup.
    case recoveredFromUnreadableFile(backupName: String)
    /// The file could not be read and could not be moved aside either. Nothing was changed.
    case backupFailed(String)
    case writeFailed(String)
    case deleteFailed(String)
}

/// A small persistence boundary. Personal and demo state each get their own store instance,
/// so the demo can never write to personal progress.
protocol StateStore: AnyObject, Sendable {
    func load() throws -> JourneyState
    func save(_ state: JourneyState) throws
    /// Deletes the saved state and any recovery copies the app made.
    func deleteAll() throws
    /// Moves the current file aside, keeping its bytes, so a fresh start cannot overwrite it.
    func preserveCurrentFile(reason: String) throws -> String?
}

/// Why a Codable file and not SwiftData: the state is one small document that is always read
/// and written whole; an atomic JSON file is easy to inspect, test, version, back up and delete.
final class FileStateStore: StateStore, @unchecked Sendable {
    let url: URL
    private let lock = NSLock()
    private let fm = FileManager.default

    init(url: URL) { self.url = url }

    static func personalDefault() -> FileStateStore {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PrimoPasso", isDirectory: true)
        return FileStateStore(url: dir.appendingPathComponent("personal-state.json"))
    }

    private var stem: String { url.deletingPathExtension().lastPathComponent }

    /// App-owned recovery files: "<stem>.<reason>-<timestamp>-<uuid>.json".
    func recoveryFiles() -> [URL] {
        let dir = url.deletingLastPathComponent()
        let names = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
        return names.filter { $0.hasPrefix(stem + ".") && $0 != url.lastPathComponent }
            .map { dir.appendingPathComponent($0) }
    }

    func load() throws -> JourneyState {
        lock.lock(); defer { lock.unlock() }
        guard fm.fileExists(atPath: url.path) else { return JourneyState() }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw StoreError.backupFailed("Could not read the saved file: \(error.localizedDescription)") }
        do {
            return try StateMigrator.migrate(data)
        } catch let e as StoreError {
            throw e   // newer schema: never touch the file
        } catch {
            let name = try moveAside(reason: "unreadable")
            throw StoreError.recoveredFromUnreadableFile(backupName: name)
        }
    }

    func save(_ state: JourneyState) throws {
        lock.lock(); defer { lock.unlock() }
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            var options: Data.WritingOptions = [.atomic]
            #if os(iOS)
            options.insert(.completeFileProtectionUntilFirstUserAuthentication)
            #endif
            try encoder.encode(state).write(to: url, options: options)
        } catch {
            throw StoreError.writeFailed(error.localizedDescription)
        }
    }

    func deleteAll() throws {
        lock.lock(); defer { lock.unlock() }
        do {
            for file in recoveryFiles() { try fm.removeItem(at: file) }
            if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
        } catch {
            throw StoreError.deleteFailed(error.localizedDescription)
        }
    }

    func preserveCurrentFile(reason: String) throws -> String? {
        lock.lock(); defer { lock.unlock() }
        guard fm.fileExists(atPath: url.path) else { return nil }
        return try moveAside(reason: reason)
    }

    /// Unique name every time, so two recoveries in the same second never collide.
    private func moveAside(reason: String) throws -> String {
        let stamp = Int(Date().timeIntervalSince1970)
        let name = "\(stem).\(reason)-\(stamp)-\(UUID().uuidString.prefix(8)).json"
        do {
            try fm.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent(name))
        } catch {
            throw StoreError.backupFailed(error.localizedDescription)
        }
        return name
    }
}

final class InMemoryStateStore: StateStore, @unchecked Sendable {
    private var state: JourneyState
    private let lock = NSLock()
    private(set) var saveCount = 0

    init(_ state: JourneyState = JourneyState()) { self.state = state }

    func load() throws -> JourneyState { lock.lock(); defer { lock.unlock() }; return state }
    func save(_ s: JourneyState) throws { lock.lock(); defer { lock.unlock() }; state = s; saveCount += 1 }
    func deleteAll() throws { lock.lock(); defer { lock.unlock() }; state = JourneyState() }
    func preserveCurrentFile(reason: String) throws -> String? { nil }
}

// MARK: - Migration

enum StateMigrator {
    private struct Envelope: Decodable { let schemaVersion: Int? }

    static func migrate(_ data: Data) throws -> JourneyState {
        let version = (try JSONDecoder().decode(Envelope.self, from: data)).schemaVersion ?? 1
        if version > JourneyState.currentSchemaVersion { throw StoreError.newerSchema(version) }
        var state: JourneyState
        if version < 2 {
            state = try migrateV1(data)
        } else {
            state = try JSONDecoder().decode(JourneyState.self, from: data)
        }
        state.schemaVersion = JourneyState.currentSchemaVersion
        return state
    }

    /// v1 kept progress answers inside the profile and could not tell "unanswered" from "not started".
    private struct V1: Decodable {
        struct Profile: Decodable {
            var city: City?; var institution: Institution?; var situation: Situation?
            var stayLength: StayLength?; var arrivalDay: CalendarDay?
            var hasOfficialTaxCode: Bool?; var permitStage: String?; var healthCover: String?; var accommodation: String?
        }
        struct Progress: Decodable { var status: TaskStatus; var checklist: [String: Bool]? }
        var profile: Profile?
        var progress: [String: Progress]?
        var appointments: [Appointment]?
        var savedQuestions: [SavedQuestion]?
    }

    /// v1 checklist answers that mean exactly one shared document today (same item, same meaning).
    /// "Passport or national ID", "All original documents" and "Admission and enrolment evidence"
    /// are deliberately absent: they do not establish one document, so they stay in the task
    /// checklist (kept, recoverable) and the student is asked again.
    static let v1DocumentEquivalents: [(task: String, item: String, document: String)] = [
        ("tax-code", "tc-visa", "visa"),
        ("permit-submit", "ps-originals", "passport"),       // v1 title: "Original passport"
        ("questura-fingerprinting", "qf-receipt", "permit-receipt"),
    ]

    static func migrateV1Documents(_ s: inout JourneyState) {
        var found: [String: Set<Bool>] = [:]
        for e in v1DocumentEquivalents {
            if let v = s.progress[e.task]?.checklist[e.item] { found[e.document, default: []].insert(v) }
        }
        for (doc, values) in found where values.count == 1 && s.facts.documents[doc] == nil {
            s.facts.documents[doc] = values.first   // contradictory old answers stay unknown
        }
    }

    static func migrateV1(_ data: Data) throws -> JourneyState {
        let old = try JSONDecoder().decode(V1.self, from: data)
        var s = JourneyState()
        let p = old.profile
        s.profile = StudentProfile(city: p?.city, institution: p?.institution, situation: p?.situation,
                                   stayLength: p?.stayLength, arrivalDay: p?.arrivalDay)
        func set(_ id: String, _ status: TaskStatus) { s.progress[id, default: TaskProgress()].status = status }

        if p?.hasOfficialTaxCode == true { set("tax-code", .completed); s.facts.firstTaxCodeRequest = false }
        switch p?.permitStage {
        case "notStarted": set("permit-prepare", .notStarted); s.facts.permitApplicationSubmitted = false
        case "preparingKit": set("permit-prepare", .preparing); s.facts.permitApplicationSubmitted = false
        case "submitted": set("permit-prepare", .completed); set("permit-submit", .submitted); s.facts.permitApplicationSubmitted = true
        case "fingerprintingAttended":
            set("permit-prepare", .completed); set("permit-submit", .completed); set("questura-fingerprinting", .waiting)
            s.facts.permitApplicationSubmitted = true
        default: break
        }
        switch p?.healthCover {
        case "haveEvidence": set("health-cover", .completed)
        case "preparing": set("health-cover", .preparing)
        case "none": set("health-cover", .notStarted)
        default: break
        }
        switch p?.accommodation {
        case "secured": set("housing", .completed)
        case "searching": set("housing", .preparing)
        default: break
        }
        // v1 wrote .notStarted as a default, so it means "unanswered". Other explicit statuses win.
        for (id, prog) in old.progress ?? [:] {
            if prog.status != .notStarted { set(id, prog.status) }
            if let c = prog.checklist, !c.isEmpty { s.progress[id, default: TaskProgress()].checklist = c }
        }
        s.appointments = old.appointments ?? []
        s.savedQuestions = old.savedQuestions ?? []
        migrateV1Documents(&s)
        StateTransitions.alignFactsWithProgress(&s)
        return s
    }
}
