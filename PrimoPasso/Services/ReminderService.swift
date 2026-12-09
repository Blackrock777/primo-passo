import Foundation
import UserNotifications

enum ReminderAuthorization: Equatable, Sendable { case notDetermined, denied, authorized }

/// The narrow boundary to the system. Tests use a fake.
@MainActor
protocol NotificationScheduler: AnyObject {
    func authorization() async -> ReminderAuthorization
    func requestAuthorization() async -> Bool
    /// Pending requests and their fire dates (nil if the date cannot be read).
    func pendingFireDates() async -> [String: Date?]
    func add(id: String, title: String, body: String, fireDate: Date) async throws
    func remove(ids: [String])
}

enum ReminderOutcome: Equatable, Sendable {
    case scheduled(Int)
    /// The student chose reminders but notifications are off. In-app reminders still show.
    case denied
    case noneRequested
    case nothingInFuture
    case sampleNotScheduled
    case failed(String)
    /// A newer edit or a delete replaced this request before it finished. Nothing of it remains scheduled.
    case superseded
    /// The system did not answer within `responseTimeout`. The request stays queued in order and
    /// runs when the system responds; the screen does not wait for it.
    case delayed
}

/// The result of checking the system's pending reminders against the saved appointments.
enum ReminderRepair: Equatable, Sendable {
    /// The system holds exactly the reminders the saved appointments ask for.
    case done
    /// The check is queued behind a call the system has not answered. It still runs, in order.
    case waiting
    /// Notifications are off. Reminders show in the app only; nothing to retry.
    case notificationsOff
    /// Some chosen reminders are not scheduled and could not be added without asking the student
    /// (permission not yet given, or an add failed). Offer a retry; never prompt on launch.
    case needsRetry
}

/// Owns system notifications for recorded appointments.
/// Identifiers are deterministic ("appt-<uuid>-<offset>"), so re-scheduling replaces rather than duplicates.
@MainActor
final class ReminderService {
    static let prefix = "appt-"
    /// Generic by default: no document names, offices or personal details on the lock screen.
    static let title = "Primo Passo"
    static let body = "You have an appointment soon. Open Primo Passo to check what to bring."

    let scheduler: NotificationScheduler
    let clock: AppClock
    /// Bumped by every sync and cancel of an appointment, at call time. A queued or running
    /// operation that has been overtaken stops adding; the newer one (which runs after it) cleans up.
    private var operations: [UUID: Int] = [:]
    /// All scheduler side effects run one at a time, in call order. `@MainActor` alone does not
    /// serialise work across `await`, so an older sync could otherwise interleave with a newer one.
    private var tail: Task<Void, Never>?
    /// How long a caller waits for its own result. Recovery policy for a stalled system call:
    /// - the caller is told `.delayed` (visible), never left waiting;
    /// - the queue keeps its order, so later work never interleaves with the stalled call;
    /// - the queue drains when the system answers, and launch reconciliation removes leftovers.
    /// The wait is not cut short while the student is answering the permission prompt.
    var responseTimeout: Duration = .seconds(10)
    /// Which queued operation is showing the permission prompt. Only that operation's caller keeps
    /// waiting past the timeout; callers queued behind it are told `.delayed` like any other.
    private var permissionOwner: Int?
    private var nextSequence = 0

    init(scheduler: NotificationScheduler, clock: AppClock) {
        self.scheduler = scheduler; self.clock = clock
    }

    static func identifier(_ id: UUID, _ offset: ReminderOffset) -> String { "\(prefix)\(id.uuidString)-\(offset.rawValue)" }
    static func identifiers(for id: UUID) -> [String] { ReminderOffset.allCases.map { identifier(id, $0) } }

    /// Future fire dates for the reminders the student chose.
    func plannedReminders(for appt: Appointment) -> [(ReminderOffset, Date)] {
        appt.reminders.compactMap { o in
            RomeTime.reminderDate(for: appt, offset: o).flatMap { $0 > clock.now ? (o, $0) : nil }
        }
    }

