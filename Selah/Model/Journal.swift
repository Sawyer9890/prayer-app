import Foundation
import Observation

struct JournalEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    let day: Day
    let title: String
    var note = ""
    var prayer: String?
    /// A reflection that has been written but not prayed yet. It doesn't light up the calendar.
    var pending = false
    /// A prayer was made from this entry, which uses up that day's reflection prayer.
    var generated = false
    /// The language of `prayer`. Entries saved before there was a choice have none, and are in English.
    var language: AppLanguage?
}

/// The prayers and reflections kept on this device.
@MainActor @Observable
final class Journal {
    private(set) var entries: [JournalEntry]
    private let store: FileStore<[JournalEntry]>
    /// Oldest first. They have their own file, so entries saved by earlier versions are left as they are.
    private(set) var moments: [Moment]
    private let momentStore: FileStore<[Moment]>

    init(store: FileStore<[JournalEntry]> = FileStore(name: "journal")) {
        self.store = store
        entries = store.load() ?? []
        momentStore = FileStore(name: "moments", folder: store.url.deletingLastPathComponent())
        moments = (momentStore.load() ?? []).filter { !$0.days.isEmpty }
    }

    func entry(_ id: UUID?) -> JournalEntry? { entries.first { $0.id == id } }

    func reflection(on day: Day) -> JournalEntry? { entries.last { $0.day == day && !$0.note.isEmpty } }

    func hasPrayed(on day: Day) -> Bool { entries.contains { $0.day == day && !$0.pending } }

    /// One reflection prayer a day, even if the entry is deleted afterwards.
    func usedReflectionPrayer(on day: Day) -> Bool { entries.contains { $0.day == day && $0.generated } }

    func prayers(in month: Month) -> [JournalEntry] { entries.filter { month.contains($0.day) && !$0.pending } }

    func reflections(in month: Month, on day: Day? = nil) -> [JournalEntry] {
        entries.filter { month.contains($0.day) && !$0.note.isEmpty && (day == nil || day == $0.day) }.reversed()
    }

    /// Records an Amen. Praying a pending reflection completes that entry instead of adding one.
    /// Returns whether it was the first prayer of the day.
    @discardableResult
    func amen(title: String, reflection id: UUID?, on day: Day = Day()) -> Bool {
        let first = !hasPrayed(on: day)
        if let index = index(of: id), entries[index].pending, entries[index].day == day {
            entries[index].pending = false
        } else {
            entries.append(JournalEntry(day: day, title: title))
        }
        save()
        return first
    }

    /// Saves the reflection as it is typed. Returns the entry it is stored in, and whether the save worked.
    func write(_ note: String, to id: UUID?, on day: Day) -> (id: UUID?, saved: Bool) {
        let isBlank = note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        var result = id
        if let index = index(of: id) {
            if !isBlank {
                entries[index].note = note
            } else {
                if entries[index].pending { entries.remove(at: index) } else { entries[index].note = "" }
                result = nil
            }
        } else if !isBlank {
            let entry = JournalEntry(day: day, title: "Today’s reflection", note: note, pending: true)
            entries.append(entry)
            result = entry.id
        } else {
            return (nil, true)
        }
        return (result, save())
    }

    /// Returns false, and changes nothing, if the prayer could not be saved.
    func attach(prayer: String, in language: AppLanguage, to id: UUID) -> Bool {
        guard let index = index(of: id) else { return false }
        let before = entries[index]
        entries[index].prayer = prayer
        entries[index].generated = true
        entries[index].language = language
        if save() { return true }
        entries[index] = before
        return false
    }

    /// Removes the text. The day stays lit and the prayer count doesn't change.
    func deleteReflection(_ id: UUID) {
        guard let index = index(of: id) else { return }
        if entries[index].pending && !entries[index].generated {
            entries.remove(at: index)
        } else {
            entries[index].note = ""
            entries[index].prayer = nil
        }
        save()
    }

    func clear(today: Day = Day()) {
        let used = usedReflectionPrayer(on: today)
        moments = []
        saveMoments()
        entries = used ? [JournalEntry(day: today, title: "", pending: true, generated: true)] : []
        save()
    }

    // MARK: Important prayers

    func moment(_ id: UUID?) -> Moment? { moments.first { $0.id == id } }

    /// The cards for a month or one of its days, latest first. The current month also shows
    /// earlier cards that are waiting to hear what happened.
    func moments(in month: Month, on day: Day? = nil, today: Day = Day()) -> [Moment] {
        let found = moments.filter { moment in
            if let day { return moment.days.contains(day) }
            return moment.isPrayed(in: month) || (month.contains(today) && moment.asksForOutcome(on: today))
        }
        return found.enumerated()
            .sorted { ($0.element.lastDay.date, $0.offset) > ($1.element.lastDay.date, $1.offset) }
            .map(\.element)
    }

    /// Makes a card, or adds to the one for the same topic if that prayer is still going on.
    func keepOrContinue(_ prayer: Prayer, in category: String, on day: Day = Day()) -> UUID {
        if let open = moments.last(where: { $0.continues(prayer, on: day) }) {
            prayAgain(open.id, on: day)
            return open.id
        }
        let moment = Moment(prayer, in: category, on: day)
        moments.append(moment)
        saveMoments()
        return moment.id
    }

    /// Makes a card that the user asked for. Returns false, and keeps nothing, if it could not be saved.
    func keep(_ prayer: Prayer, in category: String, about: String, on day: Day = Day()) -> Bool {
        var moment = Moment(prayer, in: category, on: day)
        moment.about = about
        moments.append(moment)
        if saveMoments() { return true }
        moments.removeLast()
        return false
    }

    func prayAgain(_ id: UUID, on day: Day = Day()) { update(id) { $0.days.append(day) } }

    /// The latest prayer was about something new, so it moves to a card of its own. Returns that card.
    func separateLastPrayer(of id: UUID) -> UUID {
        guard let index = moments.firstIndex(where: { $0.id == id }), moments[index].days.count > 1 else { return id }
        let old = moments[index]
        let day = moments[index].days.removeLast()
        let prayer = Prayer(id: old.prayerID, title: old.title, lines: old.lines)
        let new = Moment(prayer, in: old.categoryID, on: day)
        moments.append(new)
        saveMoments()
        return new.id
    }

    func setAbout(_ text: String, of id: UUID) -> Bool { update(id) { $0.about = text } }

    func setOutcome(_ text: String, of id: UUID, on day: Day = Day()) -> Bool {
        update(id) {
            $0.outcomeDay = text.isEmpty ? nil : $0.outcomeDay ?? day
            $0.outcome = text
        }
    }

    /// Removes the card. The day stays lit and the prayer count doesn't change.
    func deleteMoment(_ id: UUID) {
        moments.removeAll { $0.id == id }
        saveMoments()
    }

    /// Returns false, and changes nothing, if the change could not be saved.
    @discardableResult
    private func update(_ id: UUID, _ change: (inout Moment) -> Void) -> Bool {
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return false }
        let before = moments[index]
        change(&moments[index])
        if saveMoments() { return true }
        moments[index] = before
        return false
    }

    @discardableResult
    private func saveMoments() -> Bool { momentStore.save(moments) }

    private func index(of id: UUID?) -> Int? { entries.firstIndex { $0.id == id } }

    @discardableResult
    private func save() -> Bool { store.save(entries) }
}
