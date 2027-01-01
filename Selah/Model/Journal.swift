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
}

/// The prayers and reflections kept on this device.
@MainActor @Observable
final class Journal {
    private(set) var entries: [JournalEntry]
    private let store: FileStore<[JournalEntry]>

    init(store: FileStore<[JournalEntry]> = FileStore(name: "journal")) {
        self.store = store
        entries = store.load() ?? []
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
    func attach(prayer: String, to id: UUID) -> Bool {
        guard let index = index(of: id) else { return false }
        let before = entries[index]
        entries[index].prayer = prayer
        entries[index].generated = true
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
        entries = used ? [JournalEntry(day: today, title: "", pending: true, generated: true)] : []
        save()
    }

    private func index(of id: UUID?) -> Int? { entries.firstIndex { $0.id == id } }

    @discardableResult
    private func save() -> Bool { store.save(entries) }
}