    /// Queues `op` to run after every previously queued operation has finished.
    ///
    /// What is guaranteed:
    /// - Order: the predecessor is captured before the tail is replaced, and an operation only awaits
    ///   work queued before it, so the chain cannot wait on itself or on later work.
    /// - Progress after failure: operations never throw, so a failed call does not stop the work behind it.
    ///
    /// What is not guaranteed, and how it is handled: if the system never answers a call, everything
    /// behind it waits. Nothing is skipped (skipping could let a stale reminder survive). Instead every
    /// caller gets a bounded answer (`.delayed`, or `false` from cleanup), `AppModel.remindersWaiting`
    /// shows the backlog, and launch reconciliation tidies up if the app is closed first.
    private func enqueue<T: Sendable>(_ op: @escaping @MainActor (Int) async -> T) -> (task: Task<T, Never>, sequence: Int) {
        nextSequence += 1
        let sequence = nextSequence
        let previous = tail
        let task = Task { @MainActor in
            await previous?.value
            return await op(sequence)
        }
        tail = Task { _ = await task.value }
        return (task, sequence)
    }

    /// The caller's view of a queued sync: its result, or `.delayed` if the system is slow.
    private func outcome(of task: Task<ReminderOutcome, Never>, sequence: Int) async -> ReminderOutcome {
        while true {
            do {
                return try await Deadline.run(responseTimeout) { await task.value }
            } catch is Deadline.TimedOut {
                if permissionOwner == sequence { continue }   // this request's prompt is on screen
                return .delayed
            } catch {
                return .delayed                               // the caller went away; the work stays queued
            }
        }
    }

    /// Whether `task` finishes within `responseTimeout`. The work itself is never abandoned.
    private func finishes<T: Sendable>(_ task: Task<T, Never>) async -> Bool {
        do { _ = try await Deadline.run(responseTimeout) { await task.value }; return true } catch { return false }
    }

    /// True if everything queued so far finishes within `responseTimeout`.
    func settled() async -> Bool {
        guard let t = tail else { return true }
        return await finishes(t)
    }

    /// Waits until the queue is empty, including work added while waiting.
    func drained() async {
        while let t = tail {
            await t.value
            if tail == t { return }
        }
    }

    /// Waits until every queued scheduling operation has finished. For tests and shutdown.
    func idle() async { await tail?.value }

    /// Replaces any pending reminders for this appointment with the current choice.
    /// Permission is requested only here, i.e. only after the student chose a reminder.
    func sync(_ appt: Appointment) async -> ReminderOutcome {
        let mine = begin(appt.id)
        let queued = enqueue { [self] seq in await performSync(appt, op: mine, sequence: seq) }
        return await outcome(of: queued.task, sequence: queued.sequence)
    }

    private func performSync(_ appt: Appointment, op mine: Int, sequence: Int) async -> ReminderOutcome {
        guard isCurrent(mine, appt.id) else { return .superseded }   // a newer edit or delete is queued behind us
        scheduler.remove(ids: Self.identifiers(for: appt.id))
        if appt.isSample { return .sampleNotScheduled }
        if appt.reminders.isEmpty { return .noneRequested }
        let planned = plannedReminders(for: appt)
        if planned.isEmpty { return .nothingInFuture }
        switch await scheduler.authorization() {
        case .denied: return .denied
        case .notDetermined:
            permissionOwner = sequence
            let granted = await scheduler.requestAuthorization()
            permissionOwner = nil
            guard granted else { return .denied }
        case .authorized: break
        }
        var added: [String] = []
        for (offset, date) in planned {
            // Overtaken while suspended: stop. The newer operation runs next and starts by removing
            // every identifier of this appointment, so nothing we already added can survive it.
            guard isCurrent(mine, appt.id) else { return .superseded }
            let id = Self.identifier(appt.id, offset)
            do {
                try await scheduler.add(id: id, title: Self.title, body: Self.body, fireDate: date)
                added.append(id)
            } catch {
                // Partial scheduling would be misleading: remove what this attempt added.
                scheduler.remove(ids: added)
                return .failed(error.localizedDescription)
            }
        }
        return isCurrent(mine, appt.id) ? .scheduled(planned.count) : .superseded
    }

