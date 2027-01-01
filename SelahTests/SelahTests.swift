import XCTest
@testable import Selah

@MainActor
final class SelahTests: XCTestCase {
    private var folder: URL!
    private let today = Day(year: 2027, month: 1, day: 1)

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func journal() -> Journal { Journal(store: FileStore(name: "journal", folder: folder)) }

    func testAllPrayersAreComplete() {
        let library = AppContent.library
        XCTAssertEqual(library.today.count, 5)
        XCTAssertEqual(library.categories.map(\.topics.count), Array(repeating: 8, count: 6))
        XCTAssertEqual(library.categories.map(\.free), [true, false, false, false, false, false])
        let daily = library.daily.indices.flatMap { library.prayers(on: Day(year: 2027, month: 1, day: 1 + $0)) }
        for prayer in daily + library.categories.flatMap(\.topics) {
            XCTAssertEqual(prayer.lines.first, PrayerText.opening, prayer.title)
            XCTAssertEqual(prayer.lines.last, PrayerText.closing, prayer.title)
            XCTAssertGreaterThan(prayer.lines.count, 3, prayer.title)
        }
    }

    func testEveryDayHasAPrayerForEveryStop() {
        let stops = Set(AppContent.library.today.map(\.id))
        for (index, set) in AppContent.library.daily.enumerated() {
            XCTAssertEqual(Set(set.keys), stops, "day \(index)")
        }
    }

    func testDailyPrayersChangeByDateAndRepeat() {
        let library = PrayerLibrary(
            today: [.init(id: "morning", title: "Morning", subtitle: "")],
            daily: [["morning": ["A"]], ["morning": ["B"]], ["morning": ["C"]]],
            reflection: .init(title: "", subtitle: ""), categories: [])
        func line(_ year: Int, _ month: Int, _ day: Int) -> String? {
            library.prayers(on: Day(year: year, month: month, day: day))[0].lines.first
        }
        XCTAssertEqual([line(2027, 1, 1), line(2027, 1, 2), line(2027, 1, 3), line(2027, 1, 4)], ["A", "B", "C", "A"])
        XCTAssertEqual(line(2026, 12, 31), "C")
        // Day 72 and 73, across the start of US daylight saving time.
        XCTAssertEqual([line(2027, 3, 14), line(2027, 3, 15)], ["A", "B"])
    }

    func testCopyHasNoDemoWording() throws {
        for name in ["copy", "questions", "prayers"] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "json"))
            let text = try String(contentsOf: url, encoding: .utf8).lowercased()
            for word in ["demo", "preview", "browser"] { XCTAssertFalse(text.contains(word), "\(name): \(word)") }
        }
    }

    func testGeneratedPrayerIsSplitIntoSentences() async throws {
        let prayer = try await TemplatePrayerGenerator().prayer(for: " I rested. ")
        XCTAssertEqual(PrayerText.lines(for: prayer), [
            "Heavenly Father,", "I bring You this part of my day:", "“I rested.”",
            "Thank You for walking with me through it.",
            "Help me hold on to what was good and entrust what is unfinished to You tonight.",
            "In Jesus’ name, Amen.",
        ])
    }

    func testTimeOfDay() {
        let expected = [0: 4, 4: 4, 5: 0, 10: 0, 11: 1, 13: 1, 14: 2, 16: 2, 17: 3, 20: 3, 21: 4, 23: 4]
        for (hour, stop) in expected { XCTAssertEqual(TimeOfDay.stop(atHour: hour), stop, "hour \(hour)") }
    }

    func testMonth() {
        let january = Month(today)
        XCTAssertEqual(january.title, "January 2027")
        XCTAssertEqual(january.leadingBlanks, 5)
        XCTAssertEqual(january.days.count, 31)
        XCTAssertEqual(january.adding(-1).title, "December 2026")
        XCTAssertEqual(january.adding(13).title, "February 2028")
        XCTAssertEqual(january.adding(13).days.count, 29)
    }

    func testOnlyTheFirstAmenOfTheDayIsFirst() {
        let journal = journal()
        XCTAssertTrue(journal.amen(title: "Morning", reflection: nil, on: today))
        XCTAssertFalse(journal.amen(title: "Midday", reflection: nil, on: today))
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 2)
    }

    func testReflectionCountsOnlyOncePrayed() throws {
        let journal = journal()
        let id = journal.write("A long walk", to: nil, on: today).id
        XCTAssertEqual(journal.write("A long walk home", to: id, on: today).id, id)
        XCTAssertEqual(journal.entries.count, 1)
        XCTAssertFalse(journal.hasPrayed(on: today))
        XCTAssertTrue(journal.attach(prayer: "Thank You.", to: try XCTUnwrap(id)))
        XCTAssertTrue(journal.amen(title: "Today’s reflection", reflection: id, on: today))
        XCTAssertEqual(journal.entries.count, 1)
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 1)
    }

    func testErasingAnUnprayedReflectionRemovesIt() {
        let journal = journal()
        let id = journal.write("Hello", to: nil, on: today).id
        XCTAssertNil(journal.write("  ", to: id, on: today).id)
        XCTAssertTrue(journal.entries.isEmpty)
    }

    func testDeletingOrClearingDoesNotAllowASecondReflectionPrayer() throws {
        let journal = journal()
        let id = try XCTUnwrap(journal.write("Hello", to: nil, on: today).id)
        XCTAssertTrue(journal.attach(prayer: "Thank You.", to: id))
        journal.amen(title: "Today’s reflection", reflection: id, on: today)
        journal.deleteReflection(id)
        XCTAssertNil(journal.reflection(on: today))
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 1)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
        journal.clear(today: today)
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 0)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
    }

    func testJournalAndProfileSurviveARestart() {
        journal().amen(title: "Morning", reflection: nil, on: today)
        XCTAssertEqual(journal().entries.map(\.title), ["Morning"])

        let store = FileStore<Profile.Stored>(name: "profile", folder: folder)
        let profile = Profile(store: store)
        XCTAssertFalse(profile.isComplete)
        for step in AppContent.questionnaire.steps { profile.toggle(step.options[0], for: step) }
        for field in AppContent.questionnaire.profile { profile.setDetail("Prefer not to say", for: field.id) }
        XCTAssertTrue(Profile(store: store).isComplete)
    }

    func testUnreadableFileIsKept() throws {
        let store = FileStore<[JournalEntry]>(name: "journal", folder: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.url)
        XCTAssertNil(store.load())
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.url.path + ".unreadable"))
    }

    func testIconPathsStayInsideTheirBoxes() {
        let bounds = SVGPath("M2 2h20v10l-20 10Zm4 4q2 0 2 2").bounds
        XCTAssertEqual(bounds, CGRect(x: 2, y: 2, width: 20, height: 20))
    }

    func testBubblesStayInsideTheField() {
        let size = CGSize(width: 350, height: 590)
        let physics = BubblePhysics(size: size, count: 8)
        for _ in 0..<5000 { physics.step(1) }
        let now = Date()
        for center in physics.centers(at: now) {
            XCTAssertTrue((-1...size.width + 1).contains(center.x) && (-1...size.height + 1).contains(center.y))
        }
    }
}
