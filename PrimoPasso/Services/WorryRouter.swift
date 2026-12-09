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
    /// The trimmed question the current outcome answers. A result never outlives its question.
    private(set) var question: String?
    private var generation = 0
    /// The router owns its lookup, so a superseded or abandoned one is cancelled, not left running.
    private var current: Task<Void, Never>?
    /// Model calls still running, including ones that ignored cancellation after a timeout.
    /// While one is in flight, new questions use keywords instead of starting another model call.
    nonisolated let modelWork = InFlightCounter()

    init(classifier: WorryClassifier?, timeout: Duration = .seconds(8)) {
        self.classifier = classifier
        self.timeout = timeout
    }

    func refreshAvailability() async {
        modelStatus = await classifier?.availability() ?? .unavailable("On-device model not included")
    }

    func reset() { generation += 1; question = nil; outcome = .idle; current?.cancel(); current = nil }

    /// Starts a lookup owned by the router. A newer start, an edit, `reset()` or `cancel()` cancels it.
    func start(_ worry: String, topics: [HelpTopic]) {
        current?.cancel()
        current = Task { await submit(worry, topics: topics) }
    }

    /// For when the screen goes away.
    func cancel() { current?.cancel(); current = nil; if outcome == .working { outcome = .idle; question = nil } }

    /// Call on every edit. Any change to the question clears a result (or a pending lookup) for the old one.
    func textChanged(_ text: String) {
        guard outcome != .idle else { return }
        if text.trimmingCharacters(in: .whitespacesAndNewlines) != question { reset() }
    }

    func submit(_ worry: String, topics: [HelpTopic]) async {
        let text = worry.trimmingCharacters(in: .whitespacesAndNewlines)
        generation += 1
        let mine = generation
        guard !text.isEmpty else { question = nil; outcome = .idle; return }
        question = text
        outcome = .working

        var note: String?
        if modelWork.count > 0 {
            note = "The on-device model is still finishing an earlier question."
        } else if let classifier, await classifier.availability() == .available {
            guard mine == generation else { return }
            let work = modelWork
            do {
                let id = try await Self.withTimeout(timeout) {
                    work.begin(); defer { work.end() }
                    return try await classifier.classify(String(text.prefix(300)), topics: topics)
                }
                guard mine == generation else { return }                       // a newer question replaced this one
                if let id, topics.contains(where: { $0.id == id }) {           // only bundled IDs are accepted
                    outcome = .matched(topicID: id, method: .onDevice)
                    return
                }
                note = "The on-device model was not sure."
            } catch is CancellationError {
                // The caller went away. Never leave the screen saying "working".
                if mine == generation { outcome = .idle; question = nil }
                return
            } catch {
                guard mine == generation else { return }
                note = error is TimedOut ? "The on-device model took too long." : "The on-device model could not help this time."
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

    /// A hard UI deadline: returns (or throws `TimedOut`) after `limit` even if `op` ignores cancellation.
    /// The operation runs in an unstructured task, so a slow model cannot hold this call open;
    /// it is cancelled and its late result is dropped.
    nonisolated static func withTimeout<T: Sendable>(_ limit: Duration,
                                                     _ op: @escaping @Sendable () async throws -> T) async throws -> T {
        let gate = ResumeOnce<T>()
        let work = Task { do { gate.resume(.success(try await op())) } catch { gate.resume(.failure(error)) } }
        let timer = Task { try? await Task.sleep(for: limit); gate.resume(.failure(TimedOut())) }
        defer { work.cancel(); timer.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { gate.install($0) }
        } onCancel: {
            gate.resume(.failure(CancellationError()))
        }
    }
}

/// Resumes a continuation exactly once, whichever of result, timeout or cancellation comes first.
/// A result that arrives before the continuation is installed is kept and delivered on install.
private final class ResumeOnce<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Error>?
    private var early: Result<T, Error>?
    private var done = false

    func install(_ c: CheckedContinuation<T, Error>) {
        lock.lock()
        if let early { done = true; lock.unlock(); c.resume(with: early); return }
        continuation = c
        lock.unlock()
    }

    func resume(_ result: Result<T, Error>) {
        lock.lock()
        guard !done else { lock.unlock(); return }
        if let c = continuation {
            done = true; continuation = nil; lock.unlock()
            c.resume(with: result)
        } else {
            if early == nil { early = result }
            lock.unlock()
        }
    }
}

/// A thread-safe count of running operations.
final class InFlightCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    func begin() { lock.lock(); value += 1; lock.unlock() }
    func end() { lock.lock(); value -= 1; lock.unlock() }
}
