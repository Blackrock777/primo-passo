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

    /// Referential integrity: every ID used anywhere must resolve, IDs must be unique, and
    /// dependencies must not cycle. Never traps on malformed input.
    static func validate(_ p: ContentPack) -> [String] {
        var problems: [String] = []
        let sourceIDs = Set(p.sources.map(\.id))
        let taskIDs = Set(p.tasks.map(\.id))
        let resourceIDs = Set(p.resources.map(\.id))
        let glossaryIDs = Set(p.glossary.map(\.id))
        let documentIDs = Set(p.phrases.documents.map(\.id))

        func dupes(_ ids: [String], _ kind: String) {
            for (id, n) in Dictionary(grouping: ids, by: { $0 }).mapValues(\.count) where n > 1 {
                problems.append("duplicate \(kind) id \(id)")
            }
        }
        dupes(p.sources.map(\.id), "source")
        dupes(p.tasks.map(\.id), "task")
        dupes(p.resources.map(\.id), "resource")
        dupes(p.helpTopics.map(\.id), "help topic")
        dupes(p.glossary.map(\.id), "glossary")
        dupes(p.phrases.documents.map(\.id), "document")
        dupes(p.rehearsal.nodes.map(\.id), "rehearsal node")
        for node in p.rehearsal.nodes {
            dupes(node.choices.map(\.id), "choice in \(node.id)")
        }
        dupes(p.tasks.flatMap { $0.whatToBring.map(\.id) }, "checklist item")

        func check(_ ids: [String], in valid: Set<String>, _ owner: String, _ kind: String) {
            for id in ids where !valid.contains(id) { problems.append("\(owner) -> missing \(kind) \(id)") }
        }

        for t in p.tasks {
            if t.sourceIDs.isEmpty { problems.append("task \(t.id) has no source") }
            check(t.sourceIDs, in: sourceIDs, "task \(t.id)", "source")
            check(t.prerequisites + t.parallelWith, in: taskIDs, "task \(t.id)", "task")
            check(t.resourceIDs, in: resourceIDs, "task \(t.id)", "resource")
            check(t.glossaryIDs, in: glossaryIDs, "task \(t.id)", "glossary")
            check(t.whatToBring.compactMap(\.documentID), in: documentIDs, "task \(t.id)", "document")
        }
        for r in p.resources {
            if r.sourceIDs.isEmpty { problems.append("resource \(r.id) has no source") }
            check(r.sourceIDs + r.contacts.map(\.sourceID), in: sourceIDs, "resource \(r.id)", "source")
        }
        for g in p.glossary { check(g.sourceIDs, in: sourceIDs, "glossary \(g.id)", "source") }
        for h in p.helpTopics {
            check(h.taskIDs, in: taskIDs, "help \(h.id)", "task")
            check(h.resourceIDs, in: resourceIDs, "help \(h.id)", "resource")
        }
        for n in p.rehearsal.nodes {
            check(n.glossaryIDs, in: glossaryIDs, "rehearsal \(n.id)", "glossary")
            check(n.choices.compactMap { $0.patch?.documentID }, in: documentIDs, "rehearsal \(n.id)", "document")
        }
        problems += RehearsalEngine.problems(in: p.rehearsal)
        check(JourneyEngine.pilotOrder, in: taskIDs, "pilot order", "task")
        check(p.story.momentTermIDs, in: glossaryIDs, "story moment", "glossary")
        check(CounterPaper.allCases.map(\.id), in: glossaryIDs, "document board", "glossary")
        for src in p.sources where src.editorialStatus == .reviewedByAuthor && src.humanCheckedOn == nil {
            problems.append("source \(src.id) is marked checked by a person but has no humanCheckedOn date")
        }
        if p.story.creatorOpeningParagraphs.isEmpty || p.story.creatorClosingParagraphs.isEmpty {
            problems.append("story needs the creator's opening and closing paragraphs")
        }
        for branch in DemoBranch.allCases {
            guard let move = p.story.nextMoves[branch.rawValue] else { problems.append("story missing next move \(branch.rawValue)"); continue }
            check(move.taskID.map { [$0] } ?? [], in: taskIDs, "next move \(branch.rawValue)", "task")
            check(move.sourceIDs, in: sourceIDs, "next move \(branch.rawValue)", "source")
            if move.sourceIDs.isEmpty { problems.append("next move \(branch.rawValue) has no source") }
        }
        for n in p.rehearsal.nodes where !n.ends
            && RehearsalEngine.honestChoices(n, facts: SituationFacts(), scene: p.rehearsal).isEmpty {
            problems.append("rehearsal \(n.id) has no answer for a student who is unsure")
        }
        for n in p.rehearsal.nodes {
            check(n.choices.compactMap { $0.requires?.documentID } + [n.claims?.documentID].compactMap { $0 },
                  in: documentIDs, "rehearsal \(n.id)", "document")
        }
        for reason in ScopeReason.allCases where !p.scopeMessages.contains(where: { $0.reason == reason }) {
            problems.append("missing scope message \(reason.rawValue)")
        }

        // Cycle check over prerequisites. Duplicate IDs are reported above, not trapped on here.
        let prereqs = Dictionary(p.tasks.map { ($0.id, $0.prerequisites) }, uniquingKeysWith: { first, _ in first })
        func hasCycle(_ id: String, _ path: Set<String>) -> Bool {
            if path.contains(id) { return true }
            return (prereqs[id] ?? []).contains { hasCycle($0, path.union([id])) }
        }
        for t in p.tasks where hasCycle(t.id, []) { problems.append("prerequisite cycle at \(t.id)") }
        return problems
    }

    func task(_ id: String) -> JourneyTask? { pack.task(id) }
    func resource(_ id: String) -> SupportResource? { pack.resources.first { $0.id == id } }
    func source(_ id: String) -> SourceRecord? { pack.source(id) }
    func sources(_ ids: [String]) -> [SourceRecord] { ids.compactMap(source) }

    /// One applicability rule for every list of support: PoliTO-only services need an explicit PoliTO answer.
    static func isApplicable(_ r: SupportResource, to profile: StudentProfile) -> Bool {
        !r.poliToOnly || profile.isPoliTO
    }

    func resources(for profile: StudentProfile) -> [SupportResource] {
        pack.resources.filter { Self.isApplicable($0, to: profile) }
    }

    func resources(_ ids: [String], for profile: StudentProfile) -> [SupportResource] {
        ids.compactMap(resource).filter { Self.isApplicable($0, to: profile) }
    }

    func hiddenPoliToResourceCount(_ ids: [String]? = nil, for profile: StudentProfile) -> Int {
        let pool = ids.map { $0.compactMap(resource) } ?? pack.resources
        return pool.filter { !Self.isApplicable($0, to: profile) }.count
    }
}
