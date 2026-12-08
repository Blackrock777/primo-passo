import Foundation

/// Injected time source so tests can control "now".
protocol AppClock: Sendable {
    var now: Date { get }
}

struct SystemClock: AppClock {
    var now: Date { Date() }
}

struct FixedClock: AppClock {
    let now: Date
}

/// A calendar date with no time or offset ("the 3rd of March"), as people say it.
struct CalendarDay: Codable, Hashable, Comparable, Sendable {
    var year: Int
    var month: Int
    var day: Int

    static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    func adding(days: Int) -> CalendarDay {
        let cal = RomeTime.calendar
        guard let start = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
              let moved = cal.date(byAdding: .day, value: days, to: start) else { return self }
        return RomeTime.calendarDay(for: moved)
    }
}

/// What a wall-clock time in Italy means on a given day.
enum LocalTimeResolution: Equatable, Sendable {
    case valid(Date)
    /// Happens twice when clocks go back (e.g. 02:30 on the last Sunday of October). We use the first.
    case ambiguous(first: Date)
    /// Never happens when clocks go forward (e.g. 02:30 on the last Sunday of March).
    case nonexistent
    case invalid

    var date: Date? {
        switch self {
        case .valid(let d), .ambiguous(let d): d
        case .nonexistent, .invalid: nil
        }
    }
}

/// All Italian appointment maths uses the Europe/Rome calendar,
/// so daylight-saving changes never shift a wall-clock time.
enum RomeTime {
    static let timeZone = TimeZone(identifier: "Europe/Rome")!
    /// The challenge edition is English-only; British English matches European date order.
    static let displayLocale = Locale(identifier: "en_GB")

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.locale = displayLocale
        return cal
    }()

    static func resolve(day: CalendarDay, hour: Int, minute: Int) -> LocalTimeResolution {
        guard (0...23).contains(hour), (0...59).contains(minute), (1...12).contains(day.month), (1...31).contains(day.day),
              let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day,
                                                            hour: hour, minute: minute)) else { return .invalid }
        let wanted = DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute)
        func matches(_ d: Date) -> Bool {
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: d)
            return c.year == wanted.year && c.month == wanted.month && c.day == wanted.day
                && c.hour == wanted.hour && c.minute == wanted.minute
        }
        // Foundation moves a skipped time forward, or rolls an impossible day (31 Feb) over.
        guard matches(date) else {
            let sameDay = calendar.dateComponents([.year, .month, .day], from: date)
            return (sameDay.day == day.day && sameDay.month == day.month) ? .nonexistent : .invalid
        }
        let earlier = date.addingTimeInterval(-3600), later = date.addingTimeInterval(3600)
        if matches(earlier) { return .ambiguous(first: earlier) }
        if matches(later) { return .ambiguous(first: date) }
        return .valid(date)
    }

    static func date(day: CalendarDay, hour: Int, minute: Int) -> Date? {
        resolve(day: day, hour: hour, minute: minute).date
    }

    static func calendarDay(for date: Date) -> CalendarDay {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return CalendarDay(year: c.year!, month: c.month!, day: c.day!)
    }

    /// Whole calendar days from `from` to `to` (Rome calendar). Not working days, not a deadline.
    static func calendarDaysBetween(_ from: CalendarDay, _ to: CalendarDay) -> Int {
        guard let a = date(day: from, hour: 12, minute: 0),
              let b = date(day: to, hour: 12, minute: 0) else { return 0 }
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// The moment a reminder should fire, computed with calendar semantics.
    static func reminderDate(for appointment: Appointment, offset: ReminderOffset) -> Date? {
        switch offset {
        case .dayBeforeEvening:
            return date(day: appointment.day.adding(days: -1), hour: 18, minute: 0)
        case .morningOf:
            // Only meaningful if the appointment is later than 08:00.
            guard appointment.hour * 60 + appointment.minute > 8 * 60 else { return nil }
            return date(day: appointment.day, hour: 8, minute: 0)
        }
    }

    /// Always English, always Italy time, regardless of the device's language or zone.
    static func format(_ date: Date, style: Date.FormatStyle.DateStyle = .abbreviated,
                       time: Date.FormatStyle.TimeStyle = .shortened) -> String {
        date.formatted(Date.FormatStyle(date: style, time: time, locale: displayLocale,
                                        calendar: calendar, timeZone: timeZone))
    }
}
