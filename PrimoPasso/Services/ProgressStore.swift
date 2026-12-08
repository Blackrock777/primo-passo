import Foundation

enum StoreError: Error, Equatable {
    case newerSchema(Int)
}

/// A small persistence boundary. Personal and demo state each get their own store instance,
/// so the demo can never write to personal progress.
protocol StateStore: AnyObject, Sendable {
    func load() throws -> JourneyState
    func save(_ state: JourneyState) throws
    func deleteAll() throws
}

/// Why a Codable file and not SwiftData: the state is one small document that is always read
/// and written whole; an atomic JSON file is easy to inspect, test, version and delete.
final class FileStateStore: StateStore, @unchecked Sendable {
    let url: URL
    private let lock = NSLock()

    init(url: URL) { self.url = url }

    static func personalDefault() -> FileStateStore {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PrimoPasso", isDirectory: true)
        return FileStateStore(url: dir.appendingPathComponent("personal-state.json"))
    }

    func load() throws -> JourneyState {
        lock.lock(); defer { lock.unlock() }
        guard FileManager.default.fileExists(atPath: url.path) else { return JourneyState() }
        let data = try Data(contentsOf: url)
        do {
            return try StateMigrator.migrate(data)
        } catch StoreError.newerSchema(let v) {
            throw StoreError.newerSchema(v)   // never overwrite data written by a newer app
        } catch {
            // Unreadable file: keep a backup instead of destroying it, then start fresh.
            let backup = url.deletingPathExtension().appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: url, to: backup)
            return JourneyState()
        }
    }

    func save(_ state: JourneyState) throws {
        lock.lock(); defer { lock.unlock() }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try encoder.encode(state).write(to: url, options: options)
    }

    func deleteAll() throws {
        lock.lock(); defer { lock.unlock() }
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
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
}

enum StateMigrator {
    private struct Envelope: Decodable { let schemaVersion: Int? }

    static func migrate(_ data: Data) throws -> JourneyState {
        let version = (try JSONDecoder().decode(Envelope.self, from: data)).schemaVersion ?? 1
        if version > JourneyState.currentSchemaVersion { throw StoreError.newerSchema(version) }
        // Future: step-by-step upgrades, e.g. `if version == 1 { data = upgrade1to2(data) }`.
        var state = try JSONDecoder().decode(JourneyState.self, from: data)
        state.schemaVersion = JourneyState.currentSchemaVersion
        return state
    }
}
