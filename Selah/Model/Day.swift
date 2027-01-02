import Foundation

/// A calendar day in the user's own time zone.
struct Day: Codable, Hashable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date = .now) {
        let parts = Day.calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    var date: Date {
        Day.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .now
    }

    /// Days since January 1, 2027. The same date has the same number in every time zone.
    var number: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: year, month: month, day: day))!
        return calendar.dateComponents([.day], from: start, to: end).day!
    }

    /// App text is English only, so dates are too, whatever the phone's region is.
    func formatted(_ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Day.calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

struct Month: Hashable {
    let year: Int
    let month: Int

    init(_ day: Day = Day()) {
        year = day.year
        month = day.month
    }

    private init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    private var first: Day { Day(year: year, month: month, day: 1) }

    var title: String { first.formatted("MMMM yyyy") }

    /// Empty cells before the 1st, with weeks starting on Sunday.
    var leadingBlanks: Int { Day.calendar.component(.weekday, from: first.date) - 1 }

    var days: [Day] {
        let count = Day.calendar.range(of: .day, in: .month, for: first.date)?.count ?? 30
        return (1...count).map { Day(year: year, month: month, day: $0) }
    }

    func contains(_ day: Day) -> Bool { day.year == year && day.month == month }

    func adding(_ months: Int) -> Month {
        let index = year * 12 + month - 1 + months
        return Month(year: index / 12, month: index % 12 + 1)
    }
}

enum TimeOfDay {
    /// Index into `PrayerLibrary.today` for an hour of the day.
    static func stop(atHour hour: Int) -> Int {
        switch hour {
        case 5..<11: 0
        case 11..<14: 1
        case 14..<17: 2
        case 17..<21: 3
        default: 4
        }
    }

    static var current: Int { stop(atHour: Day.calendar.component(.hour, from: .now)) }
}
