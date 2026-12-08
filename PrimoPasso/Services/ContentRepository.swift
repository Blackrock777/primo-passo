import Foundation

enum ContentError: Error, Equatable {
    case missingResource(String)
    case unsupportedSchema(Int)
    case invalid([String])
}

/// Loads the bundled, English-only content pack. No network.
struct ContentRepository: Sendable {
    let pack: ContentPack

    static func loadBundled(bundle: Bundle = .main, name: String = "content-en") throws -> ContentRepository {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw ContentError.missingResource(name)
        }
        return try load(data: Data(contentsOf: url))
    }

    static func load(data: Data) throws -> ContentRepository {
        let pack = try JSONDecoder().decode(ContentPack.self, from: data)
        guard pack.schemaVersion <= ContentPack.supportedSchemaVersion else {
            throw ContentError.unsupportedSchema(pack.schemaVersion)
        }
        let problems = validate(pack)
        guard problems.isEmpty else { throw ContentError.invalid(problems) }
        return ContentRepository(pack: pack)
    }

    /// Referential integrity: every ID used anywhere must resolve, and dependencies must not cycle.
    static func validate(_ p: ContentPack) -> [String] {
        var problems: [String] = []
        let sourceIDs = Set(p.sources.map(\.id))
        let taskIDs = Set(p.tasks.map(\.id))
        let resourceIDs = Set(p.resources.map(\.id))

        func dupes(_ ids: [String], _ kind: String) {
            for (id, n) in Dictionary(grouping: ids, by: { $0 }).mapValues(\.count) where n > 1 {
                problems.append("duplicate \(kind) id \(id)")
            }
        }
        dupes(p.sources.map(\.id), "source")
        dupes(p.tasks.map(\.id), "task")
        dupes(p.resources.map(\.id), "resource")
        dupes(p.helpTopics.map(\.id), "help topic")
        dupes(p.tasks.flatMap { $0.whatToBring.map(\.id) }, "checklist item")

        for t in p.tasks {
            if t.sourceIDs.isEmpty { problems.append("task \(t.id) has no source") }
            for s in t.sourceIDs where !sourceIDs.contains(s) { problems.append("task \(t.id) -> missing source \(s)") }
            for d in t.prerequisites + t.parallelWith where !taskIDs.contains(d) { problems.append("task \(t.id) -> missing task \(d)") }
            for r in t.resourceIDs where !resourceIDs.contains(r) { problems.append("task \(t.id) -> missing resource \(r)") }
        }
        for r in p.resources {
            if r.sourceIDs.isEmpty { problems.append("resource \(r.id) has no source") }
            for s in r.sourceIDs where !sourceIDs.contains(s) { problems.append("resource \(r.id) -> missing source \(s)") }
        }
        for h in p.helpTopics {
            for t in h.taskIDs where !taskIDs.contains(t) { problems.append("help \(h.id) -> missing task \(t)") }
            for r in h.resourceIDs where !resourceIDs.contains(r) { problems.append("help \(h.id) -> missing resource \(r)") }
        }
        for id in JourneyEngine.pilotOrder where !taskIDs.contains(id) { problems.append("pilot order -> missing task \(id)") }
        if !taskIDs.contains(p.story.demoChecklistTaskID) { problems.append("story -> missing task \(p.story.demoChecklistTaskID)") }
        for reason in ScopeReason.allCases where !p.scopeMessages.contains(where: { $0.reason == reason }) {
            problems.append("missing scope message \(reason.rawValue)")
        }

        // Cycle check over prerequisites.
        let prereqs = Dictionary(uniqueKeysWithValues: p.tasks.map { ($0.id, $0.prerequisites) })
        func hasCycle(_ id: String, _ path: Set<String>) -> Bool {
            if path.contains(id) { return true }
            return (prereqs[id] ?? []).contains { hasCycle($0, path.union([id])) }
        }
        for t in p.tasks where hasCycle(t.id, []) { problems.append("prerequisite cycle at \(t.id)") }
        return problems
    }

    func task(_ id: String) -> JourneyTask? { pack.tasks.first { $0.id == id } }
    func resource(_ id: String) -> SupportResource? { pack.resources.first { $0.id == id } }
    func source(_ id: String) -> SourceRecord? { pack.sources.first { $0.id == id } }
    func sources(_ ids: [String]) -> [SourceRecord] { ids.compactMap(source) }

    func resources(for profile: StudentProfile?) -> [SupportResource] {
        // PoliTO-only services appear only when the institution is PoliTO (or in the PoliTO demo).
        pack.resources.filter { !$0.poliToOnly || (profile?.isPoliTO ?? true) }
    }
}
