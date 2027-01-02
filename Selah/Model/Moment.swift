import Foundation

/// An important prayer that is kept in Journey with what it was for and what happened afterwards.
struct Moment: Codable, Identifiable, Equatable {
    var id = UUID()
    let prayerID: String
    let categoryID: String
    let title: String
    /// The words as they were prayed, so that later changes to the library don't alter them.
    let lines: [String]
    /// Every time it was prayed, oldest first. Never empty.
    var days: [Day]
    /// What the prayer was for, such as "Interview on Thursday". Optional.
    var about = ""
    var outcome = ""
    var outcomeDay: Day?

    /// Days to wait before asking what happened, and when to stop asking.
    static let followUpWindow = 3...30
    /// Praying for the same topic again within this many days continues the same card.
    static let continuesFor = 30

    static let aboutLimit = 140
    static let outcomeLimit = 600

    init(_ prayer: Prayer, in categoryID: String, on day: Day) {
        prayerID = prayer.id
        self.categoryID = categoryID
        title = prayer.title
        lines = prayer.lines
        days = [day]
    }

    var firstDay: Day { days[0] }
    var lastDay: Day { days[days.count - 1] }

    func isPrayed(in month: Month) -> Bool { days.contains { month.contains($0) } }

    /// Follows the app's language, unlike the prayer, which stays as it was prayed.
    var localizedTitle: String {
        AppContent.library.categories.first { $0.id == categoryID }?.topics.first { $0.id == prayerID }?.title ?? title
    }

    /// The card gently asks what happened a few days after the last prayer.
    func asksForOutcome(on today: Day) -> Bool {
        outcome.isEmpty && Moment.followUpWindow.contains(today.days(since: lastDay))
    }

    func continues(_ prayer: Prayer, on day: Day) -> Bool {
        prayerID == prayer.id && outcome.isEmpty && (0...Moment.continuesFor).contains(day.days(since: lastDay))
    }

    var question: String {
        AppContent.library.categories.first { $0.id == categoryID }?.followUp ?? tr("What has happened since?")
    }
}

extension Day {
    func days(since other: Day) -> Int {
        Day.calendar.dateComponents([.day], from: other.date, to: date).day ?? 0
    }
}

extension Month {
    /// One sentence about the month's important prayers, or `nil` when there are none.
    func summary(of moments: [Moment]) -> String? {
        let kept = moments.filter { $0.isPrayed(in: self) }
        guard !kept.isEmpty else { return nil }
        let answered = kept.filter { !$0.outcome.isEmpty }.count
        let name = days[0].formatted("MMMM")
        switch (kept.count, answered) {
        case (1, 0): return tr("In %@, you brought 1 important moment to God.", name)
        case (1, _): return tr("In %@, you brought 1 important moment to God and wrote down what happened.", name)
        case (_, 0): return tr("In %1$@, you brought %2$@ important moments to God.", name, kept.count)
        default:
            return tr(
                "In %1$@, you brought %2$@ important moments to God and wrote down what happened for %3$@ of them.",
                name, kept.count, answered)
        }
    }
}
