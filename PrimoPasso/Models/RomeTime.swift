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

/// All Italian appointment maths uses the Europe/Rome calendar,
/// so daylight-saving changes never shift a wall-clock time.
enum RomeTime {
    static let timeZone = TimeZone(identifier: "Europe/Rome")!

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.locale = Locale(identifier: "en_GB")
        return cal
    }()

    static func date(day: CalendarDay, hour: Int, minute: Int) -> Date? {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day,
                                           hour: hour, minute: minute))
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

    static func format(_ date: Date, style: Date.FormatStyle.DateStyle = .abbreviated,
                       time: Date.FormatStyle.TimeStyle = .shortened) -> String {
        var fs = Date.FormatStyle(date: style, time: time)
        fs.timeZone = timeZone
        return date.formatted(fs)
    }
}