    /// Removes this appointment's reminders, after any earlier scheduling for it has finished.
    func cancel(_ appointmentID: UUID) {
        _ = begin(appointmentID)
        let ids = Self.identifiers(for: appointmentID)
        _ = enqueue { [scheduler] _ in scheduler.remove(ids: ids) }
    }

    private func begin(_ id: UUID) -> Int {
        let n = (operations[id] ?? 0) + 1
        operations[id] = n
        return n
    }

    private func isCurrent(_ op: Int, _ id: UUID) -> Bool { operations[id] == op }

    /// Brings the system's pending reminders in line with the saved appointments.
    /// Always removes reminders nobody wants any more. With `restore`, it also re-adds chosen reminders
    /// that are missing or have the wrong date (an add or an edit interrupted by the app closing), but
    /// only if permission was already given: it never shows the permission prompt.
    /// `current` is read when the check runs, inside the queue, so an appointment saved meanwhile is
    /// never treated as stale, and anything queued behind this check corrects it afterwards.
    /// Returns `.waiting` if it did not finish within `responseTimeout`; it still runs, in order.
    @discardableResult
    func reconcile(current: @escaping @MainActor () -> [Appointment], restore: Bool = false) async -> ReminderRepair {
        let queued = enqueue { [self] _ -> ReminderRepair in
            let pending = await scheduler.pendingFireDates()
            var wanted: [String: Date] = [:]
            for a in current() where !a.isSample {
                for (offset, date) in plannedReminders(for: a) { wanted[Self.identifier(a.id, offset)] = date }
            }
            let stale = pending.keys.filter { $0.hasPrefix(Self.prefix) && wanted[$0] == nil }
            if !stale.isEmpty { scheduler.remove(ids: stale) }
            guard restore else { return .done }
            let missing = wanted.filter { id, date in
                guard case let scheduled?? = pending[id] else { return true }      // absent, or date unreadable
                return abs(scheduled.timeIntervalSince(date)) >= 60                   // an edit that never landed
            }
            if missing.isEmpty { return .done }
            switch await scheduler.authorization() {
            case .denied: return .notificationsOff
            case .notDetermined: return .needsRetry
            case .authorized: break
            }
            var failed = false
            for (id, date) in missing.sorted(by: { $0.key < $1.key }) {
                do { try await scheduler.add(id: id, title: Self.title, body: Self.body, fireDate: date) } catch { failed = true }
            }
            return failed ? .needsRetry : .done
        }
        do { return try await Deadline.run(responseTimeout) { await queued.task.value } } catch { return .waiting }
    }
}

/// UNUserNotificationCenter adapter. Uses Rome calendar components so the reminder fires at the
/// intended Italian wall-clock time.
@MainActor
final class SystemNotificationScheduler: NotificationScheduler {
    private var center: UNUserNotificationCenter { .current() }

    func authorization() async -> ReminderAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func pendingFireDates() async -> [String: Date?] {
        var out: [String: Date?] = [:]
        for r in await center.pendingNotificationRequests() {
            out[r.identifier] = (r.trigger as? UNCalendarNotificationTrigger).flatMap { RomeTime.calendar.date(from: $0.dateComponents) }
        }
        return out
    }

    func add(id: String, title: String, body: String, fireDate: Date) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        var comps = RomeTime.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        comps.timeZone = RomeTime.timeZone
        comps.calendar = RomeTime.calendar
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func remove(ids: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
