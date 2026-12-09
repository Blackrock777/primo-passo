import Foundation

/// A hard deadline for work the app does not control (the on-device model, the notification system).
enum Deadline {
    struct TimedOut: Error {}

    /// Returns `op`'s result, or throws `TimedOut` after `limit`, or `CancellationError` if the caller
    /// is cancelled, whichever comes first, even if `op` ignores cancellation.
    /// The operation runs in an unstructured task: on timeout it is cancelled and its late result dropped.
    nonisolated static func run<T: Sendable>(_ limit: Duration,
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
