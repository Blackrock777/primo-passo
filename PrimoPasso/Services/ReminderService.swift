import Foundation
import UserNotifications

enum ReminderAuthorization: Equatable, Sendable { case notDetermined, denied, authorized }

/// The narrow boundary to the system. Tests use a fake.
@MainActor
protocol NotificationScheduler: AnyObject {
    func authorization() async -> ReminderAuthorization
    func requestAuthorization() async -> Bool
    func pendingIdentifiers() async -> [String]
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
    /// Bumped by every sync and cancel of an appointment. An operation that suspended and was
    /// overtaken by a newer edit or a delete must not schedule anything afterwards.
    private var operations: [UUID: Int] = [:]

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

    /// Replaces any pending reminders for this appointment with the current choice.
    /// Permission is requested only here, i.e. only after the student chose a reminder.
    func sync(_ appt: Appointment) async -> ReminderOutcome {
        let mine = begin(appt.id)
        scheduler.remove(ids: Self.identifiers(for: appt.id))
        if appt.isSample { return .sampleNotScheduled }
        if appt.reminders.isEmpty { return .noneRequested }
        let planned = plannedReminders(for: appt)
        if planned.isEmpty { return .nothingInFuture }
        switch await scheduler.authorization() {
        case .denied: return .denied
        case .notDetermined:
            guard await scheduler.requestAuthorization() else { return .denied }
        case .authorized: break
        }
        do {
            for (offset, date) in planned {
                guard isCurrent(mine, appt.id) else { return .superseded }
                try await scheduler.add(id: Self.identifier(appt.id, offset), title: Self.title, body: Self.body, fireDate: date)
            }
            // A newer edit or a delete arrived while the last request was being added: undo our part.
            guard isCurrent(mine, appt.id) else {
                scheduler.remove(ids: planned.map { Self.identifier(appt.id, $0.0) })
                return .superseded
            }
            return .scheduled(planned.count)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func cancel(_ appointmentID: UUID) {
        _ = begin(appointmentID)
        scheduler.remove(ids: Self.identifiers(for: appointmentID))
    }

    private func begin(_ id: UUID) -> Int {
        let n = (operations[id] ?? 0) + 1
        operations[id] = n
        return n
    }

    private func isCurrent(_ op: Int, _ id: UUID) -> Bool { operations[id] == op }

    /// On launch: remove pending reminders for appointments that no longer exist or no longer want them.
    func reconcile(_ appointments: [Appointment]) async {
        let wanted = Set(appointments.filter { !$0.isSample }.flatMap { a in
            a.reminders.map { Self.identifier(a.id, $0) }
        })
        let stale = await scheduler.pendingIdentifiers().filter { $0.hasPrefix(Self.prefix) && !wanted.contains($0) }
        if !stale.isEmpty { scheduler.remove(ids: stale) }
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

    func pendingIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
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
