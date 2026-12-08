import Foundation
import Observation

/// "What's worrying you?" — turns a short free-text worry into ONE bundled help topic.
///
/// Safety rules:
/// - The model may only pick a topic ID from the bundled list; anything else is discarded.
/// - The app then shows the authored topic and its sources. No generated text is ever shown.
/// - A deterministic keyword matcher is always available, and the topic list is always visible.
/// - Model unavailable / error / timeout / refusal / ambiguity all fall back to keywords.

enum ClassifierAvailability: Equatable, Sendable {
    case available
    case unavailable(String)
}

protocol WorryClassifier: Sendable {
    func availability() async -> ClassifierAvailability
    /// Returns a topic ID chosen from `topics`, or nil if none fits.
    func classify(_ worry: String, topics: [HelpTopic]) async throws -> String?
}

/// Deterministic keyword matcher. Always available; also the fallback.
enum KeywordMatcher {
    static func match(_ text: String, topics: [HelpTopic]) -> HelpTopic? {
        let q = text.lowercased()
        let scored = topics.map { t -> (HelpTopic, Int) in
            let hits = t.keywords.filter { q.contains($0.lowercased()) }.count
                + (q.contains(t.title.lowercased()) ? 2 : 0)
            return (t, hits)
        }
        guard let best = scored.max(by: { $0.1 < $1.1 }), best.1 > 0 else { return nil }
        // Ambiguous ties are not guessed.
        if scored.filter({ $0.1 == best.1 }).count > 1 { return nil }
        return best.0
    }
}

@MainActor @Observable
final class WorryRouter {
    enum Method: Equatable { case onDevice, keywords }
    enum Outcome: Equatable {
        case idle
        case working
        case matched(topicID: String, method: Method)
        case noMatch(note: String?)
    }

    private let classifier: WorryClassifier?
    private let timeout: Duration
    private(set) var outcome: Outcome = .idle
    private(set) var modelStatus: ClassifierAvailability = .unavailable("Not checked yet")
    private var generation = 0

    init(classifier: WorryClassifier?, timeout: Duration = .seconds(8)) {
        self.classifier = classifier
        self.timeout = timeout
    }

    func refreshAvailability() async {
        modelStatus = await classifier?.availability() ?? .unavailable("On-device model not included")
    }

    func reset() { generation += 1; outcome = .idle }

    func submit(_ worry: String, topics: [HelpTopic]) async {
        let text = worry.trimmingCharacters(in: .whitespacesAndNewlines)
        generation += 1
        let mine = generation
        guard !text.isEmpty else { outcome = .idle; return }
        outcome = .working

        var note: String?
        if let classifier, await classifier.availability() == .available {
            do {
                let id = try await withTimeout(timeout) { try await classifier.classify(String(text.prefix(300)), topics: topics) }
                guard mine == generation else { return }                       // a newer question replaced this one
                if let id, topics.contains(where: { $0.id == id }) {           // only bundled IDs are accepted
                    outcome = .matched(topicID: id, method: .onDevice)
                    return
                }
                note = "The on-device model was not sure."
            } catch is CancellationError {
                return
            } catch {
                guard mine == generation else { return }
                note = "The on-device model could not help this time."
            }
        }
        guard mine == generation else { return }
        if let t = KeywordMatcher.match(text, topics: topics) {
            outcome = .matched(topicID: t.id, method: .keywords)
        } else {
            outcome = .noMatch(note: note)
        }
    }

    struct TimedOut: Error {}

    private func withTimeout<T: Sendable>(_ limit: Duration, _ op: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await op() }
            group.addTask { try await Task.sleep(for: limit); throw TimedOut() }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw TimedOut() }
            return first
        }
    }
}
