import Foundation

struct CardSentence: Equatable, Sendable, Identifiable {
    /// What a sentence is about, so screens can choose sentences by meaning rather than position.
    enum Topic: Equatable, Sendable { case arrival, taxCode, permit, documents, closing }
    let text: String
    /// Which confirmed fact produced this sentence ("Why this sentence?").
    let because: String
    let topic: Topic
    var id: String { text }
}

struct PhraseCard: Equatable, Sendable {
    let sentences: [CardSentence]
    let followUp: String
    var text: String { sentences.map(\.text).joined(separator: " ") }
    /// Sentences built from the student's facts (excludes the always-present closing question).
    var assertionCount: Int { max(0, sentences.count - 1) }

    func sentences(about topics: Set<CardSentence.Topic>) -> [CardSentence] { sentences.filter { topics.contains($0.topic) } }
}

/// Deterministic, authored-only card builder used by both the demo and personal mode.
/// Every assertion needs its own explicitly confirmed fact; unknown facts produce nothing.
enum PhraseCardBuilder {
    static func build(facts: SituationFacts, library: PhraseLibrary) -> PhraseCard {
        var s: [CardSentence] = []
        if facts.newlyArrived == true {
            s.append(.init(text: library.newlyArrived, because: "You confirmed you are a newly arrived international student.", topic: .arrival))
        }
        if facts.firstTaxCodeRequest == true {
            s.append(.init(text: library.firstTaxCode, because: "You confirmed you want to request your first Italian tax code.", topic: .taxCode))
        }
        if facts.permitIssued == true {
            s.append(.init(text: library.permitIssued, because: "You confirmed you have a residence permit.", topic: .permit))
        } else {
            if facts.permitApplicationSubmitted == true {
                s.append(.init(text: library.permitSubmitted, because: "You confirmed you have submitted your permit application.", topic: .permit))
            } else if facts.permitApplicationSubmitted == false {
                s.append(.init(text: library.permitNotApplied, because: "You confirmed you have not applied for a permit yet.", topic: .permit))
            }
            // "Not issued" needs its own confirmation, and is redundant once "not applied" is said.
            if facts.permitIssued == false && facts.permitApplicationSubmitted != false {
                s.append(.init(text: library.permitNotIssued, because: "You confirmed your permit has not been issued.", topic: .permit))
            }
        }
        let have = library.documents.filter { facts.documents[$0.id] == true }
        if !have.isEmpty {
            s.append(.init(text: library.documentsIntro + " " + listSentence(have.map(\.label)) + ".",
                           because: "You marked these documents as \"Have it\": \(have.map(\.title).joined(separator: ", ")). Documents marked missing or not answered are left out.", topic: .documents))
        }
        s.append(.init(text: library.closingQuestion,
                       because: "Always included. It asks staff which procedure applies instead of assuming the answer.", topic: .closing))
        return PhraseCard(sentences: s, followUp: library.writeDownRequest)
    }

    static func listSentence(_ items: [String]) -> String {
        switch items.count {
        case 0: ""
        case 1: items[0]
        case 2: "\(items[0]) and \(items[1])"
        default: items.dropLast().joined(separator: ", ") + " and " + items.last!
        }
    }
}

// MARK: - Rehearsal

struct RehearsalState: Equatable, Sendable {
    var nodeID: String
    var history: [String] = []
    /// Facts proposed by the choices made. Applied only when the student confirms.
    var proposed = FactPatch()
    /// The proposed facts before each step, so going back is exact.
    var proposedHistory: [FactPatch] = []
}

enum RehearsalEngine {
    static func start(_ scene: RehearsalScene) -> RehearsalState { RehearsalState(nodeID: scene.startNodeID) }

    static func choose(_ choiceID: String, state: RehearsalState, scene: RehearsalScene) -> RehearsalState? {
        guard let node = scene.node(state.nodeID),
              let choice = node.choices.first(where: { $0.id == choiceID }),
              scene.node(choice.next) != nil else { return nil }
        var next = state
        next.history.append(state.nodeID)
        next.proposedHistory.append(state.proposed)
        next.nodeID = choice.next
        next.proposed = state.proposed.merged(with: choice.patch)
        return next
    }

    static func back(_ state: RehearsalState) -> RehearsalState {
        guard let previous = state.history.last, let patch = state.proposedHistory.last else { return state }
        var s = state
        s.nodeID = previous
        s.proposed = patch
        s.history.removeLast()
        s.proposedHistory.removeLast()
        return s
    }

    /// The choices a student can make without claiming anything they have not confirmed.
    /// A choice is offered only if its proposed facts, the facts its label states, and the facts
    /// stated by the line it leads to are all confirmed. A missing patch is not a free pass.
    static func honestChoices(_ node: RehearsalNode, facts: SituationFacts, scene: RehearsalScene) -> [RehearsalChoice] {
        node.choices.filter { c in
            isConfirmed(c.patch, facts: facts) && isConfirmed(c.requires, facts: facts)
                && isConfirmed(scene.node(c.next)?.claims, facts: facts)
        }
    }

    /// Every stated fact must equal a confirmed fact. Unknown confirms nothing.
    static func isConfirmed(_ patch: FactPatch?, facts: SituationFacts) -> Bool {
        guard let p = patch else { return true }
        if let v = p.permitIssued, facts.permitIssued != v { return false }
        // Exact match only: a permit holder is not offered "I have submitted an application",
        // which is true in a way but sends the conversation down the wrong path.
        if let v = p.permitApplicationSubmitted, facts.permitApplicationSubmitted != v { return false }
        if let d = p.documentID, let have = p.documentHave, facts.documents[d] != have { return false }
        return true
    }

    /// Reachable node IDs and whether every path ends — used by content validation.
    static func problems(in scene: RehearsalScene) -> [String] {
        var problems: [String] = []
        guard scene.node(scene.startNodeID) != nil else { return ["rehearsal start node missing"] }
        for n in scene.nodes {
            if !n.ends && n.choices.isEmpty { problems.append("rehearsal node \(n.id) is a dead end") }
            for c in n.choices where scene.node(c.next) == nil { problems.append("rehearsal \(n.id) -> missing node \(c.next)") }
        }
        // A visited set alone misses a back edge. Even a cycle with an exit
        // allows an unbounded rehearsal and an ever-growing undo history.
        var seen = Set<String>()
        var visiting = Set<String>()
        func walk(_ id: String) {
            if visiting.contains(id) {
                problems.append("rehearsal cycle at \(id)")
                return
            }
            guard seen.insert(id).inserted, let node = scene.node(id) else { return }
            if node.ends, !node.choices.isEmpty {
                problems.append("rehearsal end \(id) has choices")
            }
            visiting.insert(id)
            for choice in node.choices { walk(choice.next) }
            visiting.remove(id)
        }
        walk(scene.startNodeID)
        for n in scene.nodes where !seen.contains(n.id) { problems.append("rehearsal node \(n.id) unreachable") }
        return problems
    }
}

